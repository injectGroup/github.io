import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/notifications/inbox_unread_strip.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/features/notifications/notifications_inbox_body.dart';
import 'package:gudgide/services/notification_service.dart';

class _FakeInbox implements NotificationInboxClient {
  _FakeInbox({this.items = const []});

  final List<AppNotification> items;

  @override
  Stream<List<AppNotification>> watchInbox({int limit = 50}) {
    return Stream.value(items);
  }

  @override
  Stream<NotificationMeta> watchMeta() {
    final unread = items.where((e) => e.isUnread).length;
    return Stream.value(NotificationMeta(unreadCount: unread));
  }

  @override
  Future<void> markAllRead() async {}

  @override
  Future<void> markRead(String id) async {}

  @override
  Future<void> markReadIds(List<String> ids) async {}

  @override
  Future<void> deleteIds(List<String> ids) async {}
}

void main() {
  test('shouldShowInboxUnreadStrip is false at zero', () {
    expect(shouldShowInboxUnreadStrip(0), isFalse);
    expect(shouldShowInboxUnreadStrip(-1), isFalse);
  });

  test('shouldShowInboxUnreadStrip is true when unread', () {
    expect(shouldShowInboxUnreadStrip(1), isTrue);
    expect(shouldShowInboxUnreadStrip(12), isTrue);
  });

  test('handle is taller than the counter chrome', () {
    expect(
      InboxUnreadStrip.handleHeight,
      greaterThan(InboxUnreadStrip.counterMinWidth - 4),
    );
    expect(InboxUnreadStrip.handleHeight, greaterThanOrEqualTo(48));
  });

  testWidgets('renders nothing when unread is zero', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InboxUnreadStrip(unreadCount: 0),
        ),
      ),
    );
    expect(find.byType(InboxUnreadStrip), findsOneWidget);
    expect(find.text('1'), findsNothing);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('solid gold handle opens overlay dropdown on tap', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InboxUnreadStrip(
            unreadCount: 2,
            service: _FakeInbox(
              items: const [
                AppNotification(
                  id: '1',
                  type: 'workspace_missed',
                  title: 'Missed check-in',
                  body: 'Open Workspace.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(find.byType(NotificationsInboxBody), findsNothing);

    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsInboxBody), findsOneWidget);
    expect(find.text('Missed check-in'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
  });

  testWidgets('caps label at 99+', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InboxUnreadStrip(unreadCount: 120),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('99+'), findsOneWidget);
  });
}
