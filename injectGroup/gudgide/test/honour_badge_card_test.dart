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
}
