import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_watch.dart';
import 'package:gudgide/services/device_reminder_cleanup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ReminderAlarmWatch.instance.clear();
    ReminderAlarmLaunch.clear();
    ReminderAlarmLaunch.presenting = false;
    NotificationLaunch.clear();
  });

  tearDown(() {
    ReminderAlarmWatch.instance.clear();
    ReminderAlarmLaunch.clear();
    ReminderAlarmLaunch.presenting = false;
    NotificationLaunch.clear();
  });

  test('orphan purge clears pending launches once then no-ops', () async {
    ReminderAlarmLaunch.request(
      const NotificationOpenTarget(
        deepLink: 'workspace.calendar',
        alarm: true,
        title: 'gudgide reminder',
        body: 'Leftover invented due',
      ),
    );
    expect(ReminderAlarmLaunch.pending.value, isNotNull);

    await purgeOrphanReminderStateAfterUpgradeIfNeeded();
    expect(ReminderAlarmLaunch.pending.value, isNull);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool(kReminderOrphanPurgePrefsKey), isTrue);

    ReminderAlarmLaunch.request(
      const NotificationOpenTarget(
        deepLink: 'workspace.calendar',
        alarm: true,
        title: 'gudgide reminder',
        body: 'Real Open intent',
      ),
    );
    await purgeOrphanReminderStateAfterUpgradeIfNeeded();
    // Why: second call must not wipe a real Open that arrived after the purge.
    expect(ReminderAlarmLaunch.pending.value?.body, 'Real Open intent');
  });

  test('discardPendingReminderLaunches drops queued alarm without presenting',
      () {
    ReminderAlarmLaunch.request(
      const NotificationOpenTarget(
        deepLink: 'workspace.calendar',
        alarm: true,
        body: 'Stale',
      ),
    );
    ReminderAlarmLaunch.presenting = true;
    discardPendingReminderLaunches();
    expect(ReminderAlarmLaunch.pending.value, isNull);
    expect(ReminderAlarmLaunch.presenting, isFalse);
  });
}
