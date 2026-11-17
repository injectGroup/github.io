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
