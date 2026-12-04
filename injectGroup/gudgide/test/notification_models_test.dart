import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/notifications/notification_models.dart';

void main() {
  test('AppNotification.fromFirestore parses unread row', () {
    final n = AppNotification.fromFirestore('n1', {
      'type': 'journey_task',
      'title': 'Verified',
      'body': 'Task passed',
      'createdAt': Timestamp.fromDate(DateTime.utc(2026, 11, 17)),
      'readAt': null,
      'deepLink': 'journey.actions',
      'sourceId': 'journey_verified_t1',
      'schemaVersion': 1,
    });
    expect(n.id, 'n1');
    expect(n.isUnread, isTrue);
    expect(n.deepLink, 'journey.actions');
    expect(n.type, 'journey_task');
  });

  test('AppNotification.fromFirestore reads the chat message target', () {
    final n = AppNotification.fromFirestore('n3', {
      'type': 'chat_reply',
      'title': 'Bob',
      'body': 'Use an approved clinic.',
      'deepLink': 'chat.home',
      'target': {'roomId': 'uk_launchpad', 'messageId': 'r9'},
      'actor': {
        'uid': 'bob',
        'displayName': 'Bob',
        'photoUrl': 'https://cdn.example.com/bob.jpg',
      },
    });
    expect(n.targetRoomId, 'uk_launchpad');
    expect(n.targetMessageId, 'r9');
    expect(n.isPersonAlert, isTrue);
    expect(n.actorUid, 'bob');
    expect(n.actorDisplayName, 'Bob');
    expect(n.actorPhotoUrl, 'https://cdn.example.com/bob.jpg');
  });

  test('AppNotification.fromFirestore tolerates missing actor', () {
    final n = AppNotification.fromFirestore('n5', {
      'type': 'journey_task',
      'title': 'Verified',
      'body': 'ok',
    });
    expect(n.isPersonAlert, isFalse);
    expect(n.actorPhotoUrl, isNull);
    expect(n.actorDisplayName, isNull);
  });

  test('notificationFamily maps types for system / news / guide / community', () {
    expect(
      AppNotification.fromFirestore('a', {
        'type': 'reputation',
        'title': 'Community recognition',
        'body': 'Helpful',
      }).notificationFamily,
      NotificationFamily.community,
    );
    expect(
      AppNotification.fromFirestore('b', {
        'type': 'hitl_status',
        'title': 'Support',
        'body': 'Follow up',
      }).notificationFamily,
      NotificationFamily.guide,
    );
    expect(
      AppNotification.fromFirestore('c', {
        'type': 'country_launch',
        'title': 'Canada is live',
        'body': 'Open destinations',
      }).notificationFamily,
      NotificationFamily.news,
    );
    expect(
      AppNotification.fromFirestore('d', {
        'type': 'falling_behind',
        'title': 'Workspace',
        'body': 'Rescue',
      }).leadingGlyph,
      GudgideNotificationGlyph.workspace,
    );
  });

  test('AppNotification.fromFirestore has no target when none is stored', () {
    final n = AppNotification.fromFirestore('n4', {
      'type': 'reputation',
      'title': 'Helpful',
      'body': '+1',
      'target': {'roomId': '  ', 'messageId': 42},
    });
    expect(n.targetRoomId, isNull);
    expect(n.targetMessageId, '42');
  });

  test('AppNotification.fromFirestore treats readAt as read', () {
    final n = AppNotification.fromFirestore('n2', {
      'type': 'reputation',
      'title': 'Helpful',
      'body': '+1',
      'readAt': Timestamp.fromDate(DateTime.utc(2026, 11, 17, 12)),
    });
    expect(n.isUnread, isFalse);
  });

  test('NotificationMeta clamps negative unread', () {
    expect(
      NotificationMeta.fromFirestore({'unreadCount': -3}).unreadCount,
      0,
    );
    expect(
      NotificationMeta.fromFirestore({'unreadCount': 4}).unreadCount,
      4,
    );
    expect(const NotificationMeta().unreadCount, 0);
  });
}
