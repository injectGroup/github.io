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
}
