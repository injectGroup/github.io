import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/services/admin_passkey_web.dart';

/// Thrown when email/password sign-in needs a second factor.
///
/// Why: Firebase surfaces MFA as [FirebaseAuthMultiFactorException]; wrapping
/// keeps onboarding / AuthService callers free of platform MFA types until they
/// call [AdminMfaService.resolveTotpSignIn].
class AdminMfaChallengeException implements Exception {
  AdminMfaChallengeException({
    required this.resolver,
    required this.email,
    this.password,
  });

  final MultiFactorResolver resolver;
  final String email;

  /// Password from the failed first-factor attempt — used only for backup-code
  /// redeem (Identity Toolkit must re-check password server-side).
  final String? password;

  bool get hasTotpHint =>
      resolver.hints.any((h) => h is TotpMultiFactorInfo);
}

/// Pending TOTP enrollment (QR + secret) before the user confirms a code.
class AdminTotpEnrollmentDraft {
  const AdminTotpEnrollmentDraft({
    required this.secret,
    required this.qrCodeUrl,
    required this.accountName,
  });

  final TotpSecret secret;
  final String qrCodeUrl;
  final String accountName;
}

/// One-time backup codes returned once from [AdminMfaService.issueBackupCodes].
class AdminMfaBackupCodesIssue {
  const AdminMfaBackupCodesIssue({
    required this.codes,
    required this.emailed,
    required this.remaining,
  });

  final List<String> codes;
  final bool emailed;
  final int remaining;

  String get copyBlock => codes.join('\n');
}

/// Sign-in 2FA + enrollment helpers for staff / superAdmin.
///
/// Firebase Auth MFA on Flutter exposes TOTP today. Passkeys are preferred in
/// UX via [openInOtpApp] (platform password manager) and optional WebAuthn
/// registration on web ([AdminPasskeyWeb]) stored as a preference — the Auth
/// second factor remains TOTP until Identity Platform passkey MFA lands in the
/// Flutter SDK.
class AdminMfaService {
  AdminMfaService({
    FirebaseAuth? auth,
    FirebaseFunctions? functions,
    AdminPasskeyWeb? passkeys,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _functions = functions ?? FirebaseFunctions.instance,
        _passkeys = passkeys ?? AdminPasskeyWeb.instance;

  final FirebaseAuth _auth;
  final FirebaseFunctions _functions;
  final AdminPasskeyWeb _passkeys;

  User get _requireUser {
    final user = _auth.currentUser;
    if (user == null) throw StateError('not_signed_in');
    return user;
  }

  /// True when the signed-in Auth user has at least one MFA factor enrolled.
  Future<bool> hasEnrolledFactors() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    final factors = await user.multiFactor.getEnrolledFactors();
    return factors.isNotEmpty;
  }

  Future<List<MultiFactorInfo>> enrolledFactors() async {
    final user = _auth.currentUser;
    if (user == null) return const [];
    return user.multiFactor.getEnrolledFactors();
  }

  /// Starts TOTP enrollment — show [AdminTotpEnrollmentDraft.qrCodeUrl] then
  /// call [confirmTotpEnrollment] with a 6-digit code.
  ///
  /// Why: Identity Toolkit rejects `mfaEnrollment:start` with HTTP 400 when the
  /// ID token is stale (`CREDENTIAL_TOO_OLD_LOGIN_AGAIN`) or Auth email is
  /// unverified. Firebase docs require password reauth before enrollment.
  Future<AdminTotpEnrollmentDraft> beginTotpEnrollment({
    String displayIssuer = 'gudgide',
    String? password,
  }) async {
    var user = _requireUser;
    try {
      await user.reload();
      user = _requireUser;
      if (!user.emailVerified) {
        throw FirebaseAuthException(
          code: 'unverified-email',
          message: describeEnrollmentFailure(
            FirebaseAuthException(code: 'unverified-email'),
          ),
        );
      }
      final email = (user.email ?? '').trim();
      final pass = password?.trim() ?? '';
      if (email.isEmpty || pass.isEmpty) {
        throw FirebaseAuthException(
          code: 'requires-recent-login',
          message: describeEnrollmentFailure(
            FirebaseAuthException(code: 'requires-recent-login'),
          ),
        );
      }
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: pass),
      );
      user = _requireUser;
      final session = await user.multiFactor.getSession();
      final secret = await TotpMultiFactorGenerator.generateSecret(session);
      final accountName = (user.email ?? user.uid).trim();
      final qr = await secret.generateQrCodeUrl(
        accountName: accountName,
        issuer: displayIssuer,
      );
      return AdminTotpEnrollmentDraft(
        secret: secret,
        qrCodeUrl: qr,
        accountName: accountName,
      );
    } on FirebaseAuthMultiFactorException {
      // Why: reauth after MFA is already enrolled needs the TOTP challenge —
      // enrollment UI should not appear in that state.
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw FirebaseAuthException(
        code: e.code,
        message: describeEnrollmentFailure(e),
      );
    }
  }

  /// Human-readable enrollment failure (Identity Toolkit 400s are opaque).
  static String describeEnrollmentFailure(Object error) {
    if (error is FirebaseAuthException) {
      final code = error.code.toLowerCase();
      final msg = (error.message ?? '').toLowerCase();
      if (code.contains('wrong-password') ||
          code.contains('invalid-credential') ||
          code.contains('invalid-login-credentials')) {
        return 'That password was incorrect. Try again.';
      }
      if (code.contains('unverified-email') ||
          msg.contains('unverified') && msg.contains('email')) {
        return 'Verify your email in Auth before adding an authenticator '
            '(Firebase MFA requires a verified email address).';
      }
      if (code.contains('requires-recent-login') ||
          code.contains('credential-too-old') ||
          msg.contains('credential_too_old') ||
          msg.contains('recent') && msg.contains('login')) {
        return 'Confirm your password again, then retry enrollment '
            '(Auth needs a fresh sign-in to add MFA).';
      }
      if (code.contains('unsupported') ||
          msg.contains('mfa') && msg.contains('disabled') ||
          msg.contains('second factor') && msg.contains('not enabled') ||
          msg.contains('operation is not allowed')) {
        return 'Authenticator MFA is not enabled on this Firebase project. '
            'An operator must enable TOTP under Authentication → Multi-factor.';
      }
      if (code.contains('invalid-verification') ||
          code.contains('invalid-code')) {
        return 'That authenticator code was wrong or expired. Try a fresh code.';
      }
      if (error.message != null && error.message!.trim().isNotEmpty) {
        return error.message!.trim();
      }
      return 'Could not start authenticator enrollment (${error.code}).';
    }
    final raw = '$error'.toLowerCase();
    if (raw.contains('mfaenrollment:start') ||
        raw.contains('credential_too_old') ||
        raw.contains('400')) {
      return 'Could not start MFA enrollment. Confirm your password '
          '(fresh reauth), then retry Add authenticator.';
    }
    return 'Enrollment failed: $error';
  }

  /// Opens the TOTP secret in the platform password manager (passkey-adjacent).
  Future<void> preferPasskeyManager(AdminTotpEnrollmentDraft draft) async {
    try {
      await draft.secret.openInOtpApp(draft.qrCodeUrl);
    } catch (e) {
      debugPrint('admin_mfa_open_otp_app_failed: $e');
      rethrow;
    }
  }

  Future<void> confirmTotpEnrollment({
    required AdminTotpEnrollmentDraft draft,
    required String oneTimePassword,
    String displayName = 'Authenticator',
  }) async {
    final user = _requireUser;
    final code = _normalizeOtp(oneTimePassword);
    if (code == null) {
      throw FirebaseAuthException(code: 'invalid-verification-code');
    }
    final assertion = await TotpMultiFactorGenerator.getAssertionForEnrollment(
      draft.secret,
      code,
    );
    await user.multiFactor.enroll(assertion, displayName: displayName);
    await syncEnrollmentMarker();
  }

  /// Registers a platform WebAuthn credential when available (web).
  ///
  /// Why: Flutter Firebase Auth has no passkey MFA API yet; we still collect a
  /// device credential id for UX preference and future Identity Platform wiring.
  Future<bool> enrollPlatformPasskeyPreference({
    required String userDisplayName,
    required String nickname,
    String? deviceLabel,
  }) async {
    final user = _requireUser;
    final ok = await _passkeys.register(
      userId: user.uid,
      userName: user.email ?? user.uid,
      displayName: userDisplayName,
    );
    if (ok && _passkeys.lastCredentialId != null) {
      await _functions.httpsCallable('recordStaffPasskeyPreference').call({
        'credentialId': _passkeys.lastCredentialId,
        'nickname': nickname,
        'platform': kIsWeb ? 'web' : defaultTargetPlatform.name,
        if (deviceLabel != null) 'deviceLabel': deviceLabel,
      });
    }
    return ok;
  }

  Future<void> unenrollFactor(MultiFactorInfo info) async {
    final user = _requireUser;
    await user.multiFactor.unenroll(multiFactorInfo: info);
    await syncEnrollmentMarker();
  }

  /// Completes MFA after [AdminMfaChallengeException] using a TOTP code.
  Future<UserCredential> resolveTotpSignIn({
    required MultiFactorResolver resolver,
    required String oneTimePassword,
  }) async {
    final code = _normalizeOtp(oneTimePassword);
    if (code == null) {
      throw FirebaseAuthException(code: 'invalid-verification-code');
    }
    MultiFactorInfo? hint;
    for (final h in resolver.hints) {
      if (h is TotpMultiFactorInfo) {
        hint = h;
        break;
      }
    }
    hint ??= resolver.hints.isEmpty ? null : resolver.hints.first;
    if (hint == null) {
      throw FirebaseAuthException(code: 'second-factor-not-available');
    }
    final assertion = await TotpMultiFactorGenerator.getAssertionForSignIn(
      hint.uid,
      code,
    );
    return resolver.resolveSignIn(assertion);
  }

  /// Stamps Firestore after real Auth enrollment (no soft session token).
  Future<void> syncEnrollmentMarker() async {
    try {
      await _functions.httpsCallable('syncStaffMfaEnrollment').call();
    } on FirebaseFunctionsException catch (e) {
      debugPrint('sync_staff_mfa_failed: ${e.code} ${e.message}');
    }
  }

  /// Issues a fresh set of one-time backup codes (hashes only server-side).
  ///
  /// Why: Firebase TOTP has no built-in recovery codes; staff need an in-app
  /// escape hatch when the authenticator is lost.
  Future<AdminMfaBackupCodesIssue> issueBackupCodes() async {
    final result =
        await _functions.httpsCallable('issueStaffMfaBackupCodes').call();
    final data = Map<String, dynamic>.from(result.data as Map);
    final raw = data['codes'];
    final codes = <String>[
      if (raw is List)
        for (final c in raw)
          if (c != null && '$c'.trim().isNotEmpty) '$c'.trim(),
    ];
    return AdminMfaBackupCodesIssue(
      codes: codes,
      emailed: data['emailed'] == true,
      remaining: (data['remaining'] as num?)?.toInt() ?? codes.length,
    );
  }

  /// Completes MFA challenge with a one-time backup code (custom token sign-in).
  Future<UserCredential> resolveBackupCodeSignIn({
    required String email,
    required String password,
    required String backupCode,
  }) async {
    final result =
        await _functions.httpsCallable('redeemStaffMfaBackupCode').call({
      'email': email.trim().toLowerCase(),
      'password': password,
      'code': backupCode,
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    final token = '${data['customToken'] ?? ''}'.trim();
    if (token.isEmpty) {
      throw FirebaseAuthException(code: 'invalid-verification-code');
    }
    return _auth.signInWithCustomToken(token);
  }

  static String? _normalizeOtp(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 6) return digits;
    final match = RegExp(r'\d{6}').firstMatch(raw);
    return match?.group(0);
  }
}
