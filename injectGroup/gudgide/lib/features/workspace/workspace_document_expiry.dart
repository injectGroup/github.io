import 'package:gudgide/features/workspace/workspace_models.dart';

/// Lead window and reminder helpers for vault document expiry.
///
/// Why: keep cadence math pure and shared by Documents UI, Calendar mirror,
/// and local OS scheduling (no FCM).
abstract final class WorkspaceDocumentExpiry {
  /// Daily local reminders start this many days before [expiresAt].
  static const int dailyLeadDays = 30;

  /// Single early nudge this many days before [expiresAt] (not daily).
  static const int earlyNudgeDays = 90;

  /// Local clock hour for expiry reminders (member-local timezone).
  static const int reminderHourLocal = 9;

  static String calendarEventId(String docId) => 'doc_expiry_$docId';

  static bool isExpiryCalendarEventId(String id) =>
      id.startsWith('doc_expiry_');

  /// Whole days from [now] local calendar day to [expiresAt] local day.
  /// Negative when already expired.
  static int daysUntilExpiry(DateTime expiresAt, {DateTime? now}) {
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(expiresAt.year, expiresAt.month, expiresAt.day);
    return day.difference(today).inDays;
  }

  /// True when daily reminders should fire (inside lead window or past expiry).
  static bool needsDailyReminder(DateTime expiresAt, {DateTime? now}) {
    return daysUntilExpiry(expiresAt, now: now) <= dailyLeadDays;
  }

  /// True when Documents should treat the row as “expiring soon” for filters.
  static bool isExpiringSoon(DateTime expiresAt, {DateTime? now}) {
    final days = daysUntilExpiry(expiresAt, now: now);
    return days <= dailyLeadDays;
  }

  static String chipLabel(DateTime expiresAt, {DateTime? now}) {
    final days = daysUntilExpiry(expiresAt, now: now);
    if (days < 0) {
      final ago = -days;
      if (ago == 1) return 'Expired yesterday';
      return 'Expired $ago days ago';
    }
    if (days == 0) return 'Expires today';
    if (days == 1) return 'Expires tomorrow';
    return 'Expires in $days days';
  }

  static String calendarTitle(String documentTitle) {
    final t = documentTitle.trim();
    final base = t.isEmpty ? 'Document' : t;
    return '$base expires';
  }

  /// Due instant for the Calendar mirror (local noon on the expiry day).
  static DateTime calendarDueAt(DateTime expiresAt) {
    final local = DateTime(
      expiresAt.year,
      expiresAt.month,
      expiresAt.day,
      12,
    );
    return local.toUtc();
  }

  /// Next local 09:00 for daily / nudge schedules (or [from] if already later).
  static DateTime nextReminderLocal({DateTime? from}) {
    final n = from ?? DateTime.now();
    var candidate = DateTime(n.year, n.month, n.day, reminderHourLocal);
    if (!candidate.isAfter(n)) {
      candidate = candidate.add(const Duration(days: 1));
    }
    return candidate;
  }

  /// Local 09:00 on the early-nudge calendar day (`expiresAt − 90d`).
  static DateTime earlyNudgeFireAt(DateTime expiresAt) {
    final day = DateTime(expiresAt.year, expiresAt.month, expiresAt.day)
        .subtract(const Duration(days: earlyNudgeDays));
    return DateTime(day.year, day.month, day.day, reminderHourLocal);
  }

  /// True when the one-shot 90-day nudge is still in the future.
  ///
  /// Why: schedule as soon as we know expiry (even >90d out); skip once the
  /// nudge day has passed or the daily lead window has taken over.
  static bool needsEarlyNudge(DateTime expiresAt, {DateTime? now}) {
    final days = daysUntilExpiry(expiresAt, now: now);
    if (days <= dailyLeadDays) return false;
    final n = now ?? DateTime.now();
    return earlyNudgeFireAt(expiresAt).isAfter(n);
  }

  static WorkspaceCalendarEvent calendarEventFor({
    required String docId,
    required String title,
    required DateTime expiresAt,
  }) {
    return WorkspaceCalendarEvent(
      id: calendarEventId(docId),
      title: calendarTitle(title),
      dueAt: calendarDueAt(expiresAt),
      source: WorkspaceEventSource.manual,
      status: WorkspaceEventStatus.pending,
      critical: true,
      colorState: 'normal',
      ruleKey: 'document_expiry',
    );
  }
}
