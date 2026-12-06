/// Either/or extra sign-in step after password (customer + staff).
///
/// Why: Settings exposes one active method — Email OTP **or** authenticator —
/// not both. Registration email verify stays separate from this choice.
enum SignInSecurityMethod {
  /// Password only (no extra step on returning sign-in).
  none,

  /// 6-digit code emailed after password ([emailLoginOtp] callables).
  emailOtp,

  /// Firebase Auth TOTP / authenticator MFA.
  authenticator,
}

extension SignInSecurityMethodX on SignInSecurityMethod {
  String get firestoreValue => name;

  String get settingsLabel => switch (this) {
        SignInSecurityMethod.none => 'Password only',
        SignInSecurityMethod.emailOtp => 'Email code',
        SignInSecurityMethod.authenticator => 'Authenticator app',
      };

  String get settingsSubtitle => switch (this) {
        SignInSecurityMethod.none =>
          'Sign in with email and password only',
        SignInSecurityMethod.emailOtp =>
          'After your password, enter a 6-digit code emailed to you',
        SignInSecurityMethod.authenticator =>
          'After your password, enter a code from your authenticator app',
      };

  /// True when this method requires a verified email before enable.
  bool get requiresVerifiedEmail =>
      this == SignInSecurityMethod.emailOtp ||
      this == SignInSecurityMethod.authenticator;
}

/// Parses Firestore / legacy fields into the active method.
SignInSecurityMethod resolveSignInSecurityMethod({
  String? stored,
  bool emailLoginOtpEnabled = false,
  bool hasAuthenticatorFactors = false,
  bool mfaEnrolledMarker = false,
}) {
  final raw = (stored ?? '').trim();
  if (raw == SignInSecurityMethod.emailOtp.name) {
    return SignInSecurityMethod.emailOtp;
  }
  if (raw == SignInSecurityMethod.authenticator.name) {
    return SignInSecurityMethod.authenticator;
  }
  if (raw == SignInSecurityMethod.none.name) {
    return SignInSecurityMethod.none;
  }
  // Legacy: TOTP enrolled (Auth factors or staff marker) wins over email OTP.
  if (hasAuthenticatorFactors || mfaEnrolledMarker) {
    return SignInSecurityMethod.authenticator;
  }
  if (emailLoginOtpEnabled) return SignInSecurityMethod.emailOtp;
  return SignInSecurityMethod.none;
}

SignInSecurityMethod? signInSecurityMethodFromName(String? raw) {
  final v = (raw ?? '').trim();
  for (final m in SignInSecurityMethod.values) {
    if (m.name == v) return m;
  }
  return null;
}
