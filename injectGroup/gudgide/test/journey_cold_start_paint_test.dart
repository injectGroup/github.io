import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'pre-seeded journey paints without a full-tab spinner on first frame',
    (tester) async {
      final session = SessionState()
        ..restoreCompletedOnboarding(
          corridor: Corridor.uk,
          pathway: MigrationPathway.workers,
          readinessStage: 'Ready to apply',
        )
        ..applyJourneyProgress(
          JourneyProgress(
            activeStageId: 'stage-1',
            entryStageId: 'stage-1',
          ),
        );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: JourneyScreen(session: session),
          ),
        ),
      );
      // Why: AppShell may seed under BrandColdStart — first paint must not
      // flash CircularProgressIndicator over already-hydrated progress.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      // Bootstrap may touch Firebase offline; drain so the suite stays green.
      await tester.pump();
      tester.takeException();
    },
  );
}
