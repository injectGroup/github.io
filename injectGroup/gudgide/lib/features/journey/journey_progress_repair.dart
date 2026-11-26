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

  void reopenLockedTasks(String stageId) {
    if (!journeyStageUnlockedFor(stageId: stageId, isPlus: isPlus)) return;
    for (final task in progress.tasksForStage(stageId)) {
      if (task.status == JourneyTaskStatus.locked) {
        task.status = JourneyTaskStatus.available;
        mutated = true;
      }
    }
  }

  final activeNum = JourneyCatalog.stageById(progress.activeStageId).number;
  final entryNum = JourneyCatalog.stageById(
    progress.entryStageId ?? progress.activeStageId,
  ).number;

  for (final stage in JourneyCatalog.stages) {
    if (stage.comingSoon) continue;
    if (progress.statusFor(stage.id) != JourneyStageUiStatus.completed) {
      continue;
    }
    if (allTasksVerified(stage.id)) continue;

    // Fake Completed — restore a truthful pill.
    mutated = true;
    if (stage.id == progress.activeStageId || stage.number == entryNum) {
      progress.stageStatus[stage.id] = JourneyStageUiStatus.active;
      reopenLockedTasks(stage.id);
    } else if (stage.number < activeNum || stage.number < entryNum) {
      progress.stageStatus[stage.id] = JourneyStageUiStatus.skippedUnverified;
      reopenLockedTasks(stage.id);
    } else {
      progress.stageStatus[stage.id] = JourneyStageUiStatus.locked;
    }
  }

  final preArrivalIncomplete = JourneyCatalog.stages.any((stage) {
    if (stage.comingSoon || stage.number >= 4) return false;
    final status = progress.statusFor(stage.id);
    if (status == JourneyStageUiStatus.skippedUnverified) return false;
    if (status == JourneyStageUiStatus.completed &&
        allTasksVerified(stage.id)) {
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

  if (progress.arrivedAt == null) return mutated;

  // Genuine arrival: catch-up unfinished pre-arrival stages — never fake Completed.
  for (final stage in JourneyCatalog.stages) {
    if (stage.comingSoon || stage.number >= 4) continue;
    final current = progress.statusFor(stage.id);
    if (current == JourneyStageUiStatus.skippedUnverified) continue;
    if (current == JourneyStageUiStatus.completed) {
      if (!allTasksVerified(stage.id)) {
        progress.stageStatus[stage.id] = JourneyStageUiStatus.skippedUnverified;
        reopenLockedTasks(stage.id);
        mutated = true;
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

  return mutated;
}
