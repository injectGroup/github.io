import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/notifications/inbox_unread_strip.dart';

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
          body: InboxUnreadStrip(unreadCount: 0, onOpen: () {}),
        ),
      ),
    );
    expect(find.byType(InboxUnreadStrip), findsOneWidget);
    expect(find.text('1'), findsNothing);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('shows counter and opens on tap', (tester) async {
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InboxUnreadStrip(
            unreadCount: 3,
            onOpen: () => opened++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('3'), findsOneWidget);
    await tester.tap(find.text('3'));
    await tester.pump();
    expect(opened, 1);
  });

  testWidgets('caps label at 99+', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: InboxUnreadStrip(unreadCount: 120, onOpen: () {}),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('99+'), findsOneWidget);
  });
}
