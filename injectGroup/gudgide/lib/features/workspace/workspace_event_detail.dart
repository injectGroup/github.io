/// Resolve display context for a Workspace calendar event detail sheet.
///
/// Why: the sheet must explain what a deadline is — especially Journey-linked
/// rows — without forcing the member into Edit just to learn the purpose.
library;

import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

/// Journey stage + step labels when [WorkspaceCalendarEvent.journeyTaskId] resolves.
class WorkspaceEventJourneyContext {
  const WorkspaceEventJourneyContext({
    required this.stageTitle,
    required this.stepTitle,
    this.stageNumber,
    this.blurb,
  });

  final String stageTitle;
  final String stepTitle;
  final int? stageNumber;
  final String? blurb;

  String get stageLine {
    final n = stageNumber;
    if (n == null) return stageTitle;
    return 'Stage $n · $stageTitle';
  }
}

WorkspaceEventJourneyContext? resolveWorkspaceEventJourneyContext({
  required WorkspaceCalendarEvent event,
  JourneyProgress? progress,
}) {
  final taskId = event.journeyTaskId?.trim();
  if (taskId == null || taskId.isEmpty || progress == null) return null;

  JourneyTaskState? task;
  for (final t in progress.tasks) {
    if (t.id == taskId) {
      task = t;
      break;
    }
  }
  if (task == null) return null;

  final stage = JourneyCatalog.stageById(task.def.stageId);
  final blurb = (task.def.learnBody ?? task.def.openingAsk ?? stage.summary)
      .trim();
  return WorkspaceEventJourneyContext(
    stageTitle: stage.title,
    stageNumber: stage.number,
    stepTitle: task.def.title,
    blurb: blurb.isEmpty ? null : blurb,
  );
}

String workspaceEventSourceLabel(WorkspaceEventSource source) => switch (source) {
      WorkspaceEventSource.journey => 'Journey',
      WorkspaceEventSource.aiRule => 'Rule deadline',
      WorkspaceEventSource.manual => 'Manual',
    };

String workspaceEventStatusLabel(WorkspaceCalendarEvent event) {
  if (event.isMissed) return 'Missed';
  return switch (event.status) {
    WorkspaceEventStatus.done => 'Done',
    WorkspaceEventStatus.missed => 'Missed',
    WorkspaceEventStatus.pending => 'Pending',
  };
}
