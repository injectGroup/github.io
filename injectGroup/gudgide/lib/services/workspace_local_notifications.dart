import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/notification_sound_service.dart';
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
  final NotificationSoundService _sounds = NotificationSoundService();

  Future<void> ensureInitialized({
    GudgideNotificationSound systemTone =
        GudgideNotificationSound.systemDefault,
  }) async {
    if (kIsWeb || _ready) return;
    try {
      tz_data.initializeTimeZones();
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings();
      await _plugin.initialize(
        settings: const InitializationSettings(android: android, iOS: ios),
      );
      await _sounds.ensureChannels(
        messageTone: GudgideNotificationSound.messageDefault,
        systemTone: systemTone,
      );
      _ready = true;
    } catch (e) {
      debugPrint('workspace_local_notifications_init: $e');
    }
  }

  Future<void> syncMonthEvents(
    List<WorkspaceCalendarEvent> events, {
    required bool notificationsEnabled,
    String? systemSoundId,
  }) async {
    if (kIsWeb || !notificationsEnabled) return;
    final tone = GudgideNotificationSound.fromId(
      systemSoundId,
      fallback: GudgideNotificationSound.systemDefault,
    );
    await ensureInitialized(systemTone: tone);
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      // Why: recreate channel when the member changes system tone in Settings.
      await _sounds.ensureChannels(
        messageTone: GudgideNotificationSound.messageDefault,
        systemTone: tone,
      );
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
          notificationDetails: _sounds.detailsForSystem(tone),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('workspace_local_notifications_sync: $e');
    }
  }
}
