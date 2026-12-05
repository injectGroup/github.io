import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/badge_unlock_celebration.dart';
import 'package:gudgide/widgets/honour_badge_tile.dart';

void main() {
  testWidgets('BadgeUnlockCelebration builds hero for stage medal',
      (tester) async {
    final badge = journeyBadgeDefinition('Stage 3 complete');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: BadgeUnlockCelebration(badge: badge, play: false),
          ),
        ),
      ),
    );
    expect(find.byType(HonourBadgeTile), findsOneWidget);
    expect(find.bySemanticsLabel('Stage 3 complete'), findsWidgets);
  });

  testWidgets('reduce-motion path still shows the badge', (tester) async {
    final badge = journeyBadgeDefinition('Trailblazer');
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            body: Center(
              child: BadgeUnlockCelebration(badge: badge),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(HonourBadgeTile), findsOneWidget);
    expect(find.bySemanticsLabel('Trailblazer'), findsWidgets);
  });
}
