import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/features/notifications/notification_open.dart';

/// Android AlarmClock bridge for device-level full-screen reminder alarms.
///
/// Why: flutter_local_notifications fullScreenIntent often becomes a heads-up
/// chip when unlocked. [AlarmManager.setAlarmClock] + native FSI is the
/// Clock / Muslim Pro pattern. No-ops on iOS/web (platform limit).
class NativeReminderAlarm {
  NativeReminderAlarm._();

  static final NativeReminderAlarm instance = NativeReminderAlarm._();

  static const _channel = MethodChannel('gudgide/reminder_alarm');

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> cancelRange({int fromId = 1, int toId = 40}) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('cancelRange', {
        'fromId': fromId,
        'toId': toId,
      });
    } catch (e) {
      debugPrint('native_reminder_alarm_cancel_range: ${e.runtimeType}');
    }
  }

  Future<void> schedule({
    required int id,
    required DateTime fireAtUtc,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('schedule', {
        'id': id,
        'triggerAtMillis': fireAtUtc.millisecondsSinceEpoch,
        'title': title,
        'body': body,
        'payload': payload,
      });
    } catch (e) {
      debugPrint('native_reminder_alarm_schedule: ${e.runtimeType}');
    }
  }

  /// Consumes a pending native alarm stash and routes it to the Flutter UI.
  Future<bool> consumePendingLaunch() async {
    if (!isSupported) return false;
    try {
      final raw = await _channel.invokeMethod<dynamic>('takePending');
      if (raw is! Map) return false;
      final payload = raw['payload']?.toString();
      final target = decodeOsNotificationPayload(payload);
      if (target == null) return false;
      final titled = NotificationOpenTarget(
        notificationId: target.notificationId,
        deepLink: target.deepLink,
        roomId: target.roomId,
        messageId: target.messageId,
        calendarDay: target.calendarDay,
        documentId: target.documentId,
        alarm: true,
        title: (raw['title']?.toString().trim().isNotEmpty ?? false)
            ? raw['title'].toString()
            : target.title,
        body: (raw['body']?.toString().trim().isNotEmpty ?? false)
            ? raw['body'].toString()
            : target.body,
      );
      routeOsNotificationOpen(titled);
      return true;
    } catch (e) {
      debugPrint('native_reminder_alarm_consume: ${e.runtimeType}');
      return false;
    }
  }
}
