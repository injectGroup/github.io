/// Pure remind-time helpers for Workspace calendar events.
///
/// Why: critical booking ACTs default to ~2 days before `dueAt`; non-critical
/// keep a 12-hour heads-up. Members may override with per-event `remindAt`.
library;

/// Default lead before [dueAt] when [remindAt] is unset.
Duration defaultRemindLead({required bool critical}) => critical
    ? const Duration(days: 2)
    : const Duration(hours: 12);

/// Instant the OS local notification should fire.
///
/// Returns null when the computed/override time is not in the future relative
/// to [now] (caller skips scheduling).
DateTime? effectiveRemindAt({
  required DateTime dueAt,
  required bool critical,
  DateTime? remindAt,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now().toUtc();
  final due = dueAt.toUtc();
  final candidate = (remindAt ?? due.subtract(defaultRemindLead(critical: critical)))
      .toUtc();
  if (!candidate.isBefore(due)) return null;
  if (!candidate.isAfter(clock)) return null;
  return candidate;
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
