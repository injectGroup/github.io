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

    test('defaults to none', () {
      expect(resolveSignInSecurityMethod(), SignInSecurityMethod.none);
    });
  });

  group('UserProfile.wantsLoginEmailOtp', () {
    test('true when method is emailOtp', () {
      final p = UserProfile(signInSecurityMethod: SignInSecurityMethod.emailOtp);
      expect(p.wantsLoginEmailOtp, isTrue);
    });

    test('true for legacy flag with none method', () {
      final p = UserProfile(emailLoginOtpEnabled: true);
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
