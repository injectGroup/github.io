import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/features/notifications/notification_open.dart';

/// Device-level full-screen reminder alarms.
///
/// - **Android:** [AlarmManager.setAlarmClock] + native FSI (Clock / Muslim Pro).
/// - **iOS 26+:** AlarmKit alert-only schedule (lock-screen system alarm UI).
/// - **Elsewhere:** no-op; [ReminderAlarmWatch] + local notifications remain.
class NativeReminderAlarm {
  NativeReminderAlarm._();

  static final NativeReminderAlarm instance = NativeReminderAlarm._();

  static const _channel = MethodChannel('gudgide/reminder_alarm');

  bool get isSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// iOS AlarmKit authorization (true on Android — exact/FSI requested
  /// separately via flutter_local_notifications).
  Future<bool> requestAuthorization() async {
    if (kIsWeb) return false;
    if (defaultTargetPlatform == TargetPlatform.android) return true;
    if (defaultTargetPlatform != TargetPlatform.iOS) return false;
    // Why: soft-deny when OS < 26 returns UNSUPPORTED_VERSION — keep locals.
    try {
      final ok = await _channel.invokeMethod<bool>('requestAuthorization');
      return ok == true;
    } on PlatformException catch (e) {
      if (e.code == 'UNSUPPORTED_VERSION') return false;
      debugPrint('native_reminder_alarm_auth: ${e.code}');
      return false;
    } catch (e) {
      debugPrint('native_reminder_alarm_auth: ${e.runtimeType}');
      return false;
    }
  }

  Future<void> cancelRange({int fromId = 1, int toId = 40}) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('cancelRange', {
        'fromId': fromId,
        'toId': toId,
      });
    } on PlatformException catch (e) {
      if (e.code == 'UNSUPPORTED_VERSION') return;
      debugPrint('native_reminder_alarm_cancel_range: ${e.code}');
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
    } on PlatformException catch (e) {
      if (e.code == 'UNSUPPORTED_VERSION' || e.code == 'NOT_AUTHORIZED') {
        return;
      }
      debugPrint('native_reminder_alarm_schedule: ${e.code}');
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
    } on PlatformException catch (e) {
      if (e.code == 'UNSUPPORTED_VERSION') return false;
      debugPrint('native_reminder_alarm_consume: ${e.code}');
      return false;
    } catch (e) {
      debugPrint('native_reminder_alarm_consume: ${e.runtimeType}');
      return false;
    }
  }
}
