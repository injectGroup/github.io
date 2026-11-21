import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/help/rights_hub_screen.dart';

void main() {
  testWidgets('rights hub shows request and delete entry points', (tester) async {
    final session = SessionState()
      ..profile = UserProfile(
        uid: 'u1',
        email: 'a@example.com',
        emailVerified: true,
      );
    await tester.pumpWidget(
      MaterialApp(home: RightsHubScreen(session: session)),
    );
    expect(find.text('Your data & rights'), findsWidgets);
    expect(find.text('Open a rights request'), findsOneWidget);
    expect(find.text('Delete my account'), findsOneWidget);
  });
}
