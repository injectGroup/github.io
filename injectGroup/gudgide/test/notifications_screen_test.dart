import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/features/notifications/notifications_screen.dart';
import 'package:gudgide/services/notification_service.dart';

class _FakeNotificationInbox implements NotificationInboxClient {
  _FakeNotificationInbox({this.items = const []});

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
}

void main() {
  testWidgets('empty inbox shows caught-up copy', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationsScreen(
          service: _FakeNotificationInbox(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('all caught up'), findsOneWidget);
  });

  testWidgets('unread row is listed with title', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationsScreen(
          service: _FakeNotificationInbox(
            items: const [
              AppNotification(
                id: '1',
                type: 'workspace_missed',
                title: 'Workspace: missed deadline',
                body: 'Review your calendar.',
                deepLink: 'workspace.calendar',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Workspace: missed deadline'), findsOneWidget);
    expect(find.text('Mark all read'), findsOneWidget);
  });
}
