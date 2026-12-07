import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';

/// Returns true when [progress] was mutated.
///
/// Why: `_unlockPostArrival` used to stamp stages 1–3 as Completed whenever
/// `arrivedAt` was set, even with locked / unfinished tasks. That left pills
/// saying Completed while tasks stayed locked. Repair fake Completed and clear
/// stale arrival flags for members still on the pre-arrival curriculum.
///
/// Why [isPlus]: reopening a Free member's Stage 2+ tasks would queue writes
/// the Firestore rules deny, so only plan-covered stages reopen.
bool repairJourneyStageStatuses(
  JourneyProgress progress, {
  required bool isPlus,
}) {
  var mutated = false;

  bool allTasksVerified(String stageId) {
    final tasks = progress.tasksForStage(stageId);
    return tasks.isNotEmpty &&
        tasks.every((t) => t.status == JourneyTaskStatus.verified);
  }

  bool hasVerifiedProgress(String stageId) => progress
      .tasksForStage(stageId)
      .any((t) => t.status == JourneyTaskStatus.verified);

  void reopenLockedTasks(String stageId) {
    if (!journeyStageUnlockedFor(stageId: stageId, isPlus: isPlus)) return;
    for (final task in progress.tasksForStage(stageId)) {
      if (task.status == JourneyTaskStatus.locked) {
        task.status = JourneyTaskStatus.available;
        mutated = true;
      }
    }
  }

  /// Catalogue grew after genuine completion — reopen Active so new steps are
  /// actionable in the normal sequence. Skipped (Unverified) is only for
  /// jump-ahead / fake Completed with no verified progress.
  void demoteIncompleteCompleted(String stageId, {required int activeNum, required int entryNum}) {
    mutated = true;
    final stage = JourneyCatalog.stageById(stageId);
    if (hasVerifiedProgress(stageId)) {
      progress.stageStatus[stageId] = JourneyStageUiStatus.active;
      reopenLockedTasks(stageId);
      return;
    }
    if (stageId == progress.activeStageId || stage.number == entryNum) {
      progress.stageStatus[stageId] = JourneyStageUiStatus.active;
      reopenLockedTasks(stageId);
    } else if (stage.number < activeNum || stage.number < entryNum) {
      progress.stageStatus[stageId] = JourneyStageUiStatus.skippedUnverified;
      reopenLockedTasks(stageId);
    } else {
      progress.stageStatus[stageId] = JourneyStageUiStatus.locked;
    }
  }

  final activeNum = JourneyCatalog.stageById(progress.activeStageId).number;
  final entryNum = JourneyCatalog.stageById(
    progress.entryStageId ?? progress.activeStageId,
  ).number;

  // Why: Stage 1 cannot be "You jumped ahead" when entry is stage-1 — that
  // pill is only for earlier stages after an explicit later pin.
  if (entryNum == 1 &&
      progress.statusFor('stage-1') ==
          JourneyStageUiStatus.skippedUnverified) {
    progress.stageStatus['stage-1'] = JourneyStageUiStatus.active;
    if (progress.activeStageId != 'stage-1') {
      progress.activeStageId = 'stage-1';
    }
    reopenLockedTasks('stage-1');
    mutated = true;
  }

  for (final stage in JourneyCatalog.stages) {
    if (stage.comingSoon) continue;
    if (progress.statusFor(stage.id) != JourneyStageUiStatus.completed) {
      continue;
    }
    // Why: empty task lists mean this pathway has no work for the stage —
    // do not treat that as an incomplete catalogue gap.
    if (progress.tasksForStage(stage.id).isEmpty) continue;
    if (allTasksVerified(stage.id)) continue;
    demoteIncompleteCompleted(
      stage.id,
      activeNum: activeNum,
      entryNum: entryNum,
    );
  }

  // Why: catalogue updates stay silent — open the new steps in place; do not
  // yank activeStageId or re-lock later stages the member already reached.

  final preArrivalIncomplete = JourneyCatalog.stages.any((stage) {
    if (stage.comingSoon || stage.number >= 4) return false;
    final status = progress.statusFor(stage.id);
    if (status == JourneyStageUiStatus.skippedUnverified) return false;
    // Why: sticky Active with all checks is not real incomplete work — heal
    // restores Completed; do not clear arrivedAt for that alone.
    if (allTasksVerified(stage.id) &&
        (status == JourneyStageUiStatus.completed ||
            status == JourneyStageUiStatus.active)) {
      return false;
    }
    return true;
  });

  final arrivedConfirmed = progress.tasks.any(
    (t) =>
        (t.id == 's3-confirm-arrived' ||
            t.id == 's3-ng-dest-confirm-arrived') &&
        t.status == JourneyTaskStatus.verified,
  );

  // Why: leftover arrivedAt (e.g. prior pin merge) must not keep unlocking Stage 4
  // or re-faking Completed while the member is still on Stages 1–3 — unless they
  // already verified Stage 3 confirm-arrived (curriculum stamp).
  if (progress.arrivedAt != null &&
      entryNum < 4 &&
      preArrivalIncomplete &&
      !arrivedConfirmed) {
    progress.arrivedAt = null;
    mutated = true;
  }

  // Why: catalogue demote (or upstream impact) can leave a stage Active while
  // every *visible* task is already verified — members see "In progress" with
  // only checkmarks and no open process. Heal Completed on every load/repair
  // (including pre-arrival — do not gate on arrivedAt).
  void healStickyActiveStages() {
    for (final stage in JourneyCatalog.stages) {
      if (stage.comingSoon) continue;
      if (progress.statusFor(stage.id) != JourneyStageUiStatus.active) continue;
      if (!allTasksVerified(stage.id)) continue;

      progress.stageStatus[stage.id] = JourneyStageUiStatus.completed;
      mutated = true;

      JourneyStageDef? next;
      for (final s in JourneyCatalog.stages) {
        if (s.number == stage.number + 1) {
          next = s;
          break;
        }
      }
      if (next == null || next.comingSoon) continue;
      if (progress.statusFor(next.id) != JourneyStageUiStatus.locked) continue;
      // Why: Free must not advance into Stages 2–7 after Plus-for-all off —
      // keep the next stage locked until Apple IAP grants Plus.
      if (!journeyStageUnlockedFor(stageId: next.id, isPlus: isPlus)) {
        continue;
      }
      progress.stageStatus[next.id] = JourneyStageUiStatus.active;
      if (JourneyCatalog.stageById(progress.activeStageId).number <
          next.number) {
        progress.activeStageId = next.id;
      }
      reopenLockedTasks(next.id);
    }
  }

  healStickyActiveStages();

  if (progress.arrivedAt == null) return mutated;

  // Genuine arrival: catch-up unfinished pre-arrival stages — never fake Completed.
  for (final stage in JourneyCatalog.stages) {
    if (stage.comingSoon || stage.number >= 4) continue;
    final current = progress.statusFor(stage.id);
    if (current == JourneyStageUiStatus.skippedUnverified) continue;
    if (current == JourneyStageUiStatus.completed) {
      if (!allTasksVerified(stage.id)) {
        demoteIncompleteCompleted(
          stage.id,
          activeNum: JourneyCatalog.stageById(progress.activeStageId).number,
          entryNum: entryNum,
        );
      }
      continue;
    }
    if (current == JourneyStageUiStatus.locked) {
      progress.stageStatus[stage.id] = JourneyStageUiStatus.skippedUnverified;
      reopenLockedTasks(stage.id);
      mutated = true;
    }
  }

  // Why: Stage 4 opens after Stage 3 is fully verified (including confirm-arrived),
  // or when the member entered as a post-arrival veteran (Stages 1–3 skipped).
  final stage3Status = progress.statusFor('stage-3');
  final stage3ClearsArrival = allTasksVerified('stage-3') ||
      stage3Status == JourneyStageUiStatus.completed ||
      stage3Status == JourneyStageUiStatus.skippedUnverified ||
      entryNum >= 4;
  if (progress.statusFor('stage-4') == JourneyStageUiStatus.locked &&
      stage3ClearsArrival) {
    progress.stageStatus['stage-4'] = JourneyStageUiStatus.active;
    progress.activeStageId = 'stage-4';
    reopenLockedTasks('stage-4');
    mutated = true;
  }

  // Why: arrival catch-up may demote again — re-heal sticky Active after that.
  healStickyActiveStages();

  return mutated;
}
