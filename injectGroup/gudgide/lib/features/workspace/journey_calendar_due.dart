/// Pure helpers: when a Journey task may appear on Workspace Calendar.
///
/// Why: inventing due dates from task-id hashes filled brand-new calendars
/// with fake deadlines before the member confirmed any timeline.

/// Confirmed due for calendar — completion stamp only until Journey exposes
/// an explicit member/system `dueAt`.
DateTime? confirmedJourneyCalendarDue({DateTime? completedAt}) {
  final done = completedAt;
  if (done == null) return null;
  return done.toUtc();
}

/// Whether an existing journey_* calendar row should survive a mirror refresh.
///
/// Keeps rows the member explicitly reminded, or tasks with a confirmed due.
/// Drops hash-invented pending mirrors that made new accounts look busy.
bool keepJourneyCalendarEventOnMirror({
  required DateTime? confirmedDue,
  DateTime? remindAt,
}) {
  if (confirmedDue != null) return true;
  if (remindAt != null) return true;
  return false;
}
