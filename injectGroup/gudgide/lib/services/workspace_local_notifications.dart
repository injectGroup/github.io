import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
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
  // Why: same plugin instance DeviceOsNotifications initialized (tap handler).
  FlutterLocalNotificationsPlugin get _plugin =>
      DeviceOsNotifications.sharedPlugin;
  static bool _ready = false;
  late final NotificationSoundService _sounds =
      NotificationSoundService(plugin: DeviceOsNotifications.sharedPlugin);

  Future<void> ensureInitialized({
    GudgideNotificationSound systemTone =
        GudgideNotificationSound.systemDefault,
    bool vibrationEnabled = true,
  }) async {
    if (kIsWeb || _ready) return;
    try {
      tz_data.initializeTimeZones();
      // Why: DeviceOsNotifications owns plugin.initialize (tap → exact deep
      // link). Re-initialising here would wipe that response handler.
      await DeviceOsNotifications.instance.ensureInitialized(
        systemTone: systemTone,
        vibrationEnabled: vibrationEnabled,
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
          // Why: tap opens Workspace calendar (not a bare app resume).
          payload: encodeOsNotificationPayload(
            const NotificationOpenTarget(deepLink: 'workspace.calendar'),
          ),
        );
      }
    } catch (e) {
      debugPrint('workspace_local_notifications_sync: $e');
    }
  }
}
