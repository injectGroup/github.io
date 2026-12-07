/// Pure remind-time helpers for Workspace calendar events.
///
/// Why: members set Event date/time expecting the alarm then. Critical Journey
/// bookings still get an early ~2d heads-up. Optional `remindAt` overrides.
library;

/// Default early lead before [dueAt] for critical Journey bookings only.
Duration defaultRemindLead({required bool critical}) => critical
    ? const Duration(days: 2)
    : Duration.zero;

/// Instant the OS local notification / in-app alarm should fire.
///
/// - Explicit [remindAt]: used when still in the future and before [dueAt]
/// - Critical + no override: ~2 days before due (falls back to due if past)
/// - Non-critical + no override: alarm at [dueAt] (the time the member picked)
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

  if (!critical) return due;

  final lead = due.subtract(defaultRemindLead(critical: true)).toUtc();
  if (lead.isAfter(clock) && lead.isBefore(due)) return lead;
  // Why: 2d lead already elapsed — still ring at the booking time.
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
