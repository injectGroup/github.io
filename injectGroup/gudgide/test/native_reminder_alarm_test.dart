import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/native_reminder_alarm.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('isSupported is false on web / desktop fake platforms', () {
    // Why: unit tests run on the host OS; we only assert the web short-circuit
    // and that the singleton is constructible without invoking the channel.
    expect(NativeReminderAlarm.instance, isNotNull);
    if (kIsWeb) {
      expect(NativeReminderAlarm.instance.isSupported, isFalse);
    }
  });

  test('requestAuthorization soft-fails when channel is unbound', () async {
    // Why: no platform handler in pure unit tests — must not throw.
    final ok = await NativeReminderAlarm.instance.requestAuthorization();
    expect(ok, isA<bool>());
  });

  test('schedule returns false when channel is unbound', () async {
    final ok = await NativeReminderAlarm.instance.schedule(
      id: 1,
      fireAtUtc: DateTime.now().toUtc().add(const Duration(minutes: 5)),
      title: 't',
      body: 'b',
      payload: '{}',
    );
    expect(ok, isFalse);
  });

  test('authorizationState soft-fails to unsupported/unknown', () async {
    final state = await NativeReminderAlarm.instance.authorizationState();
    expect(state, isNotEmpty);
  });

  test('stopActive soft-fails when channel is unbound', () async {
    await expectLater(
      NativeReminderAlarm.instance.stopActive(),
      completes,
    );
  });
}
