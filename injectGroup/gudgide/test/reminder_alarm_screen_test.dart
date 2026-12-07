import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/features/notifications/reminder_alarm_controller.dart';
import 'package:gudgide/features/notifications/reminder_alarm_screen.dart';
import 'package:material_ui/material_ui.dart';

/// Test double — no platform audio; tracks start/stop for assertions.
class _TestAlarmController extends ReminderAlarmController {
  bool started = false;
  bool stopped = false;

  @override
  bool get isRunning => started && !stopped;

  @override
  Future<void> start({
    required GudgideNotificationSound tone,
    required bool vibrationEnabled,
  }) async {
    started = true;
    stopped = false;
  }

  @override
  Future<void> stop() async {
    stopped = true;
  }

  @override
  Future<void> dispose() async {
    await stop();
  }
}

void main() {
  testWidgets('swipe-open control stops alarm then invokes onOpened',
      (tester) async {
    final controller = _TestAlarmController();
    var opened = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorScheme: GudGideTheme.lightScheme),
        home: ReminderAlarmScreen(
          target: const NotificationOpenTarget(
            deepLink: 'workspace.calendar',
            alarm: true,
            title: 'gudgide reminder',
            body: 'Visa appointment',
          ),
          tone: GudgideNotificationSound.alarmDefault,
          vibrationEnabled: false,
          controller: controller,
          onOpened: () async {
            opened = true;
          },
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('gudgide reminder'), findsOneWidget);
    expect(controller.started, isTrue);

    await tester.drag(find.text('Swipe to open'), const Offset(160, 0));
    await tester.pumpAndSettle();

    expect(controller.stopped, isTrue);
    expect(opened, isTrue);
  });
}
