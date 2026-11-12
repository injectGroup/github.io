import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/main.dart';
import 'package:gudgide/services/location_gate.dart';

Future<void> _completeAccessGate(WidgetTester tester) async {
  await tester.tap(find.text('Allow location access'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(find.text('I confirm I am 18 or older'), findsOneWidget);
  await tester.tap(find.text('I confirm I am 18 or older'));
  await tester.pump();
  expect(find.text('I confirm I am not using a VPN'), findsOneWidget);
  await tester.tap(find.text('I confirm I am not using a VPN'));
  await tester.pump();
  expect(find.text('Confirm corridor: Nigeria'), findsOneWidget);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('shows GudGuide onboarding brand and access gate', (tester) async {
    await tester.pumpWidget(
      GudGuideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
      ),
    );
    await tester.pump();
    expect(find.text('GudGuide'), findsWidgets);
    expect(find.text('Skip intro'), findsOneWidget);
    await tester.tap(find.text('Skip intro'));
    await tester.pump();
    expect(find.textContaining('Allow location access'), findsOneWidget);
    expect(
      find.textContaining('We do not guess your country'),
      findsOneWidget,
    );
    expect(find.textContaining('Step 1 of 4'), findsOneWidget);
    expect(
      find.text('Welcome to GudGuide, your travel and living abroad companion.'),
      findsOneWidget,
    );
    expect(find.textContaining('step-by-step guide'), findsOneWidget);
    expect(find.textContaining('We noticed'), findsNothing);
  });

  testWidgets('onboarding advances through pathway choices', (tester) async {
    await tester.pumpWidget(
      GudGuideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Skip intro'));
    await tester.pump();
    await _completeAccessGate(tester);
    await tester.tap(find.text('Confirm corridor: Nigeria'));
    await tester.pump();
    expect(find.textContaining('Which primary UK pathway'), findsOneWidget);

    await tester.tap(find.text('Students'));
    await tester.pump();
    expect(find.textContaining('academic timeline'), findsOneWidget);
  });

  testWidgets('denying location keeps the user on the access gate', (tester) async {
    await tester.pumpWidget(
      GudGuideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(fix: null),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Skip intro'));
    await tester.pump();
    await tester.tap(find.text('Allow location access'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.textContaining('cannot continue without your location'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Allow location access'), findsOneWidget);
    expect(find.text('I confirm I am 18 or older'), findsNothing);
  });

  test('identity gate for community chat', () {
    final s = SessionState();
    expect(s.canJoinCommunityChat, isFalse);
    s.setIdentityLevel(100);
    expect(s.canJoinCommunityChat, isTrue);
  });

  test('access gate blocks onboarding completion', () {
    final s = SessionState();
    s.completeOnboarding(
      corridor: Corridor.nigeria,
      pathway: MigrationPathway.students,
      readinessStage: 'Exploring',
    );
    expect(s.onboardingComplete, isFalse);
    s.markLocationGranted();
    s.markLegalAgeConfirmed();
    s.markVpnAttestedClear();
    s.completeOnboarding(
      corridor: Corridor.nigeria,
      pathway: MigrationPathway.students,
      readinessStage: 'Exploring',
    );
    expect(s.onboardingComplete, isTrue);
  });
}
