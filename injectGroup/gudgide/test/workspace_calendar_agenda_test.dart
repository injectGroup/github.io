import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_calendar_agenda.dart';
import 'package:gudgide/features/workspace/workspace_calendar_chrome.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

WorkspaceCalendarEvent _event({
  required String id,
  required DateTime dueAt,
  WorkspaceEventStatus status = WorkspaceEventStatus.pending,
  bool missed = false,
}) {
  return WorkspaceCalendarEvent(
    id: id,
    title: id,
    dueAt: dueAt.toUtc(),
    source: WorkspaceEventSource.manual,
    status: missed ? WorkspaceEventStatus.missed : status,
    colorState: missed ? 'missed' : 'normal',
  );
}

void main() {
  final today = DateTime(2026, 3, 11);
  final tomorrow = DateTime(2026, 3, 12);
  final nextWeek = DateTime(2026, 3, 18);
  final laterMonth = DateTime(2026, 4, 2);

  final events = [
    _event(id: 'today', dueAt: today),
    _event(id: 'tomorrow', dueAt: tomorrow),
    _event(id: 'week-edge', dueAt: DateTime(2026, 3, 14)), // Sat same week
    _event(id: 'next-week', dueAt: nextWeek),
    _event(id: 'done-today', dueAt: today, status: WorkspaceEventStatus.done),
    _event(id: 'missed', dueAt: DateTime(2026, 3, 1), missed: true),
    _event(id: 'april', dueAt: laterMonth),
  ];

  group('scopeWorkspaceAgendaEvents', () {
    test('day view keeps only the selected civil day', () {
      final scoped = scopeWorkspaceAgendaEvents(
        all: events,
        view: WorkspaceCalendarView.day,
        selectedDay: today,
      );
      expect(scoped.map((e) => e.id), containsAll(['today', 'done-today']));
      expect(scoped.map((e) => e.id), isNot(contains('tomorrow')));
    });

    test('week view keeps the Sunday–Saturday containing the day', () {
      // 2026-03-11 is Wednesday; week is Sun 8 → Sat 14.
      final scoped = scopeWorkspaceAgendaEvents(
        all: events,
        view: WorkspaceCalendarView.week,
        selectedDay: today,
      );
      final ids = scoped.map((e) => e.id).toSet();
      expect(ids.contains('today'), isTrue);
      expect(ids.contains('tomorrow'), isTrue);
      expect(ids.contains('week-edge'), isTrue);
      expect(ids.contains('next-week'), isFalse);
      expect(ids.contains('april'), isFalse);
    });

    test('month view without pin returns the whole month', () {
      final scoped = scopeWorkspaceAgendaEvents(
        all: events,
        view: WorkspaceCalendarView.month,
        selectedDay: today,
        monthDayFilterActive: false,
      );
      final ids = scoped.map((e) => e.id).toSet();
      expect(ids.contains('today'), isTrue);
      expect(ids.contains('next-week'), isTrue);
      expect(ids.contains('missed'), isTrue);
      expect(ids.contains('april'), isFalse);
    });

    test('month view with pin returns only the selected day', () {
      final scoped = scopeWorkspaceAgendaEvents(
        all: events,
        view: WorkspaceCalendarView.month,
        selectedDay: today,
        monthDayFilterActive: true,
      );
      expect(scoped.map((e) => e.id).toSet(), {'today', 'done-today'});
    });
  });

  group('filterWorkspaceAgendaEvents', () {
    test('due soon is the default attention set', () {
      final scoped = scopeWorkspaceAgendaEvents(
        all: events,
        view: WorkspaceCalendarView.month,
        selectedDay: today,
      );
      final dueSoon = filterWorkspaceAgendaEvents(
        scoped: scoped,
        filter: WorkspaceAgendaFilter.dueSoon,
        now: today,
      );
      final ids = dueSoon.map((e) => e.id).toSet();
      expect(ids.contains('today'), isTrue);
      expect(ids.contains('tomorrow'), isTrue);
      expect(ids.contains('missed'), isTrue);
      expect(ids.contains('done-today'), isFalse);
    });

    test('done filter returns completed only', () {
      final scoped = scopeWorkspaceAgendaEvents(
        all: events,
        view: WorkspaceCalendarView.day,
        selectedDay: today,
      );
      final done = filterWorkspaceAgendaEvents(
        scoped: scoped,
        filter: WorkspaceAgendaFilter.done,
        now: today,
      );
      expect(done.map((e) => e.id), ['done-today']);
    });

    test('counts match scoped totals', () {
      final scoped = scopeWorkspaceAgendaEvents(
        all: events,
        view: WorkspaceCalendarView.day,
        selectedDay: today,
      );
      final counts = workspaceAgendaCounts(scoped, now: today);
      expect(counts.items, 2);
      expect(counts.done, 1);
      expect(counts.dueSoon, 1);
    });
  });
}
