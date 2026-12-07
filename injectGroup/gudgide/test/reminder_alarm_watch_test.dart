import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_watch.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

void main() {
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
    expect(ReminderAlarmWatch.instance.debugSlots, hasLength(1));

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
}
