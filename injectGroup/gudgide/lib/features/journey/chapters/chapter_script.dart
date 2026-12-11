import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/between_stages.dart';
import 'package:gudgide/features/journey/chapters/chapter_beat.dart';
import 'package:gudgide/features/journey/chapters/chapters_cursor.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';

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
  if (_taskDone(task)) return null;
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

/// Resolve the single current Chapters beat from Journey state + cursor.
ChapterBeat? resolveChapterBeat({
  required JourneyProgress progress,
  required bool isPlus,
  required bool chaptersBootstrapped,
  ChaptersCursor? cursor,
  Map<String, dynamic>? relocationMilestones,
}) {
  if (!FeatureFlags.journeyGuidedPath) return null;

  if (!chaptersBootstrapped) {
    return const BootstrapBeat();
  }

  final stageId = progress.activeStageId;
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

  // Medal: stage completed and medal not yet acked in cursor.
  if (status == JourneyStageUiStatus.completed &&
      !effectiveCursor.isMedalAcknowledged(stageId)) {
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
  final inAppCleared = journeyInAppClearedForActiveStage(progress);

  if (inAppCleared) {
    if (between.visible) {
      return WaitingBeat(stageId: stageId);
    }
    // Cleared and no wait surface — still show waiting-calm or medal already acked.
    if (status == JourneyStageUiStatus.completed &&
        effectiveCursor.isMedalAcknowledged(stageId)) {
      return WaitingBeat(stageId: stageId);
    }
    if (status == JourneyStageUiStatus.active && inAppCleared) {
      return WaitingBeat(stageId: stageId);
    }
  }

  // Stage intro until Enter acknowledges.
  if (!effectiveCursor.introAcknowledged ||
      effectiveCursor.lastCompletedTaskId == null) {
    return StageIntroBeat(
      stageId: stageId,
      stageNumber: stage.number,
      stageTitle: stage.title,
    );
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
    if (status == JourneyStageUiStatus.completed) {
      return MedalBeat(
        stageId: stageId,
        stageNumber: stage.number,
        stageTitle: stage.title,
      );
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
  // Show until Stage 1 in-app work is cleared, or whenever mid-cursor on any stage.
  final stage1Cleared = journeyInAppClearedForActiveStage(progress) &&
      progress.activeStageId == 'stage-1';
  if (!chaptersBootstrapped) return true;
  if (!stage1Cleared && progress.activeStageId == 'stage-1') return true;
  if (progress.activeStageId != 'stage-1') return true;
  return !stage1Cleared;
}
