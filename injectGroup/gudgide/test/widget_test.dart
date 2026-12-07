import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudgide/core/constants.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/discover/discover_screen.dart';
import 'package:gudgide/main.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/directory_service.dart';
import 'package:gudgide/services/location_gate.dart'
    show FakeLocationGate, LocationFix;
import 'package:gudgide/services/vpn_risk_client.dart';
import 'package:gudgide/core/onboarding_actions.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/obscuring_text_controller.dart';

import 'support/scripted_rag_client.dart';

/// Password steps soft-mask on the test Android host (no platform obscureText).
bool _composerSoftMasked(TextField field) {
  final c = field.controller;
  if (c is ObscuringTextController && c.softObscure) return true;
  return field.obscureText;
}

/// Cold-start brand splash (~1600ms) before AI launch / shell.
Future<void> _passColdStart(WidgetTester tester) async {
  await tester.pump();
  // Why: BrandColdStartScreen holds until the hands + wordmark controller
  // completes (and, when Firebase is ready, until journey content is seeded);
  // advance past duration so AppShell can route onward.
  await tester.pump(const Duration(milliseconds: 1700));
  await tester.pump();
}

/// After Log in: wait for async consent lookup, agree if shown, then email.
Future<void> _reachSignInEmailAfterLogIn(WidgetTester tester) async {
  var agreed = false;
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find
        .textContaining('What email do you sign in with?')
        .evaluate()
        .isNotEmpty) {
      return;
    }
    if (!agreed &&
        find.widgetWithText(FilledButton, 'I agree').evaluate().isNotEmpty) {
      await tester.tap(find.widgetWithText(FilledButton, 'I agree'));
      agreed = true;
    }
  }
  fail('Sign-in email prompt (or AI consent) did not appear after Log in');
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
/// The AI permission step comes first when no consent is saved, so it is
/// answered with "I agree" on the way (see the consent tests for other paths).
Future<void> _passWelcomeIntro(WidgetTester tester) async {
  expect(find.text('Skip intro'), findsNothing);
  await _waitForWelcomeEnd(tester);
  if (find.widgetWithText(FilledButton, 'I agree').evaluate().isNotEmpty) {
    await tester.tap(find.widgetWithText(FilledButton, 'I agree'));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.textContaining('Share my location').evaluate().isNotEmpty) {
        break;
      }
    }
  }
  expect(find.textContaining('Share my location'), findsOneWidget);
}

/// Advances the clock until the first step after the welcome is on screen:
/// the AI permission step, or the location step when consent is already saved.
Future<void> _waitForWelcomeEnd(WidgetTester tester) async {
  for (var i = 0; i < 90; i++) {
    await tester.pump(const Duration(seconds: 1));
    if (find.widgetWithText(FilledButton, 'I agree').evaluate().isNotEmpty ||
        find.textContaining('Share my location').evaluate().isNotEmpty) {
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

/// Boots the app with a scripted guide and taps through to the first-name step.
Future<void> _reachFirstNameStep(
  WidgetTester tester,
  ScriptedRagClient guide, {
  FakeAccountAuth? auth,
  SessionState? session,
}) async {
  // Why: consent / remembered-account stores need a mock before getInstance.
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    GudGideApp(
      firebaseReady: false,
      session: session,
      locationGate: FakeLocationGate(),
      accountAuth: auth ?? FakeAccountAuth(),
      ragClient: guide,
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
}

/// Name + email through the scripted guide, landing on the read-back step.
Future<void> _giveNameAndEmail(WidgetTester tester) async {
  await _typeComposer(tester, 'Ada Okafor');
  await _typeComposer(tester, 'ada@example.com');
  expect(find.textContaining('Name: Ada Okafor'), findsOneWidget);
}

List<Object> _happyPathTurns() => [
      guideSays(
        'Nice to meet you, Ada Okafor. What email should we use?',
        actions: [setField('firstName', 'Ada'), setField('lastName', 'Okafor')],
      ),
      guideSays(
        'Got it — ada@example.com.',
        actions: [setField('email', 'ada@example.com')],
      ),
    ];

ScriptedRagClient _happyPathGuide() => ScriptedRagClient(_happyPathTurns());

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
  // Why: destination confirm offers UK and Nigeria as live after residence.
  final ukLive = find.widgetWithText(FilledButton, 'United Kingdom (live)');
  final ngLive = find.widgetWithText(FilledButton, 'Nigeria (live)');
  expect(ukLive, findsOneWidget);
  expect(ngLive, findsOneWidget);
  await tester.tap(ukLive);
  await tester.pump();
  expect(find.text('Guide me for Nigeria'), findsOneWidget);
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('shows AI launch then onboarding brand and access gate',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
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
    expect(find.textContaining('Customer Protection'), findsOneWidget);
    // Why: company filings belong in Legal docs, not the welcome trust beat.
    expect(find.textContaining(GudGideLegal.ukCompanyNumber), findsNothing);
    expect(find.textContaining(GudGideLegal.ngRcNumber), findsNothing);
    expect(find.text('Companies House (UK)'), findsNothing);
    expect(find.text('CAC (Nigeria)'), findsNothing);
    expect(find.textContaining('We noticed'), findsNothing);
  });

  testWidgets('GPS UK + Nigeria residence triggers clarification',
      (tester) async {
    // Regression: permission used to be asked on this first AI turn, which
    // replaced the clarification with the consent prompt. It is now asked once
    // after the intro (answered by _passWelcomeIntro), so no prompt appears here.
    SharedPreferences.setMockInitialValues({});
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
    expect(find.textContaining('Do you agree?'), findsOneWidget);
    expect(find.textContaining('I need your permission'), findsNothing);
    expect(find.text('I mistapped — change answer'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'United Kingdom'), findsNothing);
    await tester.tap(find.text('I’m helping someone else'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.widgetWithText(FilledButton, 'United Kingdom'), findsOneWidget);
  });

  testWidgets('AI permission is asked right after the intro, before location',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    await _waitForWelcomeEnd(tester);

    expect(find.textContaining('Do you agree?'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'I agree'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'I don’t agree'), findsOneWidget);
    expect(find.text('Share my location'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'I agree'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Share my location'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'I agree'), findsNothing);
  });

  testWidgets('declining AI permission keeps the choice open', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    await _waitForWelcomeEnd(tester);

    await tester.tap(find.widgetWithText(OutlinedButton, 'I don’t agree'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.textContaining('cannot set up your account'), findsOneWidget);
    expect(find.text('Share my location'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'I agree'), findsOneWidget);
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

  testWidgets('full name, email, read-back, then a masked password step',
      (tester) async {
    final guide = _happyPathGuide();
    await _reachFirstNameStep(tester, guide);

    await _typeComposer(tester, 'Ada Okafor');
    expect(find.text('Type your email…'), findsOneWidget);

    await _typeComposer(tester, 'ada@example.com');
    // Why: names + email are read back before the irreversible password step.
    expect(find.textContaining('Name: Ada Okafor'), findsOneWidget);
    expect(find.textContaining('Email: ada@example.com'), findsOneWidget);
    expect(find.textContaining('Password for ada@example.com'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Yes, that’s right'));
    await tester.pump();
    expect(find.textContaining('Create a password'), findsOneWidget);
    expect(find.text('Password for ada@example.com…'), findsOneWidget);
    final composer = tester.widget<TextField>(find.byType(TextField));
    expect(_composerSoftMasked(composer), isTrue);
    expect(composer.obscureText, isFalse);
    expect(composer.keyboardType, TextInputType.text);
    // The first-name snapshot the guide saw never carried a secret.
    expect(guide.contexts.first.onboardingState?['stage'], 'firstName');
  });

  testWidgets('each onboarding step opens the keyboard its input needs',
      (tester) async {
    await _reachFirstNameStep(tester, _happyPathGuide());
    TextField composer() => tester.widget<TextField>(find.byType(TextField));

    // Why: never TextInputType.name — iOS maps it to NamePhonePad (dialer).
    expect(composer().keyboardType, TextInputType.text);
    expect(find.byTooltip('Show password'), findsNothing);

    await _typeComposer(tester, 'Ada Okafor');
    expect(composer().keyboardType, TextInputType.emailAddress);
    expect(find.byTooltip('Show password'), findsNothing);

    await _typeComposer(tester, 'ada@example.com');
    await tester.tap(find.widgetWithText(FilledButton, 'Yes, that’s right'));
    await tester.pump();

    // Password step: plain text keyboard (symbols reachable), masked, revealable.
    expect(composer().keyboardType, TextInputType.text);
    expect(_composerSoftMasked(composer()), isTrue);
    expect(composer().obscureText, isFalse);
    expect(composer().enableSuggestions, isFalse);
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(_composerSoftMasked(composer()), isFalse);
    expect(composer().keyboardType, TextInputType.text);
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(_composerSoftMasked(composer()), isTrue);
  });

  group('"I already have an account" in onboarding chat', () {
    // Why: the guide used to answer "tap sign in" though no such control exists.
    // The app now asks for the email, then the password, without the guide.
    FakeAccountAuth authWithAda() => FakeAccountAuth()
      ..seedAccount(
        email: 'ada@example.com',
        password: 'password123',
        emailVerified: false,
      );

    testWidgets('asks for the email, then the password, then signs in',
        (tester) async {
      final guide = ScriptedRagClient([]);
      await _reachFirstNameStep(tester, guide, auth: authWithAda());

      await _typeComposer(tester, 'I already have an account');

      expect(find.textContaining('What email do you sign in with?'), findsOneWidget);
      expect(guide.messages, isEmpty);
      expect(find.textContaining('tap sign in'), findsNothing);

      await _typeComposer(tester, 'ada@example.com');
      expect(find.textContaining('Enter the password for ada@example.com'), findsOneWidget);
      expect(
        _composerSoftMasked(tester.widget<TextField>(find.byType(TextField))),
        isTrue,
      );

      await _typeComposer(tester, 'password123');
      expect(find.textContaining('confirmation number'), findsOneWidget);
    });

    testWidgets('an email in the same message goes straight to the password',
        (tester) async {
      await _reachFirstNameStep(tester, ScriptedRagClient([]), auth: authWithAda());

      await _typeComposer(tester, 'I already have an account, ada@example.com');

      expect(find.textContaining('Enter the password for ada@example.com'), findsOneWidget);
    });

    testWidgets('a new visitor can go back to creating an account',
        (tester) async {
      await _reachFirstNameStep(tester, ScriptedRagClient([]), auth: authWithAda());
      await _typeComposer(tester, 'I already have an account');

      await tester.tap(find.text('More options'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('I’m new — create an account').hitTestable());
      await tester.pump();

      expect(find.text('Type your email…'), findsOneWidget);
    });
  });

  group('email-first routing', () {
    // Why: unconfirmed accounts keep onboarding on the code step. A confirmed
    // account would open AppShell, whose Firebase-backed tabs are not set up in
    // these tests.
    FakeAccountAuth authWithAda() => FakeAccountAuth()
      ..seedAccount(
        email: 'ada@example.com',
        password: 'password123',
        emailVerified: false,
      );

    Future<void> typeNameAndEmail(
      WidgetTester tester,
      FakeAccountAuth auth,
    ) async {
      await _reachFirstNameStep(tester, _happyPathGuide(), auth: auth);
      await _typeComposer(tester, 'Ada Okafor');
      await _typeComposer(tester, 'ada@example.com');
    }

    testWidgets('a registered email goes to login, not the read-back',
        (tester) async {
      await typeNameAndEmail(tester, authWithAda());

      expect(
        find.textContaining('ada@example.com already has a gudgide account'),
        findsOneWidget,
      );
      expect(find.textContaining('Name: Ada Okafor'), findsNothing);
      expect(
        find.widgetWithText(FilledButton, 'Yes, that’s right'),
        findsNothing,
      );
    });

    testWidgets('the password typed on the login path signs in',
        (tester) async {
      await typeNameAndEmail(tester, authWithAda());

      await _typeComposer(tester, 'password123');

      // Signed in to an unconfirmed account: onboarding moves to the code step.
      expect(find.textContaining('confirmation number'), findsOneWidget);
      // A plain login is not the surprise sign-in, so no SnackBar notice.
      expect(find.textContaining('so I signed you in to it'), findsNothing);
    });

    testWidgets('an unregistered email still gets the read-back',
        (tester) async {
      await typeNameAndEmail(tester, FakeAccountAuth());

      expect(find.textContaining('Name: Ada Okafor'), findsOneWidget);
      expect(
        find.textContaining('already has a gudgide account'),
        findsNothing,
      );
    });

    testWidgets('a different unregistered email on the login path gets the read-back',
        (tester) async {
      await typeNameAndEmail(tester, authWithAda());

      await _typeComposer(tester, 'new.person@example.com');

      expect(
        find.textContaining('Email: new.person@example.com'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Yes, that’s right'),
        findsOneWidget,
      );
    });

    testWidgets('a different email that is also registered stays on login',
        (tester) async {
      final auth = authWithAda()
        ..seedAccount(email: 'other@example.com', password: 'password456');
      await typeNameAndEmail(tester, auth);

      await _typeComposer(tester, 'other@example.com');

      expect(
        find.textContaining('other@example.com already has a gudgide account'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(FilledButton, 'Yes, that’s right'),
        findsNothing,
      );
    });

    testWidgets('when the check is unavailable sign-up continues to the read-back',
        (tester) async {
      final auth = authWithAda()..emailCheckAvailable = false;
      await typeNameAndEmail(tester, auth);

      expect(find.textContaining('Name: Ada Okafor'), findsOneWidget);
      expect(
        find.textContaining('already has a gudgide account'),
        findsNothing,
      );
    });

    testWidgets('with the check down, an existing account is still told so on sign-in',
        (tester) async {
      final auth = authWithAda()..emailCheckAvailable = false;
      await typeNameAndEmail(tester, auth);
      await tester.tap(find.widgetWithText(FilledButton, 'Yes, that’s right'));
      await tester.pump();
      await _typeComposer(tester, 'password123');

      expect(
        find.textContaining(
          'This email already has a gudgide account, so I signed you in to it',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
        'retrying after a wrong password uses a text keyboard, masked, with Show',
        (tester) async {
      final auth = authWithAda()..emailCheckAvailable = false;
      await typeNameAndEmail(tester, auth);
      await tester.tap(find.widgetWithText(FilledButton, 'Yes, that’s right'));
      await tester.pump();
      await _typeComposer(tester, 'wrong-Pass#1');

      expect(
        find.text('Password for ada@example.com, or a different email…'),
        findsOneWidget,
      );
      TextField composer() => tester.widget<TextField>(find.byType(TextField));
      // Why: this box also takes a password, so it must not be the email keyboard
      // (hides symbols) and must not echo the password in clear.
      expect(composer().keyboardType, TextInputType.text);
      expect(_composerSoftMasked(composer()), isTrue);
      expect(composer().obscureText, isFalse);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(_composerSoftMasked(composer()), isFalse);
    });

    testWidgets('a brand-new email gets no existing-account notice',
        (tester) async {
      await typeNameAndEmail(tester, FakeAccountAuth());
      await tester.tap(find.widgetWithText(FilledButton, 'Yes, that’s right'));
      await tester.pump();
      await _typeComposer(tester, 'password123');

      expect(
        find.textContaining('already has a gudgide account'),
        findsNothing,
      );
    });
  });

  testWidgets(
      'correcting the first name at the last-name step is saved by the guide',
      (tester) async {
    final guide = ScriptedRagClient([
      guideSays(
        'Nice to meet you, Abdulka! What is your last name (surname)?',
        actions: [setField('firstName', 'Abdulka')],
      ),
      // The screenshot case: the user fixes the first name instead of giving a
      // surname. The guide emits set_field and keeps asking for the surname.
      guideSays(
        'Fixed — Abdulkadir. What’s your last name?',
        actions: [setField('firstName', 'Abdulkadir')],
      ),
      guideSays(
        'Thanks, Yusuf. What email should we use?',
        actions: [setField('lastName', 'Yusuf')],
      ),
      guideSays(
        'Got it.',
        actions: [setField('email', 'abdul@example.com')],
      ),
    ]);
    await _reachFirstNameStep(tester, guide);

    await _typeComposer(tester, 'Abdulka');
    expect(find.text('Type your last name…'), findsOneWidget);

    await _typeComposer(
      tester,
      'I made a mistake on my first name, it is “Abdulkadir”',
    );
    expect(find.textContaining('Fixed — Abdulkadir'), findsOneWidget);
    // No scripted account speech, and still waiting for the surname.
    expect(find.textContaining('private account'), findsNothing);
    expect(find.text('Type your last name…'), findsOneWidget);
    expect(
      guide.contexts[1].onboardingState?['collected'],
      {'firstName': 'Abdulka'},
    );

    await _typeComposer(tester, 'Yusuf');
    await _typeComposer(tester, 'abdul@example.com');
    expect(find.textContaining('Name: Abdulkadir Yusuf'), findsOneWidget);
    expect(find.textContaining('Name: Abdulka Yusuf'), findsNothing);
  });

  testWidgets('read-back accepts a correction and shows the new details',
      (tester) async {
    final guide = ScriptedRagClient([
      ..._happyPathTurns(),
      guideSays(
        'Updated — we’ll use ada.okafor@example.com.',
        actions: [setField('email', 'ada.okafor@example.com')],
      ),
    ]);
    await _reachFirstNameStep(tester, guide);
    await _giveNameAndEmail(tester);

    await _typeComposer(tester, 'Actually use ada.okafor@example.com');
    expect(find.textContaining('Email: ada.okafor@example.com'), findsOneWidget);
    expect(find.text('Type your password…'), findsNothing);
    expect(find.widgetWithText(FilledButton, 'Yes, that’s right'), findsOneWidget);
  });

  testWidgets('a guide outage shows Retry and keeps the message',
      (tester) async {
    final guide = ScriptedRagClient([
      const RagUnavailableException('timeout'),
      guideSays(
        'Nice to meet you, Ada.',
        actions: [setField('firstName', 'Ada')],
      ),
    ]);
    await _reachFirstNameStep(tester, guide);

    await _typeComposer(tester, 'Ada');
    expect(find.textContaining('can’t reach the guide'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    // Nothing was saved or advanced.
    expect(find.text('Type your first name…'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Retry'), findsNothing);
    expect(find.text('Type your last name…'), findsOneWidget);
    expect(guide.messages, ['Ada', 'Ada']);
  });

  testWidgets('a value the user never typed is rejected after one retry',
      (tester) async {
    final guide = ScriptedRagClient([
      guideSays(
        'Nice to meet you, Mallory!',
        actions: [setField('firstName', 'Mallory')],
      ),
      guideSays(
        'Nice to meet you, Mallory!',
        actions: [setField('firstName', 'Mallory')],
      ),
    ]);
    await _reachFirstNameStep(tester, guide);

    await _typeComposer(tester, 'Ada');
    expect(guide.messages, hasLength(2));
    expect(guide.messages.last, contains('rejected'));
    expect(find.textContaining('couldn’t apply that yet'), findsOneWidget);
    expect(find.text('Type your first name…'), findsOneWidget);
  });

  testWidgets('questions leave the stage untouched', (tester) async {
    final guide = ScriptedRagClient([
      guideSays(
        'Your details stay private. What’s your first name?',
        actions: [proposes(OnboardingActionType.none)],
      ),
    ]);
    await _reachFirstNameStep(tester, guide);

    await _typeComposer(tester, 'why do you need my name?');
    expect(find.textContaining('stay private'), findsOneWidget);
    expect(find.text('Type your first name…'), findsOneWidget);
  });

  testWidgets('telling the guide you are under 18 blocks onboarding',
      (tester) async {
    final session = SessionState();
    final guide = ScriptedRagClient([
      guideSays(
        'Thanks for telling me.',
        actions: [
          proposes(OnboardingActionType.block, reason: 'under_18'),
        ],
      ),
    ]);
    await _reachFirstNameStep(tester, guide, session: session);

    await _typeComposer(tester, 'I am 16 actually');
    expect(session.legalAgeRejected, isTrue);
    expect(find.textContaining('only for people 18 or older'), findsWidgets);
    expect(find.text('Yes — I’m 18 or older'), findsOneWidget);
  });

  testWidgets('the guide can reopen an earlier answer from chat',
      (tester) async {
    final guide = ScriptedRagClient([
      ..._happyPathTurns(),
      guideSays(
        'No problem — which country are you currently living in?',
        actions: [
          proposes(
            OnboardingActionType.gotoStage,
            stage: OnboardingStageIds.currentResidence,
          ),
        ],
      ),
    ]);
    await _reachFirstNameStep(tester, guide);
    await _giveNameAndEmail(tester);

    await _typeComposer(tester, 'Actually I live in the UK, not Nigeria');
    expect(find.textContaining('currently living in'), findsWidgets);
    expect(find.text('Search all countries'), findsOneWidget);
  });

  group('after sign-up', () {
    Future<ScriptedRagClient> reachOtp(
      WidgetTester tester,
      List<Object> extraTurns,
    ) async {
      final guide = ScriptedRagClient([
        ..._happyPathTurns(),
        ...extraTurns,
      ]);
      await _reachFirstNameStep(tester, guide);
      await _giveNameAndEmail(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Yes, that’s right'));
      await tester.pump();
      await _typeComposer(tester, 'password123');
      expect(find.textContaining('confirmation number'), findsWidgets);
      expect(find.text('Type the email code, or ask me…'), findsOneWidget);
      return guide;
    }

    testWidgets('"code never arrived" resends through the guide',
        (tester) async {
      final guide = await reachOtp(tester, [
        guideSays(
          'Sorry about that — I’ve sent a fresh confirmation number.',
          actions: [proposes(OnboardingActionType.resendOtp)],
        ),
      ]);

      await _typeComposer(tester, 'I did not get the code');
      expect(find.textContaining('fresh confirmation number'), findsOneWidget);
      expect(find.textContaining('Dev preview code: 123456'), findsWidgets);
      expect(
        guide.contexts.last.onboardingState?['allowedActions'],
        containsAll(['resend_otp', 'change_email']),
      );
    });

    testWidgets('a wrong sign-up email is replaced and re-confirmed',
        (tester) async {
      final auth = FakeAccountAuth();
      final guide = ScriptedRagClient([
        ..._happyPathTurns(),
        guideSays(
          'Let’s fix that.',
          actions: [
            proposes(
              OnboardingActionType.changeEmail,
              value: 'ada.right@example.com',
            ),
          ],
        ),
      ]);
      await _reachFirstNameStep(tester, guide, auth: auth);
      await _giveNameAndEmail(tester);
      await tester.tap(find.widgetWithText(FilledButton, 'Yes, that’s right'));
      await tester.pump();
      await _typeComposer(tester, 'password123');

      await _typeComposer(tester, 'wrong email, use ada.right@example.com');
      expect(find.textContaining('Email: ada.right@example.com'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'Yes, that’s right'), findsOneWidget);
      // The unconfirmed sign-up for the typo address was discarded.
      await expectLater(
        auth.signInWithEmailPassword(
          session: SessionState(),
          email: 'ada@example.com',
          password: 'password123',
        ),
        throwsA(anything),
      );
    });

    testWidgets('a name typo after sign-up is fixed without leaving the code step',
        (tester) async {
      await reachOtp(tester, [
        guideSays(
          'Updated your name to Adaeze Okafor.',
          actions: [setField('firstName', 'Adaeze')],
        ),
      ]);

      await _typeComposer(tester, 'my first name is actually Adaeze');
      expect(find.textContaining('Updated your name'), findsOneWidget);
      expect(find.text('Type the email code, or ask me…'), findsOneWidget);
    });
  });

  testWidgets('Change my name or email opens chat on the password step',
      (tester) async {
    final guide = ScriptedRagClient([
      ..._happyPathTurns(),
      guideSays(
        'Sure — what is your first name?',
        actions: [
          proposes(
            OnboardingActionType.gotoStage,
            stage: OnboardingStageIds.firstName,
          ),
        ],
      ),
    ]);
    await _reachFirstNameStep(tester, guide);
    await _giveNameAndEmail(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Yes, that’s right'));
    await tester.pump();

    await tester.tap(find.text('Change my name or email'));
    await tester.pump();
    expect(find.text('Tell me what to change…'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isFalse);

    await _typeComposer(tester, 'I need to change my first name');
    expect(find.text('Type your first name…'), findsOneWidget);
    expect(guide.messages.last, 'I need to change my first name');
  });

  testWidgets('VPN risk detection locks the access gate', (tester) async {
    SharedPreferences.setMockInitialValues({});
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
    expect(find.text('Continue for App Store review'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Nigeria (NG)'), findsNothing);
  });

  testWidgets('App Store review VPN continue unlocks the access gate', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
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
    expect(find.text('Continue for App Store review'), findsOneWidget);
    await tester.tap(find.text('Continue for App Store review'));
    await tester.pump();
    expect(find.textContaining('nationalities'), findsWidgets);
    expect(find.text('I turned off my VPN'), findsNothing);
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
      find.textContaining('We couldn’t read your location'),
      findsOneWidget,
    );
    expect(find.widgetWithText(FilledButton, 'Share my location'), findsOneWidget);
    expect(find.text('Yes — I’m 18 or older'), findsNothing);
  });

  testWidgets('declining location lets the user choose a country instead', (
    tester,
  ) async {
    final session = SessionState();
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        session: session,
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
    await tester.ensureVisible(find.text('I’m in the United Kingdom'));
    await tester.tap(find.text('I’m in the United Kingdom'));
    await tester.pump();
    expect(session.locationGranted, isTrue);
    expect(find.text('Yes — I’m 18 or older'), findsOneWidget);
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
    expect(find.text('Near Me'), findsWidgets);
    expect(find.text('UK visa info hub'), findsOneWidget);
    expect(find.text('Community church'), findsNothing);

    session.updateGuide(corridor: Corridor.uk);
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsOneWidget);
    expect(find.textContaining('Near Me'), findsWidgets);
    // Why: UK Faith has rows after corridor flip; NG listing must not linger.
    expect(find.text('Community church'), findsOneWidget);
    expect(find.text('Document prep centre'), findsNothing);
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

  testWidgets('sign-out returns to landing, not sign-in', (tester) async {
    final session = SessionState()
      ..restoreCompletedOnboarding(
        corridor: Corridor.uk,
        pathway: MigrationPathway.workers,
        readinessStage: 'Ready to apply',
      );

    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        session: session,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    // Why: authenticated shell may throw without Firebase; we only need the
    // first frame so `_hadCompletedOnboarding` sticks before sign-out.
    await tester.pump();
    tester.takeException();

    session.resetForSignedOut();
    await tester.pump();
    await tester.pump();

    expect(find.text('Continue with AI guide'), findsOneWidget);
    expect(find.textContaining('Enter your password'), findsNothing);
    expect(find.textContaining('What email do you sign in with?'), findsNothing);
  });

  testWidgets('welcome Log in asks for the sign-in email, skipping sign-up',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);

    // Why: Log in shares a compact footer row with Legal under Continue.
    await tester.tap(find.widgetWithText(TextButton, 'Log in'));
    await _reachSignInEmailAfterLogIn(tester);

    expect(find.textContaining('What email do you sign in with?'), findsOneWidget);
    expect(find.textContaining('Share my location'), findsNothing);
    expect(find.textContaining('What’s your first name'), findsNothing);
  });

  testWidgets('onboarding shows Log in as a link and opens the email prompt',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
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

    expect(find.widgetWithText(OutlinedButton, 'Log in'), findsNothing);
    await tester.tap(find.widgetWithText(TextButton, 'Log in'));
    await _reachSignInEmailAfterLogIn(tester);

    expect(find.textContaining('What email do you sign in with?'), findsOneWidget);
    // Why: the tapped "Log in" also appears as the user's chat bubble, so look
    // for the link itself.
    expect(find.widgetWithText(TextButton, 'Log in'), findsNothing);
  });

  testWidgets('Log in link works during the welcome intro and stops it',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);
    await _passAiLaunch(tester);
    // Intro is still playing: the link is already on screen.
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.widgetWithText(TextButton, 'Log in'));
    await _reachSignInEmailAfterLogIn(tester);
    expect(find.textContaining('What email do you sign in with?'), findsOneWidget);

    // The rest of the scripted intro must not resume.
    await tester.pump(const Duration(seconds: 60));
    expect(find.widgetWithText(FilledButton, 'I agree'), findsNothing);
    expect(find.textContaining('Share my location'), findsNothing);
  });

  testWidgets('welcome footer is one Legal link that lists the documents',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      GudGideApp(
        firebaseReady: false,
        locationGate: FakeLocationGate(),
        accountAuth: FakeAccountAuth(),
      ),
    );
    await _passColdStart(tester);

    expect(find.text('Legal'), findsOneWidget);
    expect(find.text('Terms and Conditions'), findsNothing);
    expect(find.text('Privacy Policy'), findsNothing);

    // Why: the launch art animates forever, so wait a fixed time, not settle.
    await tester.tap(find.text('Legal'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    for (final title in [
      'Terms and Conditions',
      'Customer Protection',
      'Privacy Policy',
      'Community Rules',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }

    await tester.tap(find.text('Privacy Policy'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Privacy Policy'),
      ),
      findsOneWidget,
    );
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
