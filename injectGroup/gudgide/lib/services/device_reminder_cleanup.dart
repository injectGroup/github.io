import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_watch.dart';
import 'package:gudgide/services/device_os_notifications.dart';
import 'package:gudgide/services/native_reminder_alarm.dart';
import 'package:gudgide/services/shell_tab_store.dart';

/// Clears device-local reminder chrome that is not scoped to Firebase uid.
///
/// Why: AlarmKit / FLN / in-app watch survive sign-out. A brand-new account on
/// the same phone can then consume a leftover Island open → full-screen ring →
/// Workspace Calendar and steal the first-run coach tour.
Future<void> clearDeviceReminderStateForAccountSwitch() async {
  ReminderAlarmWatch.instance.clear();
  NotificationLaunch.clear();
  ReminderAlarmLaunch.clear();
  ReminderAlarmLaunch.presenting = false;

  try {
    await ShellTabStore.clear();
  } catch (e) {
    debugPrint('device_reminder_cleanup_tab: $e');
  }

  if (kIsWeb) return;

  try {
    await NativeReminderAlarm.instance.stopActive();
  } catch (e) {
    debugPrint('device_reminder_cleanup_stop: $e');
  }
  try {
    await NativeReminderAlarm.instance.cancelRange(fromId: 1, toId: 40);
  } catch (e) {
    debugPrint('device_reminder_cleanup_native: $e');
  }

  // Why: deadline + sound-companion bands only — leave chat/inbox OS ids alone.
  try {
    final plugin = DeviceOsNotifications.sharedPlugin;
    for (var id = 1; id <= 80; id++) {
      await plugin.cancel(id: id);
    }
  } on MissingPluginException {
    // Pure unit tests / early startup before plugin bind.
  } catch (e) {
    debugPrint('device_reminder_cleanup_fln: $e');
  }
}

/// Drops any queued OS / in-app reminder launch without presenting it.
///
/// Why: first-run coach tour must win over a stale pending launch left on disk.
void discardPendingReminderLaunches() {
  NotificationLaunch.clear();
  ReminderAlarmLaunch.clear();
  ReminderAlarmLaunch.presenting = false;
}
