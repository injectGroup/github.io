import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/services/auth_service.dart';

void main() {
  test('FakeAccountAuth signs in when email already registered and password matches',
      () async {
    final auth = FakeAccountAuth()
      ..seedAccount(
        email: 'ada@example.com',
        password: 'password123',
        emailVerified: true,
      );
    final session = SessionState()
      ..patchProfile(
        (p) => p.copyWith(
          email: 'ada@example.com',
          fullLegalName: 'Ada Lovelace',
        ),
      );

    await expectLater(
      auth.registerWithEmailPassword(
        session: session,
        email: 'ada@example.com',
        password: 'password123',
        fullLegalName: 'Ada Lovelace',
      ),
      throwsA(
        isA<FirebaseAuthException>().having(
          (e) => e.code,
          'code',
          'email-already-in-use',
        ),
      ),
    );

    await auth.signInWithEmailPassword(
      session: session,
      email: 'ada@example.com',
      password: 'password123',
    );
    expect(session.profile.uid, isNotNull);
    expect(session.profile.email, 'ada@example.com');
    expect(session.profile.emailVerified, isTrue);
  });

  test('FakeAccountAuth rejects the wrong password for an existing email', () async {
    final auth = FakeAccountAuth()
      ..seedAccount(email: 'ada@example.com', password: 'password123');
    final session = SessionState();

    await expectLater(
      auth.signInWithEmailPassword(
        session: session,
        email: 'ada@example.com',
        password: 'wrong-pass',
      ),
      throwsA(
        isA<FirebaseAuthException>().having(
          (e) => e.code,
          'code',
          'wrong-password',
        ),
      ),
    );
  });

  test('FakeAccountAuth completes signup for a different email after conflict',
      () async {
    final auth = FakeAccountAuth()
      ..seedAccount(email: 'old@example.com', password: 'password123');
    final session = SessionState();

    await auth.registerWithEmailPassword(
      session: session,
      email: 'new@example.com',
      password: 'password456',
      fullLegalName: 'Ada Lovelace',
    );
    expect(session.profile.email, 'new@example.com');
    expect(session.profile.emailVerified, isFalse);

    final code = await auth.sendRegistrationOtp(session);
    expect(code, FakeAccountAuth.debugOtp);
    final ok = await auth.verifyRegistrationOtp(
      session: session,
      code: FakeAccountAuth.debugOtp,
    );
    expect(ok, isTrue);
    expect(session.profile.emailVerified, isTrue);
  });

  test('normalizeRegistrationOtp accepts spaced and pasted codes', () {
    expect(normalizeRegistrationOtp('123456'), '123456');
    expect(normalizeRegistrationOtp('123 456'), '123456');
    expect(normalizeRegistrationOtp('code: 123456 please'), '123456');
    expect(normalizeRegistrationOtp('12-34'), isNull);
    expect(normalizeRegistrationOtp('abcdef'), isNull);
  });

  test('FakeAccountAuth verifies spaced OTP paste', () async {
    final auth = FakeAccountAuth();
    final session = SessionState();
    await auth.registerWithEmailPassword(
      session: session,
      email: 'otp@example.com',
      password: 'password123',
      fullLegalName: 'Ada Lovelace',
    );
    await auth.sendRegistrationOtp(session);
    final ok = await auth.verifyRegistrationOtp(
      session: session,
      code: '123 456',
    );
    expect(ok, isTrue);
    expect(session.profile.emailVerified, isTrue);
  });

  test('FakeAccountAuth sign-in of a verified account enters the app', () async {
    final auth = FakeAccountAuth()
      ..seedAccount(email: 'ada@example.com', password: 'password123');
    final session = SessionState();

    await auth.signInWithEmailPassword(
      session: session,
      email: 'ada@example.com',
      password: 'password123',
    );

    expect(session.onboardingComplete, isTrue);
    expect(session.accessGateComplete, isTrue);
  });

  test('FakeAccountAuth sign-in of an unverified account stays in onboarding',
      () async {
    final auth = FakeAccountAuth()
      ..seedAccount(
        email: 'ada@example.com',
        password: 'password123',
        emailVerified: false,
      );
    final session = SessionState();

    await auth.signInWithEmailPassword(
      session: session,
      email: 'ada@example.com',
      password: 'password123',
    );

    expect(session.onboardingComplete, isFalse);
    expect(session.profile.emailVerified, isFalse);
  });

  test(
      'FakeAccountAuth verified-but-stuck account resumes without entering shell',
      () async {
    final auth = FakeAccountAuth()
      ..seedAccount(
        email: 'cynthia@example.com',
        password: 'password123',
        emailVerified: true,
        onboardingComplete: false,
      );
    final session = SessionState();

    await auth.signInWithEmailPassword(
      session: session,
      email: 'cynthia@example.com',
      password: 'password123',
    );

    expect(session.profile.emailVerified, isTrue);
    expect(session.onboardingComplete, isFalse);
    expect(session.accessGateComplete, isFalse);
    expect(session.onboardingBlocker, OnboardingBlocker.location);
  });

  test(
      'FakeAccountAuth login OTP pref blocks shell until code matches',
      () async {
    final auth = FakeAccountAuth()
      ..seedAccount(
        email: 'ada@example.com',
        password: 'password123',
        emailLoginOtpEnabled: true,
      );
    final session = SessionState();

    await auth.signInWithEmailPassword(
      session: session,
      email: 'ada@example.com',
      password: 'password123',
    );

    expect(session.profile.emailLoginOtpEnabled, isTrue);
    expect(session.loginOtpPending, isTrue);
    // Why: durable complete stays true through Email OTP; only loginOtpPending
    // holds the shell (hello.haldu re-intake bug).
    expect(session.onboardingComplete, isTrue);

    await auth.sendLoginOtp(session);
    final ok = await auth.verifyLoginOtp(
      session: session,
      code: '123 456',
    );

    expect(ok, isTrue);
    expect(session.loginOtpPending, isFalse);
    expect(session.onboardingComplete, isTrue);
  });

  test('FakeAccountAuth persists email login OTP preference', () async {
    final auth = FakeAccountAuth()
      ..seedAccount(email: 'ada@example.com', password: 'password123');
    final session = SessionState();
    await auth.signInWithEmailPassword(
      session: session,
      email: 'ada@example.com',
      password: 'password123',
    );

    session.setEmailLoginOtpEnabled(true);
    await auth.persistEmailLoginOtpPref(session);

    final again = SessionState();
    await auth.signInWithEmailPassword(
      session: again,
      email: 'ada@example.com',
      password: 'password123',
    );
    expect(again.profile.emailLoginOtpEnabled, isTrue);
    expect(again.loginOtpPending, isTrue);
  });

  group('password reset', () {
    test('records a reset for a known account', () async {
      final auth = FakeAccountAuth()
        ..seedAccount(email: 'ada@example.com', password: 'password123');

      await auth.sendPasswordResetEmail(' Ada@Example.com ');

      expect(auth.passwordResetsSentTo, ['ada@example.com']);
    });

    test('returns normally for an unknown address and sends nothing', () async {
      final auth = FakeAccountAuth()
        ..seedAccount(email: 'ada@example.com', password: 'password123');

      await auth.sendPasswordResetEmail('nobody@example.com');

      expect(auth.passwordResetsSentTo, isEmpty);
    });

    test('rejects a malformed address', () async {
      final auth = FakeAccountAuth();

      await expectLater(
        auth.sendPasswordResetEmail('not-an-email'),
        throwsA(
          isA<FirebaseAuthException>()
              .having((e) => e.code, 'code', 'invalid-email'),
        ),
      );
    });

    test('a queued failure code is thrown once, then cleared', () async {
      final auth = FakeAccountAuth()
        ..seedAccount(email: 'ada@example.com', password: 'password123')
        ..nextPasswordResetFailureCode = 'too-many-requests';

      await expectLater(
        auth.sendPasswordResetEmail('ada@example.com'),
        throwsA(
          isA<FirebaseAuthException>()
              .having((e) => e.code, 'code', 'too-many-requests'),
        ),
      );
      await auth.sendPasswordResetEmail('ada@example.com');

      expect(auth.passwordResetsSentTo, ['ada@example.com']);
    });
  });

  group('authErrorFromCallable', () {
    String codeFor(String functionsCode) => authErrorFromCallable(
          FirebaseFunctionsException(message: 'm', code: functionsCode),
        ).code;

    test('maps security-mail callable failures to Auth codes the UI knows', () {
      expect(codeFor('invalid-argument'), 'invalid-email');
      expect(codeFor('resource-exhausted'), 'too-many-requests');
      expect(codeFor('already-exists'), 'email-already-in-use');
      expect(codeFor('failed-precondition'), 'requires-recent-login');
      expect(codeFor('unavailable'), 'network-request-failed');
      expect(codeFor('internal'), 'unknown');
    });
  });
}
