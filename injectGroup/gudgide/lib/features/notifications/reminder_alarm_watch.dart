import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/workspace/workspace_document_expiry.dart';
import 'package:gudgide/features/workspace/workspace_event_remind.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

/// In-process Workspace reminder alarm timer.
///
/// Why: iOS has no full-screen intent. While the app is alive (foreground or
/// backgrounded), OS banners alone are one-shot and foreground `willPresent`
/// used to swallow sound — so we arm a Dart timer that opens
/// [ReminderAlarmLaunch] at fire time. Killed-app delivery still relies on
/// scheduled OS locals.
class ReminderAlarmWatch {
  ReminderAlarmWatch._();

  static final ReminderAlarmWatch instance = ReminderAlarmWatch._();

  Timer? _timer;
  List<_AlarmSlot> _slots = const [];
  bool _enabled = true;

  @visibleForTesting
  List<_AlarmSlot> get debugSlots => List.unmodifiable(_slots);

  /// Rebuild upcoming alarm slots from the current calendar month events.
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
      final fireAt = effectiveRemindAt(
        dueAt: event.dueAt,
        critical: event.critical,
        remindAt: event.remindAt,
        now: clock,
      );
      if (fireAt == null) continue;
      final dueLocal = event.dueAt.toLocal();
      final title =
          event.critical ? 'gudgide reminder' : 'gudgide deadline';
      next.add(
        _AlarmSlot(
          fireAt: fireAt,
          target: NotificationOpenTarget(
            deepLink: 'workspace.calendar',
            calendarDay: DateTime(
              dueLocal.year,
              dueLocal.month,
              dueLocal.day,
            ),
            alarm: true,
            title: title,
            body: event.title,
          ),
        ),
      );
    }
    next.sort((a, b) => a.fireAt.compareTo(b.fireAt));
    _slots = next;
    _armNext(clock: clock);
  }

  void clear() {
    _timer?.cancel();
    _timer = null;
    _slots = const [];
  }

  void _armNext({required DateTime clock}) {
    _timer?.cancel();
    _timer = null;
    if (!_enabled || _slots.isEmpty) return;
    // Why: include due-now / slightly-past slots so a just-saved "in 1 min"
    // event is not dropped by clock skew between save and arm.
    final grace = clock.subtract(const Duration(seconds: 2));
    final upcoming = _slots.where((s) => !s.fireAt.isBefore(grace)).toList();
    if (upcoming.isEmpty) {
      _slots = const [];
      return;
    }
    _slots = upcoming;
    final slot = upcoming.first;
    var delay = slot.fireAt.difference(DateTime.now().toUtc());
    if (delay.isNegative) delay = Duration.zero;
    _timer = Timer(delay, () => _fire(slot));
  }

  void _fire(_AlarmSlot slot) {
    _timer = null;
    final remaining =
        _slots.where((s) => s.fireAt.isAfter(slot.fireAt)).toList();
    _slots = remaining;
    try {
      ReminderAlarmLaunch.request(slot.target);
    } catch (e) {
      debugPrint('reminder_alarm_watch_fire_failed: ${e.runtimeType}');
    }
    _armNext(clock: DateTime.now().toUtc());
  }
}

@immutable
class _AlarmSlot {
  const _AlarmSlot({required this.fireAt, required this.target});

  final DateTime fireAt;
  final NotificationOpenTarget target;
}
