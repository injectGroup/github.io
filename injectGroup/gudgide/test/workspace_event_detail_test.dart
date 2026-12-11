import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/workspace/workspace_event_detail.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
  test('fromMap / toFirestore round-trips notes', () {
    final event = WorkspaceCalendarEvent(
      id: 'manual_abc',
      title: 'Clinic',
      dueAt: DateTime.utc(2026, 12, 6, 12),
      source: WorkspaceEventSource.manual,
      notes: 'Bring passport copy',
    );
    final mapped = WorkspaceCalendarEvent.fromMap(event.toFirestore());
    expect(mapped.notes, 'Bring passport copy');
  });

  test('fromMap treats blank notes as null', () {
    final mapped = WorkspaceCalendarEvent.fromMap({
      'id': 'manual_x',
      'title': 'X',
      'dueAt': '2026-12-06T12:00:00.000Z',
      'source': 'manual',
      'status': 'pending',
      'notes': '   ',
    });
    expect(mapped.notes, isNull);
  });

  test('fromMap / toFirestore round-trips linkedGoalId', () {
    final event = WorkspaceCalendarEvent(
      id: 'manual_g',
      title: 'Goal check-in · Fund',
      dueAt: DateTime.utc(2026, 2, 1),
      source: WorkspaceEventSource.manual,
      linkedGoalId: 'goal-abc',
    );
    final mapped = WorkspaceCalendarEvent.fromMap(event.toFirestore());
    expect(mapped.linkedGoalId, 'goal-abc');
  });

  test('fromMap treats blank linkedGoalId as null', () {
    final mapped = WorkspaceCalendarEvent.fromMap({
      'id': 'manual_1',
      'title': 'Task',
      'dueAt': '2026-12-06T12:00:00.000Z',
      'source': 'manual',
      'status': 'pending',
      'linkedGoalId': '   ',
    });
    expect(mapped.linkedGoalId, isNull);
  });

  test('resolves Journey stage and step when task id matches', () {
    final def = JourneyCatalog.allTasks.first;
    final progress = JourneyProgress(
      activeStageId: def.stageId,
      tasks: [
        JourneyTaskState(id: def.id, def: def),
      ],
    );
    final event = WorkspaceCalendarEvent(
      id: 'journey_${def.id}',
      title: def.title,
      dueAt: DateTime.utc(2026, 12, 6),
      source: WorkspaceEventSource.journey,
      journeyTaskId: def.id,
    );
    final ctx = resolveWorkspaceEventJourneyContext(
      event: event,
      progress: progress,
    );
    expect(ctx, isNotNull);
    expect(ctx!.stepTitle, def.title);
    expect(ctx.stageTitle, isNotEmpty);
    expect(ctx.stageLine, contains('Stage'));
  });

  test('returns null Journey context for manual events', () {
    final event = WorkspaceCalendarEvent(
      id: 'manual_1',
      title: 'Reminder test',
      dueAt: DateTime.utc(2026, 12, 6),
      source: WorkspaceEventSource.manual,
    );
    expect(
      resolveWorkspaceEventJourneyContext(event: event, progress: null),
      isNull,
    );
  });
}
