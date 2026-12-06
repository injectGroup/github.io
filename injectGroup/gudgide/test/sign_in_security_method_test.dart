import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/sign_in_security_method.dart';
import 'package:gudgide/core/user_profile.dart';

void main() {
  group('resolveSignInSecurityMethod', () {
    test('prefers stored emailOtp', () {
      expect(
        resolveSignInSecurityMethod(
          stored: 'emailOtp',
          emailLoginOtpEnabled: false,
        ),
        SignInSecurityMethod.emailOtp,
      );
    });

    test('prefers stored authenticator', () {
      expect(
        resolveSignInSecurityMethod(
          stored: 'authenticator',
          emailLoginOtpEnabled: true,
        ),
        SignInSecurityMethod.authenticator,
      );
    });

    test('legacy emailLoginOtpEnabled maps to emailOtp', () {
      expect(
        resolveSignInSecurityMethod(emailLoginOtpEnabled: true),
        SignInSecurityMethod.emailOtp,
      );
    });

    test('mfa marker maps to authenticator when unset', () {
      expect(
        resolveSignInSecurityMethod(mfaEnrolledMarker: true),
        SignInSecurityMethod.authenticator,
      );
    });

    test('unset / none defaults to required emailOtp', () {
      expect(resolveSignInSecurityMethod(), SignInSecurityMethod.emailOtp);
      expect(
        resolveSignInSecurityMethod(stored: 'none'),
        SignInSecurityMethod.emailOtp,
      );
    });
  });

  group('choosable methods', () {
    test('password-only is not choosable', () {
      expect(SignInSecurityMethod.none.isChoosable, isFalse);
      expect(kChoosableSignInSecurityMethods, [
        SignInSecurityMethod.emailOtp,
        SignInSecurityMethod.authenticator,
      ]);
    });
  });

  group('UserProfile.wantsLoginEmailOtp', () {
    test('true when method is emailOtp', () {
      final p = UserProfile(signInSecurityMethod: SignInSecurityMethod.emailOtp);
      expect(p.wantsLoginEmailOtp, isTrue);
    });

    test('true for legacy none (required default)', () {
      final p = UserProfile();
      expect(p.wantsLoginEmailOtp, isTrue);
    });

    test('false when authenticator', () {
      final p = UserProfile(
        signInSecurityMethod: SignInSecurityMethod.authenticator,
        emailLoginOtpEnabled: true,
      );
      expect(p.wantsLoginEmailOtp, isFalse);
    });
  });

  group('SignInSecurityPending', () {
    test('round-trips from/to and startedAtMs', () {
      final pending = SignInSecurityPending(
        from: SignInSecurityMethod.authenticator,
        to: SignInSecurityMethod.emailOtp,
        startedAt: DateTime.utc(2026, 12, 6, 12),
      );
      final back = SignInSecurityPending.fromFirestore(pending.toFirestore());
      expect(back, isNotNull);
      expect(back!.from, SignInSecurityMethod.authenticator);
      expect(back.to, SignInSecurityMethod.emailOtp);
      expect(back.startedAt?.millisecondsSinceEpoch,
          pending.startedAt!.millisecondsSinceEpoch);
      expect(back.isChoosableTarget, isTrue);
      expect(back.isExpired, isFalse);
    });

    test('rejects same from/to and unknown methods', () {
      expect(
        SignInSecurityPending.fromFirestore({
          'from': 'authenticator',
          'to': 'authenticator',
          'startedAtMs': 1,
        }),
        isNull,
      );
      expect(
        SignInSecurityPending.fromFirestore({'from': 'x', 'to': 'emailOtp'}),
        isNull,
      );
    });

    test('marks older than ttl as expired', () {
      final old = SignInSecurityPending(
        from: SignInSecurityMethod.authenticator,
        to: SignInSecurityMethod.emailOtp,
        startedAt: DateTime.now().toUtc().subtract(const Duration(hours: 25)),
      );
      expect(old.isExpired, isTrue);
    });
  });

  group('AuthenticatorProfile', () {
    test('round-trips name and description', () {
      const p = AuthenticatorProfile(
        name: 'iPhone',
        description: 'Google Authenticator · home',
        factorUid: 'abc',
      );
      final back = AuthenticatorProfile.fromFirestore(p.toFirestore());
      expect(back.name, 'iPhone');
      expect(back.description, 'Google Authenticator · home');
      expect(back.factorUid, 'abc');
    });
  });

  group('UserProfile Firestore round-trip', () {
    test('writes and reads signInSecurityMethod', () {
      final p = UserProfile(
        email: 'a@b.com',
        emailVerified: true,
        signInSecurityMethod: SignInSecurityMethod.authenticator,
        emailLoginOtpEnabled: false,
      );
      final map = p.toFirestore();
      expect(map['signInSecurityMethod'], 'authenticator');
      final back = UserProfile.fromFirestore(map);
      expect(back.signInSecurityMethod, SignInSecurityMethod.authenticator);
    });
  });
}
