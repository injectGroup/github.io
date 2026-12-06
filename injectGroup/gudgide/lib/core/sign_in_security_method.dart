/// Either/or extra sign-in step after password (customer + staff).
///
/// Why: Password-only is not offered — an extra step is required. Settings
/// exposes Email OTP **or** authenticator. Registration email verify stays
/// separate from this choice.
enum SignInSecurityMethod {
  /// Legacy / unset — treated as [emailOtp] for required security.
  none,

  /// 6-digit code emailed after password ([emailLoginOtp] callables).
  emailOtp,

  /// Firebase Auth TOTP / authenticator MFA.
  authenticator,
}

extension SignInSecurityMethodX on SignInSecurityMethod {
  String get firestoreValue => name;

  String get settingsLabel => switch (this) {
        SignInSecurityMethod.none => 'Email code',
        SignInSecurityMethod.emailOtp => 'Email code',
        SignInSecurityMethod.authenticator => 'Authenticator',
      };

  String get settingsSubtitle => switch (this) {
        SignInSecurityMethod.none =>
          'After your password, enter a 6-digit code emailed to you',
        SignInSecurityMethod.emailOtp =>
          'After your password, enter a 6-digit code emailed to you',
        SignInSecurityMethod.authenticator =>
          'After your password, enter a code from your authenticator',
      };

  /// True when this method requires a verified email before enable.
  bool get requiresVerifiedEmail =>
      this == SignInSecurityMethod.emailOtp ||
      this == SignInSecurityMethod.authenticator ||
      this == SignInSecurityMethod.none;

  /// Methods users may pick in Settings (password-only is not allowed).
  bool get isChoosable =>
      this == SignInSecurityMethod.emailOtp ||
      this == SignInSecurityMethod.authenticator;
}

/// Choosable methods for Settings pickers.
const kChoosableSignInSecurityMethods = <SignInSecurityMethod>[
  SignInSecurityMethod.emailOtp,
  SignInSecurityMethod.authenticator,
];

/// Parses Firestore / legacy fields into the active method.
///
/// Unset / legacy `none` resolves to [emailOtp] — extra security is required.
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
  // Explicit stored authenticator preference wins even if factors temporarily
  // missing; otherwise prefer enrolled authenticator over email OTP.
  if (raw != SignInSecurityMethod.none.name &&
      raw != SignInSecurityMethod.emailOtp.name &&
      raw.isNotEmpty) {
    // Unknown future values — fall through to legacy heuristics.
  }
  if (hasAuthenticatorFactors || mfaEnrolledMarker) {
    // Why: if they never stored a method but have TOTP, keep authenticator.
    if (raw.isEmpty || raw == SignInSecurityMethod.none.name) {
      return SignInSecurityMethod.authenticator;
    }
  }
  if (emailLoginOtpEnabled ||
      raw == SignInSecurityMethod.none.name ||
      raw.isEmpty) {
    return SignInSecurityMethod.emailOtp;
  }
  return SignInSecurityMethod.emailOtp;
}

SignInSecurityMethod? signInSecurityMethodFromName(String? raw) {
  final v = (raw ?? '').trim();
  for (final m in SignInSecurityMethod.values) {
    if (m.name == v) return m;
  }
  return null;
}

/// Incomplete Settings switch — active method must stay [from] until confirmed.
///
/// Why: writing Email OTP early let a refresh finish the switch without the
/// emailed code. Pending is the only mid-flow marker.
class SignInSecurityPending {
  const SignInSecurityPending({
    required this.from,
    required this.to,
    this.startedAt,
  });

  final SignInSecurityMethod from;
  final SignInSecurityMethod to;
  final DateTime? startedAt;

  /// Abandon incomplete switches older than this (user must start again).
  static const Duration ttl = Duration(hours: 24);

  bool get isExpired {
    final started = startedAt;
    if (started == null) return false;
    return DateTime.now().toUtc().difference(started.toUtc()) > ttl;
  }

  bool get isChoosableTarget => to.isChoosable && from.isChoosable && from != to;

  Map<String, Object?> toFirestore() => {
        'from': from.firestoreValue,
        'to': to.firestoreValue,
        'startedAtMs': (startedAt ?? DateTime.now().toUtc()).millisecondsSinceEpoch,
      };

  static SignInSecurityPending? fromFirestore(Object? raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final from = signInSecurityMethodFromName(map['from'] as String?);
    final to = signInSecurityMethodFromName(map['to'] as String?);
    if (from == null || to == null || !from.isChoosable || !to.isChoosable) {
      return null;
    }
    if (from == to) return null;
    DateTime? startedAt;
    final ms = map['startedAtMs'];
    if (ms is int) {
      startedAt = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
    } else if (ms is num) {
      startedAt = DateTime.fromMillisecondsSinceEpoch(ms.toInt(), isUtc: true);
    }
    return SignInSecurityPending(from: from, to: to, startedAt: startedAt);
  }
}

/// Saved authenticator label so users know which app/device holds their codes.
class AuthenticatorProfile {
  const AuthenticatorProfile({
    this.name = '',
    this.description = '',
    this.factorUid = '',
  });

  final String name;
  final String description;
  final String factorUid;

  bool get hasLabel => name.trim().isNotEmpty;

  Map<String, Object?> toFirestore() => {
        'name': name.trim(),
        'description': description.trim(),
        if (factorUid.trim().isNotEmpty) 'factorUid': factorUid.trim(),
      };

  factory AuthenticatorProfile.fromFirestore(Map<String, dynamic>? data) {
    if (data == null) return const AuthenticatorProfile();
    return AuthenticatorProfile(
      name: (data['name'] as String?)?.trim() ?? '',
      description: (data['description'] as String?)?.trim() ?? '',
      factorUid: (data['factorUid'] as String?)?.trim() ?? '',
    );
  }

  AuthenticatorProfile copyWith({
    String? name,
    String? description,
    String? factorUid,
  }) {
    return AuthenticatorProfile(
      name: name ?? this.name,
      description: description ?? this.description,
      factorUid: factorUid ?? this.factorUid,
    );
  }
}
