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

  testWidgets('shows wide counter pill and expands on tap', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InboxUnreadStrip(
            unreadCount: 3,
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
    expect(find.text('3'), findsOneWidget);
    expect(find.byType(NotificationsInboxBody), findsNothing);

    await tester.tap(find.text('3'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationsInboxBody), findsOneWidget);
    expect(find.text('Missed check-in'), findsOneWidget);
  });

  testWidgets('counter pill is at least the designed min width', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InboxUnreadStrip(unreadCount: 1),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final text = tester.getSize(find.text('1'));
    // Why: the pill pads the digit — overall handle stays readable for 99+.
    expect(text.width, greaterThan(0));
    expect(InboxUnreadStrip.counterMinWidth, greaterThanOrEqualTo(48));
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
