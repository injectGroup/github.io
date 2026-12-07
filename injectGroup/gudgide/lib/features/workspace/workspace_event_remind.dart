/// Pure remind-time helpers for Workspace calendar events.
///
/// Why: critical booking ACTs default to ~2 days before `dueAt`; non-critical
/// keep a 12-hour heads-up. Members may override with per-event `remindAt`.
library;

/// Default lead before [dueAt] when [remindAt] is unset.
Duration defaultRemindLead({required bool critical}) => critical
    ? const Duration(days: 2)
    : const Duration(hours: 12);

/// Instant the OS local notification / in-app alarm should fire.
///
/// Returns null when there is nothing left to fire. Explicit [remindAt] that is
/// already past or not before [dueAt] is skipped. When [remindAt] is unset and
/// the default lead is already past, falls back to [dueAt] so soon-due events
/// still alarm (otherwise a due-in-10-minutes task would never schedule).
DateTime? effectiveRemindAt({
  required DateTime dueAt,
  required bool critical,
  DateTime? remindAt,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now().toUtc();
  final due = dueAt.toUtc();
  if (!due.isAfter(clock)) return null;

  if (remindAt != null) {
    final override = remindAt.toUtc();
    if (!override.isBefore(due)) return null;
    if (!override.isAfter(clock)) return null;
    return override;
  }

  final lead = due.subtract(defaultRemindLead(critical: critical)).toUtc();
  if (lead.isAfter(clock) && lead.isBefore(due)) return lead;
  // Why: default 12h/2d lead already elapsed — still ring at due.
  return due;
}

/// Write-boundary check: remind must be strictly before due and not in the past.
bool isValidRemindAt({
  required DateTime dueAt,
  required DateTime remindAt,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now().toUtc();
  final due = dueAt.toUtc();
  final remind = remindAt.toUtc();
  if (!remind.isBefore(due)) return false;
  if (!remind.isAfter(clock)) return false;
  return true;
}
