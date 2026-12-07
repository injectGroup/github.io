import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_watch.dart';
import 'package:gudgide/services/device_os_notifications.dart';
import 'package:gudgide/services/native_reminder_alarm.dart';
import 'package:gudgide/services/shell_tab_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// SharedPreferences flag: orphan AlarmKit / FLN slots from invented Journey
/// dues have been wiped once on this install.
///
/// Why: bump the suffix if another one-shot purge is required later.
@visibleForTesting
const kReminderOrphanPurgePrefsKey =
    'gudgide.reminderOrphanPurge.journeyInventedDues.v1';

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

  await _clearOsReminderSchedules();
}

/// One-shot wipe of leftover native reminder schedules + pending launches.
///
/// Why: TestFlight updates keep AlarmKit `_slot_` UserDefaults and FLN
/// companions from older builds that hash-invented Journey dues. Cold start
/// then drains those stashes (twice, ~450ms apart) into full-screen alarms
/// before Workspace mirror can cancel them. Local runs look fine after sync
/// already cancelled the same slots.
Future<void> purgeOrphanReminderStateAfterUpgradeIfNeeded({
  Future<SharedPreferences> Function()? preferencesLoader,
}) async {
  if (kIsWeb) return;
  try {
    final prefs =
        await (preferencesLoader ?? SharedPreferences.getInstance)();
    if (prefs.getBool(kReminderOrphanPurgePrefsKey) == true) return;

    ReminderAlarmWatch.instance.clear();
    discardPendingReminderLaunches();
    await _clearOsReminderSchedules();

    await prefs.setBool(kReminderOrphanPurgePrefsKey, true);
  } catch (e) {
    debugPrint('device_reminder_orphan_purge: $e');
  }
}

Future<void> _clearOsReminderSchedules() async {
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
    // Why: FLN may not be ready in unit tests / very early startup.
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
