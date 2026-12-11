import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/between_stages.dart';
import 'package:gudgide/features/journey/chapters/chapter_beat.dart';
import 'package:gudgide/features/journey/chapters/chapters_cursor.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/services/reputation_scoring.dart';

bool _taskDone(JourneyTaskState t) =>
    t.status == JourneyTaskStatus.verified ||
    t.status == JourneyTaskStatus.selfAttested;

bool _taskOpenForChapters({
  required JourneyTaskState task,
  required JourneyProgress progress,
  required bool isPlus,
}) {
  final status = progress.statusFor(task.def.stageId);
  if (_taskDone(task)) return false;
  if (task.status == JourneyTaskStatus.locked &&
      !journeyTaskOpenForPlan(
        stageStatus: status,
        stageId: task.def.stageId,
        isPlus: isPlus,
      )) {
    return false;
  }
  return true;
}

/// Soft status line when the member dismissed chat without verifying.
String? softStatusForTask(JourneyTaskState task) {
  if (_taskDone(task)) return 'Done · open again to review';
  if (task.status == JourneyTaskStatus.needsRevision) {
    return 'Needs a revision — open the step to update.';
  }
  if (task.status == JourneyTaskStatus.submitted) {
    return 'Submitted — waiting for verification.';
  }
  final draft = task.submissionText.trim().isNotEmpty ||
      task.attachedFileUrl.trim().isNotEmpty;
  if (draft) {
    return 'Still open — draft saved · not yet verified.';
  }
  return 'Still open — finish the briefing or submit to continue.';
}

/// True when Axis A stage medal is already on the journey shelf.
bool stageMedalAlreadyAwarded(JourneyProgress progress, int stageNumber) =>
    progress.badges.contains(stageCompleteMedalLabel(stageNumber));

/// Member has finished at least one stage (lifetime return cohort).
bool chaptersHasCompletedStage(JourneyProgress progress) {
  for (final e in progress.stageStatus.entries) {
    if (e.value == JourneyStageUiStatus.completed) return true;
  }
  for (final b in progress.badges) {
    if (isJourneyShelfMedal(b) && b.startsWith('Stage ')) return true;
  }
  return false;
}

/// Return lane: bootstrapped + has completed a stage (chooser, not medal replay).
bool shouldUseChaptersReturnLane({
  required JourneyProgress progress,
  required bool chaptersBootstrapped,
}) {
  if (!FeatureFlags.journeyGuidedPath) return false;
  if (!chaptersBootstrapped) return false;
  return chaptersHasCompletedStage(progress);
}

bool _shouldShowMedal({
  required JourneyProgress progress,
  required JourneyStageDef stage,
  required JourneyStageUiStatus status,
  required ChaptersCursor cursor,
}) {
  if (status != JourneyStageUiStatus.completed) return false;
  if (stageMedalAlreadyAwarded(progress, stage.number)) return false;
  if (cursor.isMedalAcknowledged(stage.id)) return false;
  return true;
}

/// Resolve the single current Chapters beat from Journey state + cursor.
///
/// [returnPhase]: shell-driven return lane — `welcome` | `stage_pick` |
/// `step_pick` | `null` (forward / first-run). [returnStageId] for step pick.
ChapterBeat? resolveChapterBeat({
  required JourneyProgress progress,
  required bool isPlus,
  required bool chaptersBootstrapped,
  ChaptersCursor? cursor,
  Map<String, dynamic>? relocationMilestones,
  String? returnPhase,
  String? returnStageId,
}) {
  if (!FeatureFlags.journeyGuidedPath) return null;

  if (!chaptersBootstrapped) {
    return const BootstrapBeat();
  }

  // First-time Axis A celebration for active stage — before return lane.
  final activeStage = JourneyCatalog.stageById(progress.activeStageId);
  final activeStatus = progress.statusFor(progress.activeStageId);
  final activeCursor = (cursor != null && cursor.stageId == progress.activeStageId)
      ? cursor
      : ChaptersCursor(stageId: progress.activeStageId);
  if (returnPhase != 'stage_pick' &&
      returnPhase != 'step_pick' &&
      returnPhase != 'cue' &&
      _shouldShowMedal(
        progress: progress,
        stage: activeStage,
        status: activeStatus,
        cursor: activeCursor,
      )) {
    return MedalBeat(
      stageId: activeStage.id,
      stageNumber: activeStage.number,
      stageTitle: activeStage.title,
    );
  }

  final useReturn = shouldUseChaptersReturnLane(
    progress: progress,
    chaptersBootstrapped: chaptersBootstrapped,
  );

  if (useReturn && returnPhase != 'forward' && returnPhase != 'cue') {
    final between = buildBetweenStagesState(
      progress: progress,
      relocationMilestones: relocationMilestones,
    );
    String? waitHint;
    if (between.visible && between.openAct != null) {
      waitHint =
          '${between.openAct!.label}${between.daysUntilAct != null ? ' · ~${between.daysUntilAct}d' : ''}';
    }

    switch (returnPhase) {
      case 'stage_pick':
        return const StagePickBeat();
      case 'step_pick':
        if (returnStageId != null && returnStageId.isNotEmpty) {
          return StepPickBeat(stageId: returnStageId);
        }
        return const StagePickBeat();
      case 'welcome':
      case null:
        return WelcomeBackBeat(betweenStagesHint: waitHint);
      default:
        return WelcomeBackBeat(betweenStagesHint: waitHint);
    }
  }

  final stageId = returnStageId ?? progress.activeStageId;
  final stage = JourneyCatalog.stageById(stageId);
  final status = progress.statusFor(stageId);

  if (status == JourneyStageUiStatus.comingSoon || stage.comingSoon) {
    return StageLockedBeat(stageId: stageId, reason: 'coming_soon');
  }

  if (!journeyStageUnlockedFor(stageId: stageId, isPlus: isPlus)) {
    return StageLockedBeat(stageId: stageId, reason: 'plus');
  }

  final tasks = progress.tasksForStage(stageId);
  JourneyTaskState? revision;
  for (final t in tasks) {
    if (t.status == JourneyTaskStatus.needsRevision) {
      revision = t;
      break;
    }
  }
  if (revision != null) {
    return RevisionBeat(
      stageId: stageId,
      taskId: revision.id,
      title: revision.def.title,
    );
  }

  final effectiveCursor = (cursor != null && cursor.stageId == stageId)
      ? cursor
      : ChaptersCursor(stageId: stageId);

  if (_shouldShowMedal(
    progress: progress,
    stage: stage,
    status: status,
    cursor: effectiveCursor,
  )) {
    return MedalBeat(
      stageId: stageId,
      stageNumber: stage.number,
      stageTitle: stage.title,
    );
  }

  final between = buildBetweenStagesState(
    progress: progress,
    relocationMilestones: relocationMilestones,
  );
  final inAppCleared = journeyInAppClearedForActiveStage(progress) &&
      stageId == progress.activeStageId;

  // Cleared active stage: returners go Welcome (above); first-run → Waiting.
  if (inAppCleared && !useReturn) {
    if (between.visible) {
      return WaitingBeat(stageId: stageId);
    }
    return WaitingBeat(stageId: stageId);
  }

  if (inAppCleared && useReturn && returnPhase == 'forward') {
    // Picked active cleared stage without a step — step pick is better.
    return StepPickBeat(stageId: stageId);
  }

  // Stage intro until Enter acknowledges (first-run / new stage only).
  if (!useReturn &&
      (!effectiveCursor.introAcknowledged ||
          effectiveCursor.lastCompletedTaskId == null)) {
    return StageIntroBeat(
      stageId: stageId,
      stageNumber: stage.number,
      stageTitle: stage.title,
    );
  }

  if (useReturn && returnPhase == 'forward') {
    // After picking a step, shell sets cue directly; if only stage set → steps.
    return StepPickBeat(stageId: stageId);
  }

  final openTasks = tasks
      .where(
        (t) => _taskOpenForChapters(
          task: t,
          progress: progress,
          isPlus: isPlus,
        ),
      )
      .toList();

  if (openTasks.isEmpty) {
    if (_shouldShowMedal(
      progress: progress,
      stage: stage,
      status: status,
      cursor: effectiveCursor,
    )) {
      return MedalBeat(
        stageId: stageId,
        stageNumber: stage.number,
        stageTitle: stage.title,
      );
    }
    if (useReturn) {
      return const WelcomeBackBeat();
    }
    return WaitingBeat(stageId: stageId);
  }

  final next = openTasks.first;
  return TaskCueBeat(
    stageId: stageId,
    taskId: next.id,
    title: next.def.title,
    softStatusLine: softStatusForTask(next),
  );
}

/// Build TaskCue for any step (including completed reopen).
TaskCueBeat taskCueForStep(JourneyTaskState task) => TaskCueBeat(
      stageId: task.def.stageId,
      taskId: task.id,
      title: task.def.title,
      softStatusLine: softStatusForTask(task),
    );

/// Copy for Overview resume strip.
String chaptersResumeStripLabel({
  required JourneyProgress progress,
  required bool chaptersBootstrapped,
  ChaptersCursor? cursor,
  required bool isPlus,
}) {
  if (!chaptersBootstrapped) {
    return 'Start Stage 1 · short intro';
  }
  if (chaptersHasCompletedStage(progress)) {
    return 'Welcome back · pick a stage';
  }
  final stageId = progress.activeStageId;
  final stage = JourneyCatalog.stageById(stageId);
  final open = progress.tasksForStage(stageId).where(
        (t) => _taskOpenForChapters(
          task: t,
          progress: progress,
          isPlus: isPlus,
        ),
      );
  final openCount = open.length;
  if (openCount == 0) {
    return 'Continue Chapters · Stage ${stage.number}';
  }
  final first = open.first;
  if (openCount == 1) {
    return 'Stage ${stage.number} · ${first.def.title} — Continue';
  }
  return 'Continue Stage ${stage.number} · $openCount tasks in';
}

/// Whether Overview should show the resume strip (JRN-002).
bool shouldShowChaptersResumeStrip({
  required JourneyProgress progress,
  required bool chaptersBootstrapped,
}) {
  if (!FeatureFlags.journeyGuidedPath) return false;
  if (!chaptersBootstrapped) return true;
  if (chaptersHasCompletedStage(progress)) return true;
  final stage1Cleared = journeyInAppClearedForActiveStage(progress) &&
      progress.activeStageId == 'stage-1';
  if (!stage1Cleared && progress.activeStageId == 'stage-1') return true;
  if (progress.activeStageId != 'stage-1') return true;
  return !stage1Cleared;
}
