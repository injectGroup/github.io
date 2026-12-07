import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/services/community_chat_service.dart';

void main() {
  tearDown(() {
    NotificationLaunch.pending.value = null;
    ReminderAlarmLaunch.pending.value = null;
    ChatFocus.pending.value = null;
  });

  test('encode and decode round-trip OS payload fields', () {
    final target = NotificationOpenTarget(
      notificationId: 'n1',
      deepLink: 'workspace.calendar',
      roomId: 'uk_launchpad',
      messageId: 'm9',
      calendarDay: DateTime(2026, 12, 3),
      documentId: 'doc_42',
      alarm: true,
      title: 'gudgide reminder',
      body: 'Biometrics',
    );
    final raw = encodeOsNotificationPayload(target);
    final decoded = decodeOsNotificationPayload(raw);
    expect(decoded, isNotNull);
    expect(decoded!.notificationId, 'n1');
    expect(decoded.deepLink, 'workspace.calendar');
    expect(decoded.roomId, 'uk_launchpad');
    expect(decoded.messageId, 'm9');
    expect(decoded.documentId, 'doc_42');
    expect(decoded.calendarDay, DateTime(2026, 12, 3));
    expect(decoded.alarm, isTrue);
    expect(decoded.title, 'gudgide reminder');
    expect(decoded.body, 'Biometrics');
  });

  test('routeOsNotificationOpen sends alarms to ReminderAlarmLaunch', () {
    routeOsNotificationOpen(
      const NotificationOpenTarget(
        deepLink: 'workspace.calendar',
        alarm: true,
        title: 'gudgide reminder',
      ),
    );
    expect(ReminderAlarmLaunch.pending.value?.alarm, isTrue);
    expect(NotificationLaunch.pending.value, isNull);

    ReminderAlarmLaunch.pending.value = null;
    routeOsNotificationOpen(
      const NotificationOpenTarget(deepLink: 'profile.notifications'),
    );
    expect(ReminderAlarmLaunch.pending.value, isNull);
    expect(
      NotificationLaunch.pending.value?.deepLink,
      'profile.notifications',
    );
  });

  test('decode rejects empty or garbage payloads', () {
    expect(decodeOsNotificationPayload(null), isNull);
    expect(decodeOsNotificationPayload(''), isNull);
    expect(decodeOsNotificationPayload('not-json'), isNull);
    expect(decodeOsNotificationPayload('{}'), isNull);
  });

  test('NotificationLaunch.request ignores empty targets', () {
    NotificationLaunch.request(const NotificationOpenTarget());
    expect(NotificationLaunch.pending.value, isNull);

    NotificationLaunch.request(
      const NotificationOpenTarget(deepLink: 'workspace.rescue'),
    );
    expect(NotificationLaunch.pending.value?.deepLink, 'workspace.rescue');
    expect(NotificationLaunch.take()?.deepLink, 'workspace.rescue');
    expect(NotificationLaunch.pending.value, isNull);
  });

  test('NotificationLaunch.request accepts room-only chat targets', () {
    NotificationLaunch.request(
      const NotificationOpenTarget(
        deepLink: 'chat.home',
        roomId: 'uk_lounge',
      ),
    );
    expect(NotificationLaunch.pending.value?.roomId, 'uk_lounge');
    expect(NotificationLaunch.pending.value?.messageId, isNull);
  });

  test('fromAppNotification copies deep link and chat target', () {
    const item = AppNotification(
      id: 'a1',
      type: 'chat_reply',
      title: 'Reply',
      body: 'hi',
      deepLink: 'chat.home',
      targetRoomId: 'uk_lounge',
      targetMessageId: 'r2',
    );
    final target = NotificationOpenTarget.fromAppNotification(item);
    expect(target.notificationId, 'a1');
    expect(target.deepLink, 'chat.home');
    expect(target.roomId, 'uk_lounge');
    expect(target.messageId, 'r2');
  });

  test('chat reply target is accepted by NotificationLaunch after overlay pop',
      () {
    // Why: gold inbox closes first then hands off — launch must accept the
    // same shape AppNotification → NotificationOpenTarget produces.
    const item = AppNotification(
      id: 'reply-1',
      type: 'chat_reply',
      title: 'Alex',
      body: 'See you at the visa centre',
      deepLink: 'chat.home',
      targetRoomId: 'uk_launchpad',
      targetMessageId: 'msg-9',
    );
    final target = NotificationOpenTarget.fromAppNotification(item);
    NotificationLaunch.request(target);
    final pending = NotificationLaunch.pending.value;
    expect(pending, isNotNull);
    expect(pending!.deepLink, 'chat.home');
    expect(pending.roomId, 'uk_launchpad');
    expect(pending.messageId, 'msg-9');
    expect(pending.notificationId, 'reply-1');
  });
}
