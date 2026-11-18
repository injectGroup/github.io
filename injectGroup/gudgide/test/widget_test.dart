import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/discover/discover_screen.dart';
import 'package:gudgide/main.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/directory_service.dart';
import 'package:gudgide/services/location_gate.dart'
    show FakeLocationGate, LocationFix;
import 'package:gudgide/services/vpn_risk_client.dart';

/// Cold-start brand splash (~1400ms) before AI launch / shell.
Future<void> _passColdStart(WidgetTester tester) async {
  await tester.pump();
  // Why: BrandColdStartScreen holds until the hands + wordmark controller
  // completes; advance past duration so AppShell can route onward.
  await tester.pump(const Duration(milliseconds: 1500));
  await tester.pump();
}

Future<void> _passAiLaunch(WidgetTester tester) async {
  expect(find.text('Your AI companion for the diaspora'), findsNothing);
  expect(find.text(GudGideLegal.brandCaption), findsNothing);
  expect(find.text('gudgide · General AI'), findsNothing);
  expect(
    find.textContaining('Welcome to your diaspora companion'),
    findsOneWidget,
  );
  expect(
    find.textContaining('land, settle, and thrive'),
    findsOneWidget,
  );
  expect(find.textContaining('AI-powered guidance'), findsNothing);
  expect(find.textContaining('Nigeria UK travel'), findsNothing);
  final continueBtn = find.widgetWithText(FilledButton, 'Continue with AI guide');
  await tester.ensureVisible(continueBtn);
  await tester.tap(continueBtn);
  await tester.pump();
}

/// Welcome uses Timer delays; advance the test clock until the access gate.
Future<void> _passWelcomeIntro(WidgetTester tester) async {
  expect(find.text('Skip intro'), findsNothing);
  for (var i = 0; i < 90; i++) {
    await tester.pump(const Duration(seconds: 1));
    if (find.textContaining('Share my location').evaluate().isNotEmpty) {
      return;
    }
  }
  fail('Welcome intro did not finish');
}

Future<void> _typeComposer(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
  await tester.tap(find.byTooltip('Send').first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

Future<void> _completeAccountSteps(WidgetTester tester) async {
  expect(find.textContaining('What’s your first name'), findsOneWidget);
  await _typeComposer(tester, 'Ada');
  expect(find.textContaining('What’s your last name'), findsOneWidget);
  await _typeComposer(tester, 'Lovelace');
  expect(find.textContaining('What email address'), findsOneWidget);
  await _typeComposer(tester, 'ada@example.com');
  expect(find.textContaining('Create a password'), findsOneWidget);
  await _typeComposer(tester, 'password123');
  expect(find.textContaining('confirmation number'), findsOneWidget);
  await _typeComposer(tester, FakeAccountAuth.debugOtp);
}

Future<void> _completeAccessGate(WidgetTester tester) async {
  await tester.tap(find.text('Share my location'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(find.text('Yes — I’m 18 or older'), findsOneWidget);
  await tester.tap(find.text('Yes — I’m 18 or older'));
  await tester.pump();
  // Why: VPN then explicit nationality/residence/destination before corridor.
  expect(find.text('Yes — I’m not using a VPN'), findsOneWidget);
  await tester.tap(find.text('Yes — I’m not using a VPN'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  final nigeriaChip = find.widgetWithText(OutlinedButton, 'Nigeria (NG)');
  expect(nigeriaChip, findsOneWidget);
  await tester.ensureVisible(nigeriaChip);
  await tester.tap(nigeriaChip);
  await tester.pump();
  final continueBtn = find.widgetWithText(FilledButton, 'Continue');
  await tester.ensureVisible(continueBtn);
  await tester.tap(continueBtn);
  await tester.pump();
  expect(find.textContaining('currently living in'), findsOneWidget);
  final residenceNg = find.widgetWithText(OutlinedButton, 'Nigeria (NG)');
  await tester.ensureVisible(residenceNg);
  await tester.tap(residenceNg);
  await tester.pump();
  expect(find.widgetWithText(FilledButton, 'United Kingdom'), findsOneWidget);
  await tester.tap(find.widgetWithText(FilledButton, 'United Kingdom'));
  await tester.pump();
  expect(find.text('Guide me for Nigeria'), findsOneWidget);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('shows AI launch then onboarding brand and access gate',
      (tester) async {
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    expect(find.text('gudgide'), findsWidgets);
    expect(find.text(GudGideLegal.brandCaption), findsNothing);
    expect(find.text('Your AI companion for the diaspora'), findsNothing);
    expect(find.text('Skip intro'), findsNothing);
    await _passWelcomeIntro(tester);
    expect(find.textContaining('Share my location'), findsOneWidget);
    expect(
      find.textContaining('declare your passport nationality'),
      findsOneWidget,
    );
    expect(find.textContaining('never guess citizenship'), findsNothing);
    expect(find.textContaining('Step 1 of 6'), findsOneWidget);
    expect(
      find.text(
        'Hey — welcome to gudgide. I’m your AI guide for travel and life abroad.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('step-by-step Journey'), findsOneWidget);
    expect(find.textContaining('You are protected'), findsOneWidget);
    expect(
      find.textContaining(GudGideLegal.ukCompanyNumber),
      findsOneWidget,
    );
    expect(find.textContaining(GudGideLegal.ngRcNumber), findsOneWidget);
    expect(find.text('Companies House (UK)'), findsOneWidget);
    expect(find.text('CAC (Nigeria)'), findsOneWidget);
    expect(find.textContaining('We noticed'), findsNothing);
  });

  testWidgets('GPS UK + Nigeria residence triggers clarification',
      (tester) async {
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        // London — inferred UK corridor.
        locationGate: FakeLocationGate(
          fix: const LocationFix(latitude: 51.5074, longitude: -0.1278),
        ),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    await _passWelcomeIntro(tester);
    await tester.tap(find.text('Share my location'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Yes — I’m 18 or older'));
    await tester.pump();
    await tester.tap(find.text('Yes — I’m not using a VPN'));
    await tester.pump();
    final nigeriaChip = find.widgetWithText(OutlinedButton, 'Nigeria (NG)');
    await tester.ensureVisible(nigeriaChip);
    await tester.tap(nigeriaChip); // nationality NG
    await tester.pump();
    final continueBtn = find.widgetWithText(FilledButton, 'Continue');
    await tester.ensureVisible(continueBtn);
    await tester.tap(continueBtn);
    await tester.pump();
    expect(find.textContaining('currently living in'), findsOneWidget);
    final residenceNg = find.widgetWithText(OutlinedButton, 'Nigeria (NG)');
    await tester.ensureVisible(residenceNg);
    await tester.tap(residenceNg); // residence NG while GPS UK
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.textContaining('don’t quite match'),
      findsOneWidget,
    );
    expect(find.text('I mistapped — change answer'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'United Kingdom'), findsNothing);
    await tester.tap(find.text('I’m helping someone else'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.widgetWithText(FilledButton, 'United Kingdom'), findsOneWidget);
  });

  testWidgets('onboarding advances through pathway choices', (tester) async {
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    await _passWelcomeIntro(tester);
    await _completeAccessGate(tester);
    await tester.tap(find.text('Guide me for Nigeria'));
    await tester.pump();
    expect(find.textContaining('Which UK path are you aiming for'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);
    final goBack = find.widgetWithText(OutlinedButton, 'Go back');
    expect(goBack, findsOneWidget);

    await tester.ensureVisible(goBack);
    await tester.tap(goBack);
    await tester.pump();
    expect(find.text('Guide me for Nigeria'), findsWidgets);
    expect(find.text('Guide me for the UK'), findsOneWidget);

    await tester.tap(find.text('Guide me for Nigeria').last);
    await tester.pump();
    await tester.tap(find.text('Student'));
    await tester.pump();
    expect(find.textContaining('student journey'), findsOneWidget);
    expect(goBack, findsOneWidget);

    await tester.ensureVisible(goBack);
    await tester.tap(goBack);
    await tester.pump();
    expect(find.textContaining('Which UK path are you aiming for'), findsWidgets);
    expect(find.widgetWithText(OutlinedButton, 'Student'), findsOneWidget);
  });

  testWidgets('full name at first-name step goes to email then password',
      (tester) async {
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    await _passWelcomeIntro(tester);
    await _completeAccessGate(tester);
    for (final label in [
      'Guide me for Nigeria',
      'Student',
      'Exploring universities & courses',
      'Just starting — Stage 1: First steps',
      'Solo',
      'Yes',
    ]) {
      final choice = find.text(label).last;
      await tester.ensureVisible(choice);
      await tester.tap(choice);
      await tester.pump();
    }
    expect(find.textContaining('What’s your first name'), findsOneWidget);

    await _typeComposer(tester, 'Ada Okafor');
    expect(find.text('Type your email…'), findsOneWidget);

    await _typeComposer(tester, 'ada@example.com');
    expect(find.text('Type your password…'), findsOneWidget);
    final composer = tester.widget<TextField>(find.byType(TextField));
    expect(composer.obscureText, isTrue);
    expect(composer.keyboardType, TextInputType.text);
  });

  testWidgets('VPN risk detection locks the access gate', (tester) async {
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        vpnRiskClient: FakeVpnRiskClient(
          result: const VpnRiskResult(
            vpnSuspected: true,
            reasons: ['vpn_flag'],
          ),
        ),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    await _passWelcomeIntro(tester);
    await tester.tap(find.text('Share my location'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Yes — I’m 18 or older'));
    await tester.pump();
    await tester.tap(find.text('Yes — I’m not using a VPN'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.textContaining('detected a VPN or proxy'), findsOneWidget);
    expect(find.text('I turned off my VPN'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Nigeria (NG)'), findsNothing);
  });

  testWidgets('denying location keeps the user on the access gate', (tester) async {
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(fix: null),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    await _passWelcomeIntro(tester);
    await tester.tap(find.text('Share my location'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      find.textContaining('We need your location to continue'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Share my location'), findsOneWidget);
    expect(find.text('Yes — I’m 18 or older'), findsNothing);
  });

  testWidgets('under-18 keeps Yes option and can recover', (tester) async {
    final session = SessionState();
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        session: session,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    await _passWelcomeIntro(tester);
    await tester.tap(find.text('Share my location'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('No — I’m under 18'), findsOneWidget);
    await tester.tap(find.text('No — I’m under 18'));
    await tester.pump();
    expect(find.textContaining('only for people 18 or older'), findsWidgets);
    expect(find.text('Yes — I’m 18 or older'), findsOneWidget);
    expect(find.textContaining('What’s your first name'), findsNothing);
    expect(session.legalAgeConfirmed, isFalse);
    expect(session.legalAgeRejected, isTrue);
    expect(session.accessGateComplete, isFalse);

    await tester.tap(find.text('Yes — I’m 18 or older'));
    await tester.pump();
    expect(session.legalAgeConfirmed, isTrue);
    expect(session.legalAgeRejected, isFalse);
    expect(find.text('Yes — I’m not using a VPN'), findsOneWidget);
    expect(find.textContaining('What’s your first name'), findsNothing);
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
    // Why: email must be verified during onboarding before shell entry.
    expect(s.onboardingComplete, isFalse);
    s.patchProfile((p) => p.copyWith(emailVerified: true, email: 'a@b.com'));
    s.completeOnboarding(
      corridor: Corridor.nigeria,
      pathway: MigrationPathway.students,
      readinessStage: 'Exploring',
    );
    expect(s.onboardingComplete, isTrue);
  });

  test('signed-in restore skips onboarding without access gate', () {
    final s = SessionState();
    s.restoreCompletedOnboarding(
      corridor: Corridor.uk,
      pathway: MigrationPathway.workers,
      readinessStage: 'Ready to apply',
    );
    expect(s.onboardingComplete, isTrue);
    expect(s.corridor, Corridor.uk);
    expect(s.pathway, MigrationPathway.workers);
    s.resetForSignedOut();
    expect(s.onboardingComplete, isFalse);
    expect(s.pathway, isNull);
  });

  testWidgets('Discover reloads listings when Settings flips corridor',
      (tester) async {
    final session = SessionState()
      ..restoreCompletedOnboarding(
        corridor: Corridor.nigeria,
        pathway: MigrationPathway.students,
        readinessStage: 'Exploring',
      );

    Future<List<DirectoryListing>> seed(Corridor corridor) async =>
        corridor == Corridor.uk
            ? DirectoryService.ukFallback
            : DirectoryService.ngFallback;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DiscoverScreen(session: session, loadListings: seed),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Discover (Nigeria)'), findsOneWidget);
    expect(find.text('UK visa info hub'), findsOneWidget);

    session.updateGuide(corridor: Corridor.uk);
    await tester.pumpAndSettle();
    expect(find.text('Discover near you (UK hubs)'), findsOneWidget);
    expect(find.text('RCCG parish'), findsOneWidget);
    expect(find.text('UK visa info hub'), findsNothing);
  });

  testWidgets('launch screen has no skip-intro hint', (tester) async {
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    expect(
      find.text('You can skip the intro on the next screen.'),
      findsNothing,
    );
    expect(find.text('Continue with AI guide'), findsOneWidget);
  });

  test('under-18 rejection blocks access gate completion', () {
    final s = SessionState();
    s.markLocationGranted();
    s.markLegalAgeRejected();
    s.markVpnAttestedClear();
    s.patchProfile((p) => p.copyWith(emailVerified: true));
    expect(s.legalAgeRejected, isTrue);
    expect(s.legalAgeConfirmed, isFalse);
    expect(s.accessGateComplete, isFalse);
    s.completeOnboarding(
      corridor: Corridor.nigeria,
      pathway: MigrationPathway.students,
      readinessStage: 'Exploring',
    );
    expect(s.onboardingComplete, isFalse);
  });
}
