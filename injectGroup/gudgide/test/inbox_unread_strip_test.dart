import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
  Stream<int> watchUnreadCount({int limit = 50}) {
    return watchInbox(limit: limit).map(
      (list) => list.where((e) => e.isUnread).length,
    );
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
  });

  test('handle is taller than the counter chrome', () {
    expect(InboxUnreadStrip.handleHeight, greaterThanOrEqualTo(48));
  });

  testWidgets('renders nothing when unread is zero', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: InboxUnreadStrip(unreadCount: 0)),
      ),
    );
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('gold dropdown has Mark as read, no Inbox, no Close X',
      (tester) async {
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
                AppNotification(
                  id: '2',
                  type: 'chat_reply',
                  title: 'New reply',
                  body: 'Someone answered.',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('2'));
    await tester.pump(); // open dialog
    await tester.pump(const Duration(milliseconds: 300)); // transition

    expect(find.byType(NotificationsInboxBody), findsOneWidget);
    expect(find.text('Missed check-in'), findsOneWidget);
    expect(find.text('Mark as read'), findsOneWidget);
    expect(find.text('Inbox'), findsNothing);
    expect(find.byIcon(Icons.close), findsNothing);
    expect(find.text('Notifications'), findsOneWidget);
  });
}
