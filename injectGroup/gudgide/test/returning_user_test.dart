import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/core/auth_guidance.dart';
import 'package:gudgide/core/onboarding_actions.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/features/onboarding/onboarding_screen.dart';
import 'package:gudgide/services/ai_consent_store.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/location_gate.dart' show FakeLocationGate;
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/remembered_account_store.dart';
import 'package:gudgide/services/vpn_risk_client.dart';
import 'package:gudgide/widgets/chat_send_button.dart';
import 'package:gudgide/widgets/obscuring_text_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/scripted_rag_client.dart';

bool _composerSoftMasked(TextField field) {
  final c = field.controller;
  if (c is ObscuringTextController && c.softObscure) return true;
  return field.obscureText;
}

/// Records everything the guide would receive, then reports it unavailable so
/// the screen uses its structured fallbacks. Lets tests prove that passwords
/// and account existence never reach the model.
class _RecordingRag extends RagClient {
  final sent = <String>[];

  String get everything => sent.join('\n');

  @override
  Future<RagReply> ask(
    String message, {
    RagAskContext context = const RagAskContext(),
  }) async {
    sent
      ..add(message)
      ..add('${context.authEvent}')
      ..add('${context.history}')
      ..add('${context.onboardingState}');
    throw const RagUnavailableException('test_recording');
  }
}

/// A guide that never answers, like a stalled callable on a bad connection.
class _HangingRag extends RagClient {
  @override
  Future<RagReply> ask(
    String message, {
    RagAskContext context = const RagAskContext(),
  }) =>
      Completer<RagReply>().future;
}

/// Welcome beats show a typing indicator (max ~2.8s) before their text.
const _pastTypingIndicator = Duration(seconds: 3);

const _ada = 'ada@example.com';
const _adaPassword = 'password123';

Future<SessionState> _openSignIn(
  WidgetTester tester, {
  required FakeAccountAuth auth,
  RagClient? guide,
  bool remembered = true,
  bool consentOnFile = true,
  bool startInSignIn = false,
}) async {
  // Why: a device that remembers an account has already been through the
  // permission step, so sign-in tests start with consent saved.
  SharedPreferences.setMockInitialValues({
    if (consentOnFile)
      'ai_consent_record_v1': jsonEncode(
        AiConsentRecord(
          granted: true,
          version: aiConsentVersion,
          decidedAt: DateTime.utc(2026, 11, 19),
          synced: true,
        ).toJson(),
      ),
  });
  if (remembered && !startInSignIn) {
    await tester.runAsync(
      () => RememberedAccountStore().remember(email: _ada, firstName: 'Ada'),
    );
  }
  final session = SessionState();
  await tester.pumpWidget(
    MaterialApp(
      theme: GudGideTheme.light(),
      home: OnboardingScreen(
        session: session,
        themeController: ThemeController(),
        locationGate: FakeLocationGate(),
        vpnRiskClient: FakeVpnRiskClient(),
        accountAuth: auth,
        ragClient: guide ?? _RecordingRag(),
        startInSignIn: startInSignIn,
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return session;
}

/// Log-in launch → “I’m new” → name + email → create-password step.
Future<void> _reachCreatePassword(
  WidgetTester tester, {
  required FakeAccountAuth auth,
  RagClient? guide,
}) async {
  final turns = ScriptedRagClient([
    guideSays(
      'Got it — new.member@example.com. What’s your first name?',
      actions: [setField('email', 'new.member@example.com')],
    ),
    guideSays(
      'Nice to meet you, Ada Okafor.',
      actions: [
        setField('firstName', 'Ada'),
        setField('lastName', 'Okafor'),
      ],
    ),
  ]);
  await _openSignIn(
    tester,
    auth: auth,
    guide: guide ?? turns,
    remembered: false,
    startInSignIn: true,
  );
  await _tapMoreOption(tester, 'I’m new — create an account');
  // Why: login→sign-up must finish location / 18+ / VPN before account email.
  await tester.tap(find.text('Share my location'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.tap(find.text('Yes — I’m 18 or older'));
  await tester.pump();
  await tester.tap(find.text('Yes — I’m not using a VPN'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await _send(tester, 'new.member@example.com');
  await _send(tester, 'Ada Okafor');
  expect(find.widgetWithText(FilledButton, 'Yes, that’s right'), findsOneWidget);
  await _tap(tester, 'Yes, that’s right');
  expect(
    find.text('Password for new.member@example.com…'),
    findsOneWidget,
  );
  // Why: the email chip was removed — the hint already names the address.
  expect(
    find.text('Creating account for new.member@example.com'),
    findsNothing,
  );
}

Future<void> _send(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.pump();
  await tester.tap(find.byTooltip('Send').first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

/// Opens More options then taps a buried sign-in action.
///
/// Why: no pumpAndSettle — onboarding may keep timers/animations alive.
/// Menu items live in an overlay, so skip ensureVisible (it scrolls the wrong
/// scrollable and the tap misses).
Future<void> _tapMoreOption(WidgetTester tester, String label) async {
  await tester.tap(find.text('More options'));
  await tester.pump();
  // Why: let the popup route finish opening before the item is hit-testable.
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(find.text(label).hitTestable());
  await tester.pump();
}

Future<void> _tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

FakeAccountAuth _authWithAda({bool verified = true}) => FakeAccountAuth()
  ..seedAccount(email: _ada, password: _adaPassword, emailVerified: verified);

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('recognising a returning user', () {
    testWidgets('greets by name and goes straight to the password', (tester) async {
      await _openSignIn(tester, auth: _authWithAda());

      expect(
        find.textContaining('Welcome back, Ada. Enter your password to sign in as $_ada'),
        findsOneWidget,
      );
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.textContaining('Step 1 of 6'), findsNothing);
      final composer = tester.widget<TextField>(find.byType(TextField));
      expect(composer.keyboardType, TextInputType.text);
      expect(_composerSoftMasked(composer), isTrue);
      expect(composer.obscureText, isFalse);
      expect(find.byTooltip('Show password'), findsOneWidget);
    });

    testWidgets('skips the welcome beats and the location / 18+ / VPN gates',
        (tester) async {
      await _openSignIn(tester, auth: _authWithAda());

      expect(find.text('Share my location'), findsNothing);
      expect(find.textContaining('Hey — welcome to gudgide'), findsNothing);
      expect(find.byTooltip('Send'), findsOneWidget);
    });

    testWidgets('asks for AI permission before the password when none is saved',
        (tester) async {
      await _openSignIn(tester, auth: _authWithAda(), consentOnFile: false);

      expect(find.textContaining('Do you agree?'), findsOneWidget);
      expect(find.byTooltip('Send'), findsNothing);

      await tester.tap(find.widgetWithText(FilledButton, 'I agree'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(
        find.textContaining('Enter your password to sign in as $_ada'),
        findsOneWidget,
      );
      expect(find.byTooltip('Send'), findsOneWidget);
    });

    testWidgets('declining AI permission still lets a returning member sign in',
        (tester) async {
      await _openSignIn(tester, auth: _authWithAda(), consentOnFile: false);

      await _tap(tester, 'I don’t agree');

      expect(find.textContaining('companion AI stays off'), findsOneWidget);
      expect(find.byTooltip('Send'), findsOneWidget);
    });

    testWidgets(
        'launch Login without consent asks Agree before the sign-in email',
        (tester) async {
      await _openSignIn(
        tester,
        auth: _authWithAda(),
        remembered: false,
        consentOnFile: false,
        startInSignIn: true,
      );
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.textContaining('Do you agree?'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, 'I agree'), findsOneWidget);
      expect(
        find.textContaining('What email do you sign in with?'),
        findsNothing,
      );

      await _tap(tester, 'I agree');

      expect(
        find.textContaining('What email do you sign in with?'),
        findsOneWidget,
      );
    });

    testWidgets('a device with no remembered account gets the normal welcome',
        (tester) async {
      await _openSignIn(tester, auth: _authWithAda(), remembered: false);
      await tester.pump(_pastTypingIndicator);

      expect(find.textContaining('Welcome back'), findsNothing);
      expect(
        find.textContaining('Hey — welcome to gudgide'),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('signing in', () {
    testWidgets('the right password enters the app', (tester) async {
      final session = await _openSignIn(tester, auth: _authWithAda());

      await _send(tester, _adaPassword);

      expect(session.onboardingComplete, isTrue);
      expect(session.profile.email, _ada);
    });

    testWidgets(
        'login Email OTP after password opens the code step (not shell)',
        (tester) async {
      // Why: AuthService sets onboardingComplete + loginOtpPending together;
      // returning sign-in used to early-return on complete and leave the
      // password composer (customer stuck / skip digits).
      final auth = FakeAccountAuth()
        ..seedAccount(
          email: _ada,
          password: _adaPassword,
          emailVerified: true,
          emailLoginOtpEnabled: true,
        );
      final session = await _openSignIn(tester, auth: auth);

      await _send(tester, _adaPassword);

      expect(session.onboardingComplete, isTrue);
      expect(session.loginOtpPending, isTrue);
      expect(find.textContaining('confirmation number'), findsOneWidget);
      expect(
        find.textContaining('Enter the password'),
        findsNothing,
      );

      await _send(tester, FakeAccountAuth.debugOtp);

      expect(session.loginOtpPending, isFalse);
      expect(session.onboardingComplete, isTrue);
    });

    testWidgets('the password is masked in the chat bubble', (tester) async {
      await _openSignIn(tester, auth: _authWithAda());

      await _send(tester, 'wrong-password-1');

      expect(find.text('••••••••'), findsOneWidget);
      expect(find.text('wrong-password-1'), findsNothing);
    });

    testWidgets('a wrong password gets a neutral answer and keeps the stage',
        (tester) async {
      final rag = _RecordingRag();
      final session =
          await _openSignIn(tester, auth: _authWithAda(), guide: rag);

      await _send(tester, 'Sup3r-secret-pw');

      expect(find.text(AuthGuidance.credentialsRejected.message), findsOneWidget);
      expect(session.onboardingComplete, isFalse);
      expect(find.byTooltip('Send'), findsOneWidget);
    });

    testWidgets('a stalled guide cannot keep the password box locked',
        (tester) async {
      await _openSignIn(tester, auth: _authWithAda(), guide: _HangingRag());

      await _send(tester, 'Sup3r-secret-pw');
      // Why: Auth failed already — the field stays enabled (web-safe) and busy
      // clears before the hanging guide narrate, so retry is not blocked.
      // TextField.enabled == null means enabled (Flutter default).
      expect(
        tester.widget<TextField>(find.byType(TextField)).enabled,
        isNot(false),
      );
      expect(
        tester.widget<ChatSendButton>(find.byType(ChatSendButton)).busy,
        isFalse,
      );
      // Remounted composer must accept a new password without reload.
      await tester.enterText(find.byType(TextField), 'Another-try-99');
      await tester.pump();
      expect(find.text('Another-try-99'), findsOneWidget);

      await tester.pump(const Duration(seconds: 7));

      expect(find.text(AuthGuidance.credentialsRejected.message), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).enabled,
        isNot(false),
      );
    });

    testWidgets('an unknown email gets exactly the same answer as a wrong password',
        (tester) async {
      final rag = _RecordingRag();
      // Remembered hint exists but the account does not (e.g. deleted).
      await _openSignIn(tester, auth: FakeAccountAuth(), guide: rag);

      await _send(tester, 'Sup3r-secret-pw');

      expect(find.text(AuthGuidance.credentialsRejected.message), findsOneWidget);
      // The guide was asked to narrate, and was never told the account is missing.
      expect(rag.sent, isNotEmpty);
      expect(rag.everything, isNot(contains('user-not-found')));
    });

    testWidgets('the typed password never reaches the guide', (tester) async {
      final rag = _RecordingRag();
      await _openSignIn(tester, auth: _authWithAda(), guide: rag);

      await _send(tester, 'Sup3r-secret-pw');
      await _send(tester, 'zq9!');

      expect(rag.sent, isNotEmpty);
      expect(rag.everything, isNot(contains('Sup3r-secret-pw')));
      expect(rag.everything, isNot(contains('zq9!')));
    });

    testWidgets('a too-short password is refused locally with a fixed message',
        (tester) async {
      final session = await _openSignIn(tester, auth: _authWithAda());

      await _send(tester, 'short');

      expect(find.text(AuthGuidance.passwordTooShort.message), findsOneWidget);
      expect(session.onboardingComplete, isFalse);
    });

    testWidgets('an email typed into the password box is not tried as a password',
        (tester) async {
      final session = await _openSignIn(tester, auth: _authWithAda());

      await _send(tester, 'other@example.com');

      expect(find.textContaining('looks like an email address'), findsOneWidget);
      expect(session.profile.email, _ada);
    });

    testWidgets('an unconfirmed account goes to the code step, then in',
        (tester) async {
      final session =
          await _openSignIn(tester, auth: _authWithAda(verified: false));

      await _send(tester, _adaPassword);

      expect(find.textContaining('confirmation number'), findsOneWidget);
      expect(session.onboardingComplete, isFalse);

      await _send(tester, FakeAccountAuth.debugOtp);

      expect(session.onboardingComplete, isTrue);
    });

    testWidgets('a sign-in service failure is explained without a raw code',
        (tester) async {
      await _openSignIn(tester, auth: _ThrowingSignIn('too-many-requests'));

      await _send(tester, _adaPassword);

      expect(find.textContaining('too many sign-in attempts'), findsOneWidget);
      expect(find.textContaining('too-many-requests'), findsNothing);
      expect(
        find.textContaining(AuthGuidance.replyToRetryHint),
        findsOneWidget,
      );
      // Why: help chat so a reply is not treated as another password.
      expect(
        _composerSoftMasked(tester.widget<TextField>(find.byType(TextField))),
        isFalse,
      );
      expect(find.textContaining('Tell me what’s going wrong'), findsOneWidget);
    });

    testWidgets(
        'a network sign-in failure asks for a reply and opens chat mode',
        (tester) async {
      await _openSignIn(
        tester,
        auth: _ThrowingSignIn('network-request-failed'),
      );

      await _send(tester, _adaPassword);

      expect(
        find.text(AuthGuidance.forSignInError('network-request-failed').message),
        findsOneWidget,
      );
      expect(
        _composerSoftMasked(tester.widget<TextField>(find.byType(TextField))),
        isFalse,
      );
      expect(find.textContaining('Tell me what’s going wrong'), findsOneWidget);
      expect(find.text('Back to sign in'), findsOneWidget);
    });

    testWidgets(
        'a wrong password keeps password mode for an immediate retry',
        (tester) async {
      await _openSignIn(tester, auth: _authWithAda());

      await _send(tester, 'wrong-password-1');

      expect(find.text(AuthGuidance.credentialsRejected.message), findsOneWidget);
      expect(
        _composerSoftMasked(tester.widget<TextField>(find.byType(TextField))),
        isTrue,
      );
    });
  });

  group('create-password unlock', () {
    testWidgets(
        'create-password uses a text keyboard with Show, not the email keyboard',
        (tester) async {
      await _reachCreatePassword(tester, auth: FakeAccountAuth());

      final composer = tester.widget<TextField>(find.byType(TextField));
      // Why: email keyboard hides # and most symbols on iPhone; soft-obscure
      // keeps TextInputType.text without a platform password InputType.
      expect(composer.keyboardType, TextInputType.text);
      expect(_composerSoftMasked(composer), isTrue);
      expect(composer.obscureText, isFalse);
      expect(composer.smartDashesType, SmartDashesType.disabled);
      expect(find.byTooltip('Show password'), findsOneWidget);
    });

    testWidgets('a refused create-password attempt stays typeable',
        (tester) async {
      await _reachCreatePassword(tester, auth: FakeAccountAuth());

      await _send(tester, 'short');
      expect(find.textContaining('Use at least 8 characters'), findsWidgets);
      expect(
        tester.widget<ChatSendButton>(find.byType(ChatSendButton)).busy,
        isFalse,
      );

      await tester.enterText(find.byType(TextField), 'Another-try-99');
      await tester.pump();
      // Why: obscure TextField can expose the value more than once in the tree.
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Another-try-99',
      );
    });

    testWidgets(
        'Auth register failure unlocks the create-password box for retry',
        (tester) async {
      final auth = FakeAccountAuth()..nextRegisterFailureCode = 'weak-password';
      await _reachCreatePassword(tester, auth: auth);

      await _send(tester, 'password123');
      expect(
        tester.widget<TextField>(find.byType(TextField)).enabled,
        isNot(false),
      );
      expect(
        tester.widget<ChatSendButton>(find.byType(ChatSendButton)).busy,
        isFalse,
      );
      expect(find.textContaining('stronger password'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Retry-Pass-99');
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Retry-Pass-99',
      );
    });
  });

  group('forgot password', () {
    testWidgets('emails a reset link and says so neutrally', (tester) async {
      final auth = _authWithAda();
      await _openSignIn(tester, auth: auth);

      await _tap(tester, 'Forgot password?');

      expect(auth.passwordResetsSentTo, [_ada]);
      expect(
        find.text(AuthGuidance.passwordResetRequested.message),
        findsOneWidget,
      );
      expect(find.text('Send the reset link again'), findsOneWidget);
    });

    testWidgets(
        'create-password offers reset when Auth already holds that email',
        (tester) async {
      const email = 'new.member@example.com';
      final auth = FakeAccountAuth();
      await _reachCreatePassword(tester, auth: auth);
      // Why: seed after the email step — pre-seeding would route to login
      // via emailHasAccount before create-password is shown.
      auth.seedAccount(
        email: email,
        password: 'Prior-Pass-99',
        emailVerified: false,
      );

      expect(find.text('Forgot password?'), findsOneWidget);
      await _tap(tester, 'Forgot password?');

      expect(auth.passwordResetsSentTo, [email]);
      expect(
        find.text(AuthGuidance.passwordResetRequested.message),
        findsOneWidget,
      );
    });

    testWidgets(
        'create-password reset tells the truth when Auth never saved the email',
        (tester) async {
      final auth = FakeAccountAuth();
      await _reachCreatePassword(tester, auth: auth);

      expect(find.text('Forgot password?'), findsOneWidget);
      await _tap(tester, 'Forgot password?');

      expect(auth.passwordResetsSentTo, isEmpty);
      expect(
        find.text(AuthGuidance.signupNothingSaved.message),
        findsOneWidget,
      );
      expect(
        find.text(AuthGuidance.passwordResetRequested.message),
        findsNothing,
      );
    });

    testWidgets('the reply is identical when no account exists', (tester) async {
      final auth = FakeAccountAuth();
      await _openSignIn(tester, auth: auth);

      await _tap(tester, 'Forgot password?');

      expect(auth.passwordResetsSentTo, isEmpty);
      expect(
        find.text(AuthGuidance.passwordResetRequested.message),
        findsOneWidget,
      );
    });

    testWidgets('can send the link again', (tester) async {
      final auth = _authWithAda();
      await _openSignIn(tester, auth: auth);

      await _tap(tester, 'Forgot password?');
      await _tap(tester, 'Send the reset link again');

      expect(auth.passwordResetsSentTo, [_ada, _ada]);
    });

    testWidgets('rate limiting is explained, not reported as success',
        (tester) async {
      final auth = _authWithAda()..nextPasswordResetFailureCode = 'too-many-requests';
      await _openSignIn(tester, auth: auth);

      await _tap(tester, 'Forgot password?');

      expect(find.textContaining('requested very recently'), findsOneWidget);
      expect(find.text(AuthGuidance.passwordResetRequested.message), findsNothing);
      expect(find.textContaining('too-many-requests'), findsNothing);
      expect(find.text('Forgot password?'), findsWidgets);
    });
  });

  group('not you', () {
    testWidgets('forgets the device, wipes the transcript and restarts onboarding',
        (tester) async {
      final session = await _openSignIn(tester, auth: _authWithAda());

      await _tapMoreOption(tester, 'Not you? Start fresh');
      await tester.pump(_pastTypingIndicator);

      expect(find.textContaining('Ada'), findsNothing);
      expect(find.textContaining(_ada), findsNothing);
      expect(find.textContaining('Hey — welcome to gudgide'), findsOneWidget);
      expect(session.profile.email, isEmpty);
      final left = await tester.runAsync(() => RememberedAccountStore().load());
      expect(left, isNull);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a different email signs in to that account instead',
        (tester) async {
      final auth = _authWithAda()
        ..seedAccount(email: 'other@example.com', password: 'password456');
      final session = await _openSignIn(tester, auth: auth);

      await _tapMoreOption(tester, 'Use a different email');
      expect(find.text('Which email do you sign in with?'), findsOneWidget);
      expect(find.text('More options'), findsOneWidget);

      await _send(tester, 'other@example.com');
      expect(
        find.textContaining('Enter the password for other@example.com'),
        findsOneWidget,
      );

      await _send(tester, 'password456');
      expect(session.onboardingComplete, isTrue);
      expect(session.profile.email, 'other@example.com');
    });

    testWidgets('can go back to the remembered account', (tester) async {
      final session = await _openSignIn(tester, auth: _authWithAda());

      await _tapMoreOption(tester, 'Use a different email');
      await _tapMoreOption(tester, 'Back to $_ada');

      expect(session.profile.email, _ada);
      expect(
        find.textContaining('Enter the password for $_ada'),
        findsOneWidget,
      );
    });
  });

  group('help from the guide', () {
    testWidgets('"I forgot my password" in chat sends the reset link',
        (tester) async {
      final auth = _authWithAda();
      final guide = ScriptedRagClient([
        guideSays(
          'No problem — I’ve found your account and sent a link.',
          actions: [proposes(OnboardingActionType.requestReset)],
        ),
      ]);
      await _openSignIn(tester, auth: auth, guide: guide);

      await _tapMoreOption(tester, 'I need help signing in');
      await _send(tester, 'I forgot my password');

      expect(auth.passwordResetsSentTo, [_ada]);
      expect(
        find.text(AuthGuidance.passwordResetRequested.message),
        findsOneWidget,
      );
      // The guide's own wording is dropped so a reset reply can never hint
      // whether an account exists.
      expect(find.textContaining('found your account'), findsNothing);
    });

    testWidgets('the guide sees the sign-in stage and never a password',
        (tester) async {
      final guide = ScriptedRagClient([guideSays('Happy to help.')]);
      await _openSignIn(tester, auth: _authWithAda(), guide: guide);

      await _tapMoreOption(tester, 'I need help signing in');
      await _send(tester, 'it keeps saying my password is wrong');

      final state = guide.contexts.single.onboardingState!;
      expect(state['stage'], 'signIn');
      expect(state['allowedActions'], contains('request_reset'));
      expect(state['allowedActions'], isNot(contains('set_field')));
      expect(state.toString().toLowerCase(), isNot(contains('password:')));
      expect(find.text('Happy to help.'), findsOneWidget);
    });

    testWidgets('the guide can switch the sign-in email the user typed',
        (tester) async {
      final auth = _authWithAda()
        ..seedAccount(email: 'other@example.com', password: 'password456');
      final guide = ScriptedRagClient([
        guideSays(
          'Sure.',
          actions: [
            proposes(
              OnboardingActionType.switchSignInEmail,
              value: 'other@example.com',
            ),
          ],
        ),
      ]);
      final session = await _openSignIn(tester, auth: auth, guide: guide);

      await _tapMoreOption(tester, 'I need help signing in');
      await _send(tester, 'I actually use other@example.com');

      expect(session.profile.email, 'other@example.com');
      expect(
        find.textContaining('Enter the password for other@example.com'),
        findsOneWidget,
      );
    });

    testWidgets('an email the user never typed is not accepted from the guide',
        (tester) async {
      final guide = ScriptedRagClient([
        for (var i = 0; i < 2; i++)
          guideSays(
            'Switching.',
            actions: [
              proposes(
                OnboardingActionType.switchSignInEmail,
                value: 'someone-else@example.com',
              ),
            ],
          ),
      ]);
      final session = await _openSignIn(tester, auth: _authWithAda(), guide: guide);

      await _tapMoreOption(tester, 'I need help signing in');
      await _send(tester, 'use my other email');

      expect(session.profile.email, _ada);
    });

    testWidgets('a guide outage keeps the message and offers Retry',
        (tester) async {
      final guide = ScriptedRagClient([
        const RagUnavailableException('down'),
        guideSays('Back again.'),
      ]);
      await _openSignIn(tester, auth: _authWithAda(), guide: guide);

      await _tapMoreOption(tester, 'I need help signing in');
      await _send(tester, 'help');
      expect(find.text('Retry'), findsOneWidget);

      await _tap(tester, 'Retry');
      expect(find.text('Back again.'), findsOneWidget);
    });

    testWidgets('a returning account cannot be re-registered by change_email',
        (tester) async {
      final auth = _authWithAda(verified: false);
      final guide = ScriptedRagClient([
        guideSays(
          'Done.',
          actions: [
            proposes(OnboardingActionType.changeEmail, value: 'new@example.com'),
          ],
        ),
      ]);
      await _openSignIn(tester, auth: auth, guide: guide);
      await _send(tester, _adaPassword);

      await _send(tester, 'my email is wrong, it is new@example.com');

      expect(find.textContaining('created earlier'), findsOneWidget);
      // The unconfirmed account must not have been discarded.
      await auth.signInWithEmailPassword(
        session: SessionState(),
        email: _ada,
        password: _adaPassword,
      );
    });
  });
}

/// Auth stand-in whose sign-in fails with a fixed Firebase code.
class _ThrowingSignIn extends FakeAccountAuth {
  _ThrowingSignIn(this.code);

  final String code;

  @override
  Future<void> signInWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
  }) async {
    throw FirebaseAuthException(code: code);
  }
}
