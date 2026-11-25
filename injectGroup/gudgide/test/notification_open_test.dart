import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/features/notifications/notification_open.dart';
import 'package:gudgide/services/community_chat_service.dart';

void main() {
  tearDown(() {
    NotificationLaunch.pending.value = null;
    ChatFocus.pending.value = null;
  });

  test('encode and decode round-trip OS payload fields', () {
    const target = NotificationOpenTarget(
      notificationId: 'n1',
      deepLink: 'chat.home',
      roomId: 'uk_launchpad',
      messageId: 'm9',
    );
    final raw = encodeOsNotificationPayload(target);
    final decoded = decodeOsNotificationPayload(raw);
    expect(decoded, isNotNull);
    expect(decoded!.notificationId, 'n1');
    expect(decoded.deepLink, 'chat.home');
    expect(decoded.roomId, 'uk_launchpad');
    expect(decoded.messageId, 'm9');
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
}
