import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// One open real-world ACT waiting on a date (Between Stages surface).
class BetweenStagesOpenAct {
  const BetweenStagesOpenAct({
    required this.milestoneKey,
    required this.label,
    this.targetWindow,
    this.remindAt,
  });

  final String milestoneKey;
  final String label;
  final String? targetWindow;
  final DateTime? remindAt;
}

/// Prepare-without-fake-progress task for the next gated stage.
class BetweenStagesPrepareTask {
  const BetweenStagesPrepareTask({
    required this.taskId,
    required this.title,
    required this.stageId,
  });

  final String taskId;
  final String title;
  final String stageId;
}

class BetweenStagesState {
  const BetweenStagesState({
    required this.visible,
    this.openAct,
    this.prepare,
    this.peerTeaser,
    this.daysUntilAct,
  });

  final bool visible;
  final BetweenStagesOpenAct? openAct;
  final BetweenStagesPrepareTask? prepare;
  final String? peerTeaser;
  final int? daysUntilAct;
}

const _milestoneLabels = <String, String>{
  'tb_test': 'TB test',
  'vac_biometrics': 'VAC / biometrics',
  'visa_interview': 'Visa interview',
  'visa_decision': 'Visa decision',
  'flights': 'Flights',
  'housing_move_in': 'Move-in / keys',
};

/// True when the active stage has no remaining in-app work (all verified)
/// while the member may still be waiting on real-world latency.
bool journeyInAppClearedForActiveStage(JourneyProgress progress) {
  final tasks = progress.tasksForStage(progress.activeStageId);
  if (tasks.isEmpty) return false;
  return tasks.every(
    (t) =>
        t.status == JourneyTaskStatus.verified ||
        t.status == JourneyTaskStatus.selfAttested,
  );
}

BetweenStagesOpenAct? _openActFromMilestones(
  Map<String, dynamic>? milestones,
) {
  if (milestones == null || milestones.isEmpty) return null;
  for (final key in [
    'tb_test',
    'vac_biometrics',
    'visa_interview',
    'visa_decision',
    'flights',
    'housing_move_in',
  ]) {
    final raw = milestones[key];
    if (raw is! Map) continue;
    final status = '${raw['status'] ?? ''}'.toLowerCase();
    if (status == 'done') continue;
    if (status == 'provisional' ||
        status == 'booked' ||
        status == 'open' ||
        status.isEmpty) {
      DateTime? remind;
      final r = raw['remindAt'] ?? raw['targetWindow'];
      if (r is String && r.isNotEmpty) {
        remind = DateTime.tryParse(r)?.toLocal();
      }
      return BetweenStagesOpenAct(
        milestoneKey: key,
        label: _milestoneLabels[key] ?? key,
        targetWindow: '${raw['targetWindow'] ?? raw['note'] ?? ''}'.trim().isEmpty
            ? null
            : '${raw['targetWindow'] ?? raw['note']}'.trim(),
        remindAt: remind,
      );
    }
  }
  return null;
}

BetweenStagesPrepareTask? _prepareTask(JourneyProgress progress) {
  // Prefer first locked/available learn in the next stage after active.
  final stages = JourneyCatalog.stages;
  final idx = stages.indexWhere((s) => s.id == progress.activeStageId);
  if (idx < 0 || idx + 1 >= stages.length) return null;
  final nextId = stages[idx + 1].id;
  final nextTasks = progress.tasksForStage(nextId);
  for (final t in nextTasks) {
    if (t.def.kind == JourneyTaskKind.learn &&
        (t.status == JourneyTaskStatus.locked ||
            t.status == JourneyTaskStatus.available)) {
      return BetweenStagesPrepareTask(
        taskId: t.id,
        title: t.def.title,
        stageId: nextId,
      );
    }
  }
  for (final t in nextTasks) {
    if (t.status == JourneyTaskStatus.locked ||
        t.status == JourneyTaskStatus.available) {
      return BetweenStagesPrepareTask(
        taskId: t.id,
        title: t.def.title,
        stageId: nextId,
      );
    }
  }
  return null;
}

/// Build Between Stages state for Overview (flag-gated).
BetweenStagesState buildBetweenStagesState({
  required JourneyProgress progress,
  Map<String, dynamic>? relocationMilestones,
}) {
  if (!FeatureFlags.betweenStages) {
    return const BetweenStagesState(visible: false);
  }
  final cleared = journeyInAppClearedForActiveStage(progress);
  final openAct = _openActFromMilestones(relocationMilestones);
  // Show when in-app cleared OR we have an open ACT while still pre-arrival.
  final visible = cleared ||
      (openAct != null &&
          progress.arrivedAt == null &&
          progress.activeStageId.startsWith('stage-'));
  if (!visible) return const BetweenStagesState(visible: false);

  int? days;
  final when = openAct?.remindAt;
  if (when != null) {
    days = when.difference(DateTime.now()).inDays;
  }

  return BetweenStagesState(
    visible: true,
    openAct: openAct,
    prepare: _prepareTask(progress),
    peerTeaser:
        'Members in your corridor are also waiting on logistics — open Lounge when you want company in the wait.',
    daysUntilAct: days,
  );
}
