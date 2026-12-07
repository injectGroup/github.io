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

  bool _incomingBound = false;

  bool get isSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Native Open intent → `pendingAlarm` after stash (resume race).
  void ensureIncomingBound() {
    if (_incomingBound || !isSupported) return;
    _incomingBound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'pendingAlarm') {
        await consumePendingLaunch();
      }
    });
  }

  /// Prompts AlarmKit (iOS) / no-ops success on Android. Call on every calendar
  /// sync so consent is not skipped when notifications were already granted.
  Future<bool> ensureAuthorized() async {
    if (!isSupported) return false;
    ensureIncomingBound();
    if (defaultTargetPlatform == TargetPlatform.android) return true;
    try {
      final ok = await _channel.invokeMethod<bool>('requestAuthorization');
      return ok == true;
    } on PlatformException catch (e) {
      if (e.code == 'UNSUPPORTED_VERSION') return false;
      debugPrint('native_reminder_alarm_auth: ${e.code} ${e.message}');
      return false;
    } catch (e) {
      debugPrint('native_reminder_alarm_auth: $e');
      return false;
    }
  }

  /// iOS AlarmKit authorization (true on Android — exact/FSI requested
  /// separately via flutter_local_notifications).
  Future<bool> requestAuthorization() => ensureAuthorized();

  /// `authorized` / `denied` / `notDetermined` / `unsupported` / `unknown`.
  Future<String> authorizationState() async {
    if (!isSupported) return 'unsupported';
    if (defaultTargetPlatform == TargetPlatform.android) return 'authorized';
    try {
      final raw = await _channel.invokeMethod<String>('authorizationState');
      return raw ?? 'unknown';
    } on PlatformException catch (e) {
      if (e.code == 'UNSUPPORTED_VERSION') return 'unsupported';
      return 'unknown';
    } catch (_) {
      return 'unknown';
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
      debugPrint('native_reminder_alarm_cancel_range: ${e.code} ${e.message}');
    } catch (e) {
      debugPrint('native_reminder_alarm_cancel_range: $e');
    }
  }

  /// Dismisses OS AlarmKit / FSI chrome when the in-app full-screen alarm owns
  /// the session (Island should not keep alerting beside ReminderAlarmScreen).
  Future<void> stopActive() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('stopActive');
    } on MissingPluginException {
      return;
    } on PlatformException catch (e) {
      if (e.code == 'UNSUPPORTED_VERSION') return;
      debugPrint('native_reminder_alarm_stop_active: ${e.code} ${e.message}');
    } catch (e) {
      // Why: pure unit tests may fire ReminderAlarmWatch before a binding exists.
      debugPrint('native_reminder_alarm_stop_active: $e');
    }
  }

  /// Returns `true` when the OS accepted the native alarm schedule.
  Future<bool> schedule({
    required int id,
    required DateTime fireAtUtc,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (!isSupported) return false;
    try {
      final raw = await _channel.invokeMethod<dynamic>('schedule', {
        'id': id,
        'triggerAtMillis': fireAtUtc.millisecondsSinceEpoch,
        'title': title,
        'body': body,
        'payload': payload,
      });
      if (raw == true || raw == 1) return true;
      // Android historically returned true via result.success(true).
      if (raw == null) {
        // Older handlers that return void — treat as success only on Android
        // where we know the Kotlin path always succeeds the setAlarmClock call.
        return defaultTargetPlatform == TargetPlatform.android;
      }
      return false;
    } on PlatformException catch (e) {
      debugPrint(
        'native_reminder_alarm_schedule: ${e.code} ${e.message}',
      );
      return false;
    } catch (e) {
      debugPrint('native_reminder_alarm_schedule: $e');
      return false;
    }
  }

  /// Consumes a pending native alarm stash and routes it to the Flutter UI.
  Future<bool> consumePendingLaunch() async {
    if (!isSupported) return false;
    ensureIncomingBound();
    try {
      final raw = await _channel.invokeMethod<dynamic>('takePending');
      if (raw is! Map) return false;
      final payload = raw['payload']?.toString();
      final decoded = decodeOsNotificationPayload(payload);
      final title = raw['title']?.toString().trim();
      final body = raw['body']?.toString().trim();
      // Why: force alarm:true even when payload decode is thin — Island open
      // must never fall through as a soft calendar NotificationLaunch.
      final titled = NotificationOpenTarget(
        notificationId: decoded?.notificationId,
        deepLink: (decoded?.deepLink?.trim().isNotEmpty ?? false)
            ? decoded!.deepLink
            : 'workspace.calendar',
        roomId: decoded?.roomId,
        messageId: decoded?.messageId,
        calendarDay: decoded?.calendarDay,
        documentId: decoded?.documentId,
        alarm: true,
        title: (title != null && title.isNotEmpty) ? title : decoded?.title,
        body: (body != null && body.isNotEmpty) ? body : decoded?.body,
      );
      if (!titled.hasRoute && !titled.hasChatTarget) return false;
      routeOsNotificationOpen(titled);
      return true;
    } on PlatformException catch (e) {
      if (e.code == 'UNSUPPORTED_VERSION') return false;
      debugPrint('native_reminder_alarm_consume: ${e.code}');
      return false;
    } catch (e) {
      debugPrint('native_reminder_alarm_consume: $e');
      return false;
    }
  }
}
