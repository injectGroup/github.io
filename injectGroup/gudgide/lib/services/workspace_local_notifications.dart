import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/device_os_notifications.dart';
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
    bool vibrationEnabled = true,
  }) async {
    if (kIsWeb || _ready) return;
    try {
      tz_data.initializeTimeZones();
      // Why: shared OS init requests alert/sound/badge and wires channels once.
      await DeviceOsNotifications.instance.ensureInitialized(
        systemTone: systemTone,
        vibrationEnabled: vibrationEnabled,
      );
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      const ios = DarwinInitializationSettings(
        requestAlertPermission: true,
        requestSoundPermission: true,
        requestBadgePermission: true,
        defaultPresentAlert: true,
        defaultPresentSound: true,
        defaultPresentBadge: true,
        defaultPresentBanner: true,
        defaultPresentList: true,
      );
      await _plugin.initialize(
        settings: const InitializationSettings(android: android, iOS: ios),
      );
      await _sounds.ensureChannels(
        messageTone: GudgideNotificationSound.messageDefault,
        systemTone: systemTone,
        vibrationEnabled: vibrationEnabled,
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
    bool vibrationEnabled = true,
  }) async {
    if (kIsWeb || !notificationsEnabled) return;
    final tone = GudgideNotificationSound.fromId(
      systemSoundId,
      fallback: GudgideNotificationSound.systemDefault,
    );
    await ensureInitialized(
      systemTone: tone,
      vibrationEnabled: vibrationEnabled,
    );
    if (!_ready) return;
    try {
      // Why: only clear deadline slots (ids 1–40) — never wipe chat/inbox OS
      // banners or the badge sync notification from DeviceOsNotifications.
      for (var id = 1; id <= 40; id++) {
        await _plugin.cancel(id: id);
      }
      // Why: recreate channel when the member changes system tone in Settings.
      await _sounds.ensureChannels(
        messageTone: GudgideNotificationSound.messageDefault,
        systemTone: tone,
        vibrationEnabled: vibrationEnabled,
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
          notificationDetails: _sounds.detailsForSystem(
            tone,
            vibrationEnabled: vibrationEnabled,
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (e) {
      debugPrint('workspace_local_notifications_sync: $e');
    }
  }
}
