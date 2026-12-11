/// Sealed Journey Chapters beats (JRN-002) — derived from Journey state.
sealed class ChapterBeat {
  const ChapterBeat();
}

/// Bootstrap lane: B1 welcome+path, B2 arrival target (shell sub-steps).
final class BootstrapBeat extends ChapterBeat {
  const BootstrapBeat();
}

/// Returning member — lifetime re-entry (no medal replay).
final class WelcomeBackBeat extends ChapterBeat {
  const WelcomeBackBeat({this.betweenStagesHint});

  /// Optional one-line ACT wait hint (peer/wait stays off the medal).
  final String? betweenStagesHint;
}

/// Choose a stage to continue (return lane).
final class StagePickBeat extends ChapterBeat {
  const StagePickBeat();
}

/// Choose a step inside [stageId] (return lane).
final class StepPickBeat extends ChapterBeat {
  const StepPickBeat({required this.stageId});

  final String stageId;
}

final class StageIntroBeat extends ChapterBeat {
  const StageIntroBeat({
    required this.stageId,
    required this.stageNumber,
    required this.stageTitle,
  });

  final String stageId;
  final int stageNumber;
  final String stageTitle;
}

/// Title card before opening [TaskWorkspaceSheet] for [taskId].
final class TaskCueBeat extends ChapterBeat {
  const TaskCueBeat({
    required this.stageId,
    required this.taskId,
    required this.title,
    this.softStatusLine,
  });

  final String stageId;
  final String taskId;
  final String title;

  /// e.g. "Still open — draft saved · not yet verified"
  final String? softStatusLine;
}

/// JRN-001 Between Stages waiting room (peer teaser lives here only).
final class WaitingBeat extends ChapterBeat {
  const WaitingBeat({required this.stageId});

  final String stageId;
}

final class RevisionBeat extends ChapterBeat {
  const RevisionBeat({
    required this.stageId,
    required this.taskId,
    required this.title,
  });

  final String stageId;
  final String taskId;
  final String title;
}

final class SelfAttestBeat extends ChapterBeat {
  const SelfAttestBeat({
    required this.stageId,
    required this.taskId,
    required this.title,
  });

  final String stageId;
  final String taskId;
  final String title;
}

final class MedalBeat extends ChapterBeat {
  const MedalBeat({
    required this.stageId,
    required this.stageNumber,
    required this.stageTitle,
  });

  final String stageId;
  final int stageNumber;
  final String stageTitle;
}

final class StageLockedBeat extends ChapterBeat {
  const StageLockedBeat({
    required this.stageId,
    required this.reason,
  });

  final String stageId;

  /// `plus` | `coming_soon` | `date_gate`
  final String reason;
}

String chapterBeatTypeName(ChapterBeat beat) => switch (beat) {
      BootstrapBeat() => 'bootstrap',
      WelcomeBackBeat() => 'welcome_back',
      StagePickBeat() => 'stage_pick',
      StepPickBeat() => 'step_pick',
      StageIntroBeat() => 'stage_intro',
      TaskCueBeat() => 'task_cue',
      WaitingBeat() => 'waiting',
      RevisionBeat() => 'revision',
      SelfAttestBeat() => 'self_attest',
      MedalBeat() => 'medal',
      StageLockedBeat() => 'stage_locked',
    };
