import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/workspace/workspace_document_expiry.dart';
import 'package:gudgide/features/workspace/workspace_event_remind.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/native_reminder_alarm.dart';

/// In-process Workspace reminder alarm timer + resume catch-up.
///
/// Why: iOS suspends Dart timers when the app is exited. OS locals still notify,
/// but the full-screen ringing UI needs the process. On resume (and after
/// sync), [checkOverdue] opens [ReminderAlarmLaunch] for any due/missed slot
/// that was not acknowledged yet.
class ReminderAlarmWatch {
  ReminderAlarmWatch._();

  static final ReminderAlarmWatch instance = ReminderAlarmWatch._();

  /// How long after fire time we still surface a missed alarm on resume.
  static const catchUpWindow = Duration(hours: 24);

  Timer? _timer;
  List<_AlarmSlot> _slots = const [];
  final Set<String> _acknowledged = <String>{};
  bool _enabled = true;

  @visibleForTesting
  List<_AlarmSlot> get debugSlots => List.unmodifiable(_slots);

  @visibleForTesting
  Set<String> get debugAcknowledged => Set.unmodifiable(_acknowledged);

  /// Rebuild upcoming (+ recently missed) alarm slots from calendar events.
  void reschedule(
    List<WorkspaceCalendarEvent> events, {
    required bool notificationsEnabled,
    DateTime? now,
  }) {
    _timer?.cancel();
    _timer = null;
    _enabled = notificationsEnabled;
    if (kIsWeb || !notificationsEnabled) {
      _slots = const [];
      return;
    }
    final clock = now ?? DateTime.now().toUtc();
    final next = <_AlarmSlot>[];
    for (final event in events) {
      if (event.status != WorkspaceEventStatus.pending) continue;
      if (WorkspaceDocumentExpiry.isExpiryCalendarEventId(event.id)) continue;
      final fireAt = _fireAtForEvent(event, clock: clock);
      if (fireAt == null) continue;
      final slot = _slotFor(event, fireAt: fireAt);
      if (_acknowledged.contains(slot.key)) continue;
      next.add(slot);
    }
    next.sort((a, b) => a.fireAt.compareTo(b.fireAt));
    _slots = next;
    // Why: catch alarms missed while exited before arming the next timer.
    checkOverdue(now: clock);
    _armNext(clock: clock);
  }

  void clear() {
    _timer?.cancel();
    _timer = null;
    _slots = const [];
  }

  /// Member completed swipe-to-open — do not re-present this fire on resume.
  void acknowledge(NotificationOpenTarget target, {DateTime? fireAt}) {
    final key = _keyFor(
      fireAt: fireAt ?? DateTime.now().toUtc(),
      body: target.body ?? target.title ?? target.deepLink ?? '',
      day: target.calendarDay,
    );
    // Why: also acknowledge by body+day so catch-up slots match after restart.
    _acknowledged.add(key);
    if (target.body != null && target.calendarDay != null) {
      _acknowledged.add(
        _keyFor(
          fireAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
          body: target.body!,
          day: target.calendarDay,
        ),
      );
    }
  }

  /// Call when the app returns to foreground after exit/background.
  ///
  /// Returns true if an overdue alarm was presented.
  bool onAppResumed({DateTime? now}) {
    if (!_enabled || kIsWeb) return false;
    final clock = now ?? DateTime.now().toUtc();
    final presented = checkOverdue(now: clock);
    _armNext(clock: clock);
    return presented;
  }

  /// Soft calendar open → full-screen alarm when a matching overdue slot exists.
  ///
  /// Returns true when [ReminderAlarmLaunch] was requested.
  bool promoteToAlarmIfOverdue(NotificationOpenTarget target, {DateTime? now}) {
    if (!_enabled || kIsWeb) return false;
    if (ReminderAlarmLaunch.presenting) return true;
    final clock = now ?? DateTime.now().toUtc();
    final body = target.body?.trim() ?? '';
    final day = target.calendarDay;
    _AlarmSlot? match;
    for (final slot in _slots) {
      if (_acknowledged.contains(slot.key) ||
          _acknowledged.contains(slot.stableKey)) {
        continue;
      }
      if (slot.fireAt.isAfter(clock)) continue;
      final slotBody = slot.target.body?.trim() ?? '';
      final bodyOk = body.isEmpty || slotBody == body;
      final dayOk = day == null ||
          (slot.target.calendarDay != null &&
              slot.target.calendarDay!.year == day.year &&
              slot.target.calendarDay!.month == day.month &&
              slot.target.calendarDay!.day == day.day);
      if (bodyOk && dayOk) {
        match = slot;
        break;
      }
    }
    if (match == null) {
      for (final slot in _slots) {
        if (_acknowledged.contains(slot.key) ||
            _acknowledged.contains(slot.stableKey)) {
          continue;
        }
        if (!slot.fireAt.isAfter(clock)) {
          match = slot;
          break;
        }
      }
    }
    if (match == null) return false;
    _slots = _slots.where((s) => s.key != match!.key).toList(growable: false);
    final alarmTarget = NotificationOpenTarget(
      notificationId: target.notificationId ?? match.target.notificationId,
      deepLink: match.target.deepLink ?? 'workspace.calendar',
      calendarDay: match.target.calendarDay ?? target.calendarDay,
      alarm: true,
      title: match.target.title ?? target.title,
      body: match.target.body ?? target.body,
    );
    _requestInAppAlarm(alarmTarget);
    return true;
  }

  /// Present the earliest overdue (or due-now) slot that is not acknowledged.
  bool checkOverdue({DateTime? now}) {
    if (!_enabled || kIsWeb) return false;
    if (ReminderAlarmLaunch.presenting) return false;
    final clock = now ?? DateTime.now().toUtc();
    _AlarmSlot? due;
    for (final slot in _slots) {
      if (_acknowledged.contains(slot.key)) continue;
      if (_acknowledged.contains(slot.stableKey)) continue;
      // Why: only fire when due/past — not "within the next second" (that
      // stole soon timers during reschedule).
      if (!slot.fireAt.isAfter(clock)) {
        due = slot;
        break;
      }
    }
    if (due == null) return false;
    _slots = _slots.where((s) => s.key != due!.key).toList(growable: false);
    try {
      _requestInAppAlarm(due.target);
      return true;
    } catch (e) {
      debugPrint('reminder_alarm_watch_overdue_failed: ${e.runtimeType}');
      return false;
    }
  }

  DateTime? _fireAtForEvent(
    WorkspaceCalendarEvent event, {
    required DateTime clock,
  }) {
    final planned = effectiveRemindAt(
      dueAt: event.dueAt,
      critical: event.critical,
      remindAt: event.remindAt,
      now: clock,
    );
    if (planned != null) return planned;

    // Why: remindAt often elapses while due is still future (e.g. early
    // Workspace alarm). effectiveRemindAt returns null once remind is past —
    // still catch up inside the window so resume / Island-tap can full-screen.
    final due = event.dueAt.toUtc();
    DateTime? elapsed;
    final remind = event.remindAt?.toUtc();
    if (remind != null && remind.isBefore(due) && !remind.isAfter(clock)) {
      elapsed = remind;
    } else if (!due.isAfter(clock)) {
      elapsed = due;
    }
    if (elapsed == null) return null;
    if (clock.difference(elapsed) > catchUpWindow) return null;
    return elapsed;
  }

  _AlarmSlot _slotFor(
    WorkspaceCalendarEvent event, {
    required DateTime fireAt,
  }) {
    final dueLocal = event.dueAt.toLocal();
    final title = event.critical ? 'gudgide reminder' : 'gudgide deadline';
    final day = DateTime(dueLocal.year, dueLocal.month, dueLocal.day);
    final target = NotificationOpenTarget(
      deepLink: 'workspace.calendar',
      calendarDay: day,
      alarm: true,
      title: title,
      body: event.title,
    );
    return _AlarmSlot(
      fireAt: fireAt,
      target: target,
      key: _keyFor(fireAt: fireAt, body: event.title, day: day),
      stableKey: _keyFor(
        fireAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        body: event.title,
        day: day,
      ),
    );
  }

  String _keyFor({
    required DateTime fireAt,
    required String body,
    DateTime? day,
  }) {
    final dayPart = day == null
        ? ''
        : '${day.year}-${day.month}-${day.day}';
    return '${fireAt.toUtc().millisecondsSinceEpoch}|$body|$dayPart';
  }

  void _armNext({required DateTime clock}) {
    _timer?.cancel();
    _timer = null;
    if (!_enabled || _slots.isEmpty) return;
    final grace = clock.subtract(const Duration(seconds: 2));
    final upcoming = _slots
        .where(
          (s) =>
              !s.fireAt.isBefore(grace) &&
              !_acknowledged.contains(s.key) &&
              !_acknowledged.contains(s.stableKey),
        )
        .toList();
    if (upcoming.isEmpty) {
      // Keep overdue slots for resume catch-up; only drop ancient ones.
      _slots = _slots
          .where(
            (s) =>
                clock.difference(s.fireAt) <= catchUpWindow &&
                !_acknowledged.contains(s.key),
          )
          .toList(growable: false);
      return;
    }
    _slots = [
      ..._slots.where((s) => s.fireAt.isBefore(grace)),
      ...upcoming,
    ]..sort((a, b) => a.fireAt.compareTo(b.fireAt));
    final slot = upcoming.first;
    var delay = slot.fireAt.difference(DateTime.now().toUtc());
    if (delay.isNegative) delay = Duration.zero;
    _timer = Timer(delay, () => _fire(slot));
  }

  void _fire(_AlarmSlot slot) {
    _timer = null;
    if (_acknowledged.contains(slot.key) ||
        _acknowledged.contains(slot.stableKey)) {
      _armNext(clock: DateTime.now().toUtc());
      return;
    }
    _slots = _slots.where((s) => s.key != slot.key).toList(growable: false);
    try {
      _requestInAppAlarm(slot.target);
    } catch (e) {
      debugPrint('reminder_alarm_watch_fire_failed: ${e.runtimeType}');
    }
    _armNext(clock: DateTime.now().toUtc());
  }

  /// In-app full-screen owns the session — dismiss Island / FSI chrome first.
  void _requestInAppAlarm(NotificationOpenTarget target) {
    unawaited(NativeReminderAlarm.instance.stopActive());
    ReminderAlarmLaunch.request(target);
  }
}

@immutable
class _AlarmSlot {
  const _AlarmSlot({
    required this.fireAt,
    required this.target,
    required this.key,
    required this.stableKey,
  });

  final DateTime fireAt;
  final NotificationOpenTarget target;
  final String key;
  final String stableKey;
}
