import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/honour_badge_tile.dart';

void main() {
  testWidgets('HonourBadgesCollection shows names under medal art',
      (tester) async {
    final badges = [
      journeyBadgeDefinition('Stage 3 complete'),
      journeyBadgeDefinition('Visa Veteran'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: HonourBadgesCollection(badges: badges),
          ),
        ),
      ),
    );

    expect(find.byType(HonourBadgeCard), findsNWidgets(2));
    expect(find.byType(HonourBadgeTile), findsNWidgets(2));
    expect(find.text('Stage 3 complete'), findsOneWidget);
    expect(find.text('Visa Veteran'), findsOneWidget);
    expect(find.text('Earned'), findsNWidgets(2));
  });

  testWidgets('HonourBadgesCollection labels Stage / Lifetime / Community',
      (tester) async {
    final badges = [
      reputationBadgeById('housing_sage')!,
      journeyBadgeDefinition('Visa Veteran'),
      journeyBadgeDefinition('Stage 2 complete'),
      journeyBadgeDefinition('Stage 1 complete'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: HonourBadgesCollection(badges: badges),
          ),
        ),
      ),
    );

    expect(find.text('Stage medals'), findsOneWidget);
    expect(find.text('Lifetime Journey'), findsOneWidget);
    expect(find.text('Community trust'), findsOneWidget);
    expect(find.byType(HonourBadgeCard), findsNWidgets(4));

    // Category order: stage → lifetime → community.
    final stageY = tester.getTopLeft(find.text('Stage medals')).dy;
    final lifetimeY = tester.getTopLeft(find.text('Lifetime Journey')).dy;
    final communityY = tester.getTopLeft(find.text('Community trust')).dy;
    expect(stageY < lifetimeY, isTrue);
    expect(lifetimeY < communityY, isTrue);
  });

  testWidgets('single-category honour collection omits section headings',
      (tester) async {
    final badges = [
      journeyBadgeDefinition('Stage 1 complete'),
      journeyBadgeDefinition('Stage 3 complete'),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: HonourBadgesCollection(badges: badges),
          ),
        ),
      ),
    );

    expect(find.text('Stage medals'), findsNothing);
    expect(find.byType(HonourBadgeCard), findsNWidgets(2));
  });
}
