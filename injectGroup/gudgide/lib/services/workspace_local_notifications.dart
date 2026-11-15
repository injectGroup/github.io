import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// Schedules free OS-local reminders on iOS/Android; no-ops on web.
///
/// Why: avoid FCM cost for routine Workspace deadlines. Native calendar
/// write is deferred (permissions + weak web story).
class WorkspaceLocalNotifications {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  Future<void> ensureInitialized() async {
    if (kIsWeb || _ready) return;
    try {
      tz_data.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings();
      await _plugin.initialize(
        settings: const InitializationSettings(android: android, iOS: ios),
      );
      _ready = true;
    } catch (e) {
      debugPrint('workspace_local_notifications_init: $e');
    }
  }

  Future<void> syncMonthEvents(
    List<WorkspaceCalendarEvent> events, {
    required bool notificationsEnabled,
  }) async {
    if (kIsWeb || !notificationsEnabled) return;
    await ensureInitialized();
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      final pending = events
          .where((e) =>
              e.status == WorkspaceEventStatus.pending &&
              e.dueAt.isAfter(DateTime.now().toUtc()))
          .take(40);
      var i = 0;
      for (final event in pending) {
        i += 1;
        final when = tz.TZDateTime.from(
          event.dueAt.subtract(const Duration(hours: 12)),
          tz.local,
        );
        if (when.isBefore(tz.TZDateTime.now(tz.local))) continue;
        await _plugin.zonedSchedule(
          id: i,
          title: 'gudgide deadline',
          body: event.title,
          scheduledDate: when,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'workspace_deadlines',
              'Workspace deadlines',
              channelDescription: 'Relocation calendar reminders',
            ),
            iOS: DarwinNotificationDetails(),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('workspace_local_notifications_sync: $e');
    }
  }
}
