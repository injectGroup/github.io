import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/features/notifications/notifications_screen.dart';
import 'package:gudgide/services/notification_service.dart';

class _FakeNotificationInbox implements NotificationInboxClient {
  _FakeNotificationInbox({this.items = const []});

  final List<AppNotification> items;
  final List<String> deletedIds = [];
  final List<String> markedReadIds = [];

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
  Future<void> markRead(String id) async {
    markedReadIds.add(id);
  }

  @override
  Future<void> markReadIds(List<String> ids) async {
    markedReadIds.addAll(ids);
  }

  @override
  Future<void> deleteIds(List<String> ids) async {
    deletedIds.addAll(ids);
  }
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
    expect(find.textContaining('Swipe right to open'), findsOneWidget);
  });

  testWidgets('read rows are hidden from the inbox section', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: NotificationsScreen(
          service: _FakeNotificationInbox(
            items: [
              AppNotification(
                id: 'read-1',
                type: 'trust',
                title: 'Already read',
                body: 'Should not show.',
                readAt: DateTime.utc(2026, 1, 1),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Already read'), findsNothing);
    expect(find.textContaining('all caught up'), findsOneWidget);
  });
}
