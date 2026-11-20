import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';

void main() {
  testWidgets('member card shows the tapped member, read-only', (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: MemberCardSheet(
            nametag: AuthorNametag(
              displayName: 'Ada Okafor',
              level: 4,
              tier: ReputationTier.silver,
              trustScore: 82,
              topBadge: 'housing_sage',
            ),
          ),
        ),
      ),
    );

    expect(find.text('Ada Okafor'), findsOneWidget);
    expect(find.text('Level 4'), findsOneWidget);
    expect(find.text('Trust 82%'), findsOneWidget);
    expect(find.text('Housing Sage'), findsOneWidget);
    // Points are not public, so no tier progress ring and no owner-only edit UI.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Pinned badges'), findsNothing);
    expect(find.text('Your community card'), findsNothing);
  });
}
