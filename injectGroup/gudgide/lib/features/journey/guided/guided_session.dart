import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/features/journey/between_stages.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';

/// Sealed Guided path beats (Path + Host v2).
sealed class GuidedBeat {
  const GuidedBeat();
}

final class GuidedIntroBeat extends GuidedBeat {
  const GuidedIntroBeat();
}

final class GuidedStageDoorBeat extends GuidedBeat {
  const GuidedStageDoorBeat({
    required this.stageId,
    required this.title,
    required this.body,
  });

  final String stageId;
  final String title;
  final String body;
}

final class GuidedTaskBeat extends GuidedBeat {
  const GuidedTaskBeat({
    required this.stageId,
    required this.taskId,
    required this.title,
  });

  final String stageId;
  final String taskId;
  final String title;
}

final class GuidedCelebrationBeat extends GuidedBeat {
  const GuidedCelebrationBeat({
    required this.taskTitle,
  });

  final String taskTitle;
}

final class GuidedPlusLockedBeat extends GuidedBeat {
  const GuidedPlusLockedBeat();
}

final class GuidedComingSoonBeat extends GuidedBeat {
  const GuidedComingSoonBeat();
}

final class GuidedBetweenStagesBeat extends GuidedBeat {
  const GuidedBetweenStagesBeat();
}

final class GuidedStageClearBeat extends GuidedBeat {
  const GuidedStageClearBeat();
}

/// Path progress for the ring / dots chrome.
class GuidedPathProgress {
  const GuidedPathProgress({
    required this.stageTitle,
    required this.completedNodes,
    required this.totalNodes,
    required this.activeIndex,
  });

  final String stageTitle;
  final int completedNodes;
  final int totalNodes;

  /// Index of the current open task node (0-based among totalNodes).
  final int activeIndex;

  double get fraction =>
      totalNodes <= 0 ? 0 : completedNodes / totalNodes;
}

GuidedPathProgress guidedPathProgressFor(JourneyProgress progress) {
  final stage = JourneyCatalog.stageById(progress.activeStageId);
  final tasks = progress.tasksForStage(progress.activeStageId);
  final total = tasks.length;
  var completed = 0;
  var active = 0;
  for (var i = 0; i < tasks.length; i++) {
    final t = tasks[i];
    if (t.status == JourneyTaskStatus.verified ||
        t.status == JourneyTaskStatus.selfAttested) {
      completed++;
      active = i + 1;
    } else if (active == completed) {
      active = i;
      break;
    }
  }
  if (completed >= total && total > 0) active = total - 1;
  return GuidedPathProgress(
    stageTitle: 'Stage ${stage.number} · ${stage.title}',
    completedNodes: completed,
    totalNodes: total == 0 ? 1 : total,
    activeIndex: active.clamp(0, total == 0 ? 0 : total - 1),
  );
}

/// Build Guided v2 beat list for the active stage.
List<GuidedBeat> buildGuidedBeats({
  required JourneyProgress progress,
  required bool isPlus,
  Map<String, dynamic>? relocationMilestones,
  bool includeIntro = true,
}) {
  if (!FeatureFlags.journeyGuidedPath) return const [];

  final out = <GuidedBeat>[];
  if (includeIntro) out.add(const GuidedIntroBeat());

  final stageId = progress.activeStageId;
  final stage = JourneyCatalog.stageById(stageId);
  final status = progress.statusFor(stageId);

  if (status == JourneyStageUiStatus.comingSoon || stage.comingSoon) {
    out.add(const GuidedComingSoonBeat());
    return out;
  }

  if (!journeyStageUnlockedFor(stageId: stageId, isPlus: isPlus)) {
    out.add(const GuidedPlusLockedBeat());
    return out;
  }

  out.add(
    GuidedStageDoorBeat(
      stageId: stageId,
      title: 'Stage ${stage.number} · ${stage.title}',
      body: GudgideJourneyVoice.stageDoorBody,
    ),
  );

  for (final task in progress.tasksForStage(stageId)) {
    if (task.status == JourneyTaskStatus.verified ||
        task.status == JourneyTaskStatus.selfAttested) {
      continue;
    }
    if (task.status == JourneyTaskStatus.locked &&
        !journeyTaskOpenForPlan(
          stageStatus: status,
          stageId: stageId,
          isPlus: isPlus,
        )) {
      continue;
    }
    out.add(
      GuidedTaskBeat(
        stageId: stageId,
        taskId: task.id,
        title: task.def.title,
      ),
    );
  }

  final between = buildBetweenStagesState(
    progress: progress,
    relocationMilestones: relocationMilestones,
  );
  if (between.visible) {
    out.add(const GuidedBetweenStagesBeat());
  } else {
    out.add(const GuidedStageClearBeat());
  }
  return out;
}
