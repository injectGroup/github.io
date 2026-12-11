import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/features/journey/between_stages.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';

/// One full-screen beat in Guided path (v1: active stage only).
enum JourneyGuidedBeatKind {
  intro,
  stageDoor,
  task,
  plusLocked,
  comingSoon,
  betweenStages,
  stageClear,
}

class JourneyGuidedBeat {
  const JourneyGuidedBeat({
    required this.kind,
    this.stageId,
    this.taskId,
    this.title = '',
    this.body = '',
  });

  final JourneyGuidedBeatKind kind;
  final String? stageId;
  final String? taskId;
  final String title;
  final String body;
}

/// Build the Guided path beat list for the current Journey state.
List<JourneyGuidedBeat> buildJourneyGuidedBeats({
  required JourneyProgress progress,
  required bool isPlus,
  Map<String, dynamic>? relocationMilestones,
  bool includeIntro = true,
}) {
  if (!FeatureFlags.journeyGuidedPath) return const [];

  final out = <JourneyGuidedBeat>[];
  if (includeIntro) {
    out.add(
      const JourneyGuidedBeat(
        kind: JourneyGuidedBeatKind.intro,
        title: GudgideJourneyVoice.guidedIntroTitle,
        body: GudgideJourneyVoice.guidedIntroBody,
      ),
    );
  }

  final stageId = progress.activeStageId;
  final stage = JourneyCatalog.stageById(stageId);
  final status = progress.statusFor(stageId);

  if (status == JourneyStageUiStatus.comingSoon || stage.comingSoon) {
    out.add(
      JourneyGuidedBeat(
        kind: JourneyGuidedBeatKind.comingSoon,
        stageId: stageId,
        title: GudgideJourneyVoice.comingSoonTitle,
        body: GudgideJourneyVoice.comingSoonBody,
      ),
    );
    return out;
  }

  if (!journeyStageUnlockedFor(stageId: stageId, isPlus: isPlus)) {
    out.add(
      JourneyGuidedBeat(
        kind: JourneyGuidedBeatKind.plusLocked,
        stageId: stageId,
        title: GudgideJourneyVoice.plusLockedTitle,
        body: GudgideJourneyVoice.plusLockedBody,
      ),
    );
    return out;
  }

  out.add(
    JourneyGuidedBeat(
      kind: JourneyGuidedBeatKind.stageDoor,
      stageId: stageId,
      title: 'Stage ${stage.number} · ${stage.title}',
      body: GudgideJourneyVoice.stageDoorBody,
    ),
  );

  final tasks = progress.tasksForStage(stageId);
  for (final task in tasks) {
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
      JourneyGuidedBeat(
        kind: JourneyGuidedBeatKind.task,
        stageId: stageId,
        taskId: task.id,
        title: task.def.title,
        body: '',
      ),
    );
  }

  final between = buildBetweenStagesState(
    progress: progress,
    relocationMilestones: relocationMilestones,
  );
  if (between.visible) {
    out.add(
      JourneyGuidedBeat(
        kind: JourneyGuidedBeatKind.betweenStages,
        stageId: stageId,
        title: GudgideJourneyVoice.betweenStagesTitle,
        body: GudgideJourneyVoice.betweenStagesBody,
      ),
    );
  } else {
    out.add(
      JourneyGuidedBeat(
        kind: JourneyGuidedBeatKind.stageClear,
        stageId: stageId,
        title: GudgideJourneyVoice.stageClearTitle,
        body: GudgideJourneyVoice.stageClearBody,
      ),
    );
  }

  return out;
}
