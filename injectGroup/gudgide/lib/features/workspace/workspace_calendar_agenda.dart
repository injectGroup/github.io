/// Pure agenda scope + filter for Workspace Calendar Day / Week / Month.
///
/// Why: the list under the chrome must follow the visible range (and optional
/// month day pin). Filter chips (Items · Due soon · Done) only narrow that
/// scoped set — they must not reintroduce month-wide “Coming up” leakage.
library;

import 'package:gudgide/features/workspace/workspace_calendar_chrome.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

/// Which subset of the scoped agenda is shown under the filter chips.
enum WorkspaceAgendaFilter { items, dueSoon, done }

/// How many civil days ahead still count as “due soon” (inclusive of today).
const int kWorkspaceDueSoonHorizonDays = 7;

/// Sunday-first week start (matches calendar chrome).
DateTime workspaceWeekStart(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  return d.subtract(Duration(days: d.weekday % 7));
}

bool workspaceSameCivilDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

bool workspaceEventOnDay(WorkspaceCalendarEvent event, DateTime day) {
  final local = event.dueAt.toLocal();
  return workspaceSameCivilDay(local, day);
}

bool workspaceEventInWeek(WorkspaceCalendarEvent event, DateTime dayInWeek) {
  final start = workspaceWeekStart(dayInWeek);
  final end = start.add(const Duration(days: 6));
  final local = event.dueAt.toLocal();
  final civil = DateTime(local.year, local.month, local.day);
  return !civil.isBefore(start) && !civil.isAfter(end);
}

bool workspaceEventInMonth(WorkspaceCalendarEvent event, DateTime monthAnchor) {
  final local = event.dueAt.toLocal();
  return local.year == monthAnchor.year && local.month == monthAnchor.month;
}

/// Events visible for the current chrome selection.
///
/// - Day: selected civil day only.
/// - Week: Sunday–Saturday containing [selectedDay].
/// - Month: whole month when [monthDayFilterActive] is false; otherwise the
///   selected day only (tap a day to pin; tap again to clear — caller owns that).
List<WorkspaceCalendarEvent> scopeWorkspaceAgendaEvents({
  required List<WorkspaceCalendarEvent> all,
  required WorkspaceCalendarView view,
  required DateTime selectedDay,
  bool monthDayFilterActive = false,
}) {
  switch (view) {
    case WorkspaceCalendarView.day:
      return all.where((e) => workspaceEventOnDay(e, selectedDay)).toList();
    case WorkspaceCalendarView.week:
      return all.where((e) => workspaceEventInWeek(e, selectedDay)).toList();
    case WorkspaceCalendarView.month:
      if (monthDayFilterActive) {
        return all.where((e) => workspaceEventOnDay(e, selectedDay)).toList();
      }
      return all
          .where((e) => workspaceEventInMonth(e, selectedDay))
          .toList();
  }
}

bool workspaceEventIsDueSoon(
  WorkspaceCalendarEvent event, {
  DateTime? now,
  int horizonDays = kWorkspaceDueSoonHorizonDays,
}) {
  if (event.status == WorkspaceEventStatus.done) return false;
  // Missed / overdue pending still belong in “due soon” attention.
  if (event.isMissed || event.status == WorkspaceEventStatus.missed) {
    return true;
  }
  if (event.status != WorkspaceEventStatus.pending) return false;
  final anchor = now ?? DateTime.now();
  final today = DateTime(anchor.year, anchor.month, anchor.day);
  final due = event.dueAt.toLocal();
  final dueDay = DateTime(due.year, due.month, due.day);
  final delta = dueDay.difference(today).inDays;
  return delta <= horizonDays;
}

bool workspaceEventIsDone(WorkspaceCalendarEvent event) =>
    event.status == WorkspaceEventStatus.done;

List<WorkspaceCalendarEvent> filterWorkspaceAgendaEvents({
  required List<WorkspaceCalendarEvent> scoped,
  required WorkspaceAgendaFilter filter,
  DateTime? now,
}) {
  switch (filter) {
    case WorkspaceAgendaFilter.items:
      return List<WorkspaceCalendarEvent>.from(scoped);
    case WorkspaceAgendaFilter.dueSoon:
      return scoped
          .where((e) => workspaceEventIsDueSoon(e, now: now))
          .toList();
    case WorkspaceAgendaFilter.done:
      return scoped.where(workspaceEventIsDone).toList();
  }
}

({int items, int dueSoon, int done}) workspaceAgendaCounts(
  List<WorkspaceCalendarEvent> scoped, {
  DateTime? now,
}) {
  var dueSoon = 0;
  var done = 0;
  for (final e in scoped) {
    if (workspaceEventIsDone(e)) {
      done++;
    } else if (workspaceEventIsDueSoon(e, now: now)) {
      dueSoon++;
    }
  }
  return (items: scoped.length, dueSoon: dueSoon, done: done);
}
