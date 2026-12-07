import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_watch.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    ReminderAlarmWatch.instance.clear();
    ReminderAlarmLaunch.pending.value = null;
    ReminderAlarmLaunch.presenting = false;
  });

  test('reschedule arms a slot that fires ReminderAlarmLaunch', () async {
    final now = DateTime.utc(2026, 6, 1, 12);
    final due = now.add(const Duration(seconds: 1));
    ReminderAlarmWatch.instance.reschedule(
      [
        WorkspaceCalendarEvent(
          id: 'manual_test',
          title: 'Visa centre',
          dueAt: due,
          source: WorkspaceEventSource.manual,
          critical: false,
          remindAt: now.add(const Duration(milliseconds: 40)),
        ),
      ],
      notificationsEnabled: true,
      now: now,
    );
    expect(ReminderAlarmWatch.instance.debugSlots, isNotEmpty);

    await Future<void>.delayed(const Duration(milliseconds: 120));
    final pending = ReminderAlarmLaunch.pending.value;
    expect(pending, isNotNull);
    expect(pending!.alarm, isTrue);
    expect(pending.body, 'Visa centre');
    expect(pending.deepLink, 'workspace.calendar');
  });

  test('disabled notifications clear the watch', () {
    final now = DateTime.utc(2026, 6, 1, 12);
    ReminderAlarmWatch.instance.reschedule(
      [
        WorkspaceCalendarEvent(
          id: 'manual_test',
          title: 'Visa centre',
          dueAt: now.add(const Duration(hours: 1)),
          source: WorkspaceEventSource.manual,
        ),
      ],
      notificationsEnabled: true,
      now: now,
    );
    expect(ReminderAlarmWatch.instance.debugSlots, isNotEmpty);

    ReminderAlarmWatch.instance.reschedule(
      const [],
      notificationsEnabled: false,
      now: now,
    );
    expect(ReminderAlarmWatch.instance.debugSlots, isEmpty);
  });

  test('onAppResumed presents overdue alarm missed while exited', () {
    final now = DateTime.utc(2026, 6, 1, 12);
    final due = now.subtract(const Duration(minutes: 5));
    ReminderAlarmLaunch.pending.value = null;

    ReminderAlarmWatch.instance.reschedule(
      [
        WorkspaceCalendarEvent(
          id: 'manual_missed',
          title: 'Biometrics',
          dueAt: due,
          source: WorkspaceEventSource.manual,
          critical: false,
        ),
      ],
      notificationsEnabled: true,
      // Why: clock during reschedule is still before catch-up presentation
      // via checkOverdue inside reschedule — use a clock equal to "now" after
      // due so catch-up window applies.
      now: now,
    );

    expect(ReminderAlarmLaunch.pending.value?.body, 'Biometrics');
    expect(ReminderAlarmLaunch.pending.value?.alarm, isTrue);

    // Second resume should not re-queue after acknowledge.
    final target = ReminderAlarmLaunch.take()!;
    ReminderAlarmWatch.instance.acknowledge(target);
    ReminderAlarmLaunch.pending.value = null;
    final again = ReminderAlarmWatch.instance.onAppResumed(now: now);
    expect(again, isFalse);
    expect(ReminderAlarmLaunch.pending.value, isNull);
  });

  test('catch-up presents past remindAt while due is still future', () {
    final now = DateTime.utc(2026, 12, 7, 9, 10);
    final remindAt = DateTime.utc(2026, 12, 7, 9, 5);
    final due = DateTime.utc(2026, 12, 8, 12);
    ReminderAlarmLaunch.pending.value = null;

    ReminderAlarmWatch.instance.reschedule(
      [
        WorkspaceCalendarEvent(
          id: 'manual_early',
          title: 'Protect your data and identity',
          dueAt: due,
          source: WorkspaceEventSource.manual,
          critical: false,
          remindAt: remindAt,
        ),
      ],
      notificationsEnabled: true,
      now: now,
    );

    expect(ReminderAlarmLaunch.pending.value?.body, 'Protect your data and identity');
    expect(ReminderAlarmLaunch.pending.value?.alarm, isTrue);
    expect(ReminderAlarmLaunch.pending.value?.deepLink, 'workspace.calendar');
  });

  test('promoteToAlarmIfOverdue upgrades soft calendar open to alarm', () {
    final now = DateTime.utc(2026, 12, 7, 10);
    final remindAt = DateTime.utc(2026, 12, 7, 9, 55);
    final due = DateTime.utc(2026, 12, 8, 12);
    ReminderAlarmLaunch.pending.value = null;

    // Seed slots without presenting (acknowledge window via clock before fire).
    ReminderAlarmWatch.instance.reschedule(
      [
        WorkspaceCalendarEvent(
          id: 'manual_promote',
          title: 'Protect your data and identity',
          dueAt: due,
          source: WorkspaceEventSource.manual,
          critical: false,
          remindAt: remindAt,
        ),
      ],
      notificationsEnabled: true,
      now: remindAt.subtract(const Duration(minutes: 1)),
    );
    ReminderAlarmLaunch.pending.value = null;

    final promoted = ReminderAlarmWatch.instance.promoteToAlarmIfOverdue(
      const NotificationOpenTarget(
        deepLink: 'workspace.calendar',
        body: 'Protect your data and identity',
      ),
      now: now,
    );
    expect(promoted, isTrue);
    expect(ReminderAlarmLaunch.pending.value?.alarm, isTrue);
    expect(ReminderAlarmLaunch.pending.value?.body, 'Protect your data and identity');
  });

  test('promoteToAlarmIfOverdue does not fall back to unrelated overdue slot',
      () {
    final now = DateTime.utc(2026, 12, 7, 10);
    final remindAt = DateTime.utc(2026, 12, 7, 9, 55);
    ReminderAlarmLaunch.pending.value = null;

    ReminderAlarmWatch.instance.reschedule(
      [
        WorkspaceCalendarEvent(
          id: 'manual_other',
          title: 'Biometrics',
          dueAt: now.add(const Duration(days: 1)),
          source: WorkspaceEventSource.manual,
          critical: false,
          remindAt: remindAt,
        ),
      ],
      notificationsEnabled: true,
      now: remindAt.subtract(const Duration(minutes: 1)),
    );
    ReminderAlarmLaunch.pending.value = null;

    final promoted = ReminderAlarmWatch.instance.promoteToAlarmIfOverdue(
      const NotificationOpenTarget(
        deepLink: 'workspace.calendar',
        body: 'Completely different reminder',
      ),
      now: now,
    );
    expect(promoted, isFalse);
    expect(ReminderAlarmLaunch.pending.value, isNull);
  });
}
