import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/sign_in_security_method.dart';
import 'package:gudgide/services/admin_mfa_service.dart';

/// Orchestrates either/or Email OTP ↔ authenticator with fail-closed switches.
///
/// Authenticator Auth factors are **kept** when switching to Email OTP so the
/// user can return with a confirm (no new QR) when factors still exist.
class SignInSecurityService {
  SignInSecurityService({
    FirebaseAuth? auth,
    FirebaseFirestore? db,
    AdminMfaService? mfa,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = db ?? FirebaseFirestore.instance,
        _mfa = mfa ?? AdminMfaService();

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final AdminMfaService _mfa;

  SignInSecurityMethod activeMethod(SessionState session) {
    return resolveSignInSecurityMethod(
      stored: session.profile.signInSecurityMethod.name,
      emailLoginOtpEnabled: session.profile.emailLoginOtpEnabled,
    );
  }

  /// Reauthenticates with the account password (required before switch/enroll).
  ///
  /// Throws [AdminMfaChallengeException] when Auth MFA is enrolled — callers
  /// must complete the authenticator challenge, then continue.
  Future<void> reauthenticate(String password) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('not_signed_in');
    final email = (user.email ?? '').trim();
    if (email.isEmpty) throw StateError('missing_email');
    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    try {
      await user.reauthenticateWithCredential(credential);
    } on FirebaseAuthMultiFactorException catch (e) {
      // Why: enrolled authenticator blocks password-only reauth on switch.
      throw AdminMfaChallengeException(
        resolver: e.resolver,
        email: email.toLowerCase(),
        password: password,
      );
    }
  }

  /// Completes [reauthenticate] after [AdminMfaChallengeException].
  Future<void> completeReauthWithAuthenticator({
    required AdminMfaChallengeException challenge,
    required String oneTimePassword,
  }) async {
    await _mfa.resolveTotpSignIn(
      resolver: challenge.resolver,
      oneTimePassword: oneTimePassword,
    );
  }

  Future<bool> hasAuthenticatorEnrolled() => _mfa.hasEnrolledFactors();

  Future<AuthenticatorProfile> loadAuthenticatorProfile() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return const AuthenticatorProfile();
    final snap = await _db.collection('users').doc(uid).get();
    final data = snap.data();
    final raw = data?['authenticatorProfile'];
    if (raw is Map) {
      return AuthenticatorProfile.fromFirestore(
        Map<String, dynamic>.from(raw),
      );
    }
    return const AuthenticatorProfile();
  }

  Future<void> saveAuthenticatorProfile(AuthenticatorProfile profile) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('not_signed_in');
    await _db.collection('users').doc(uid).set({
      'authenticatorProfile': profile.toFirestore(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> persistMethod(
    SessionState session,
    SignInSecurityMethod method,
  ) async {
    if (!method.isChoosable) {
      method = SignInSecurityMethod.emailOtp;
    }
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) throw StateError('not_signed_in');
    session.setSignInSecurityMethod(method);
    await _db.collection('users').doc(uid).set({
      'signInSecurityMethod': method.firestoreValue,
      'emailLoginOtpEnabled': method == SignInSecurityMethod.emailOtp,
      // Why: completed switch clears any mid-flow marker.
      'signInSecurityPending': FieldValue.delete(),
      // Why: staff Email OTP trust must not survive a switch to authenticator.
      if (method != SignInSecurityMethod.emailOtp)
        'staffSecondStepOkUntil': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Loads an incomplete Settings switch, or null when none / expired.
  Future<SignInSecurityPending?> loadPendingSwitch() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return null;
    final snap = await _db.collection('users').doc(uid).get();
    final pending = SignInSecurityPending.fromFirestore(
      snap.data()?['signInSecurityPending'],
    );
    if (pending == null) return null;
    if (pending.isExpired || !pending.isChoosableTarget) {
      await clearPendingSwitch();
      return null;
    }
    return pending;
  }

  /// Marks a switch in progress without changing the active method.
  Future<void> startPendingSwitch({
    required SignInSecurityMethod from,
    required SignInSecurityMethod to,
  }) async {
    if (!from.isChoosable || !to.isChoosable || from == to) {
      throw StateError('invalid_security_switch');
    }
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw StateError('not_signed_in');
    final pending = SignInSecurityPending(
      from: from,
      to: to,
      startedAt: DateTime.now().toUtc(),
    );
    await _db.collection('users').doc(uid).set({
      'signInSecurityPending': pending.toFirestore(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> clearPendingSwitch() async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).set({
      'signInSecurityPending': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Starts authenticator enrollment after [reauthenticate].
  Future<AdminTotpEnrollmentDraft> beginAuthenticatorEnrollment({
    required String password,
  }) {
    return _mfa.beginTotpEnrollment(password: password);
  }

  /// Confirms new TOTP enrollment, saves labels, sets method to authenticator.
  Future<void> confirmAuthenticatorEnrollment({
    required SessionState session,
    required AdminTotpEnrollmentDraft draft,
    required String oneTimePassword,
    required String displayName,
    String description = '',
  }) async {
    await _mfa.confirmTotpEnrollment(
      draft: draft,
      oneTimePassword: oneTimePassword,
      displayName: displayName,
    );
    String factorUid = '';
    try {
      final factors = await _mfa.enrolledFactors();
      if (factors.isNotEmpty) factorUid = factors.first.uid;
    } catch (e) {
      debugPrint('sign_in_security_factor_uid_failed: $e');
    }
    await saveAuthenticatorProfile(
      AuthenticatorProfile(
        name: displayName,
        description: description,
        factorUid: factorUid,
      ),
    );
    await persistMethod(session, SignInSecurityMethod.authenticator);
  }

  /// Reactivates an already-enrolled authenticator (no new QR).
  Future<void> reactivateAuthenticator({
    required SessionState session,
    required String password,
  }) async {
    await reauthenticate(password);
    final enrolled = await hasAuthenticatorEnrolled();
    if (!enrolled) {
      throw StateError('authenticator_not_enrolled');
    }
    await persistMethod(session, SignInSecurityMethod.authenticator);
  }

  /// Enables Email OTP after the caller verified a fresh login code.
  ///
  /// Caller must already have completed password (+ authenticator if enrolled)
  /// reauth. Does **not** unenroll Auth TOTP — authenticator stays set up.
  Future<void> finalizeEmailOtpAfterVerifiedCode({
    required SessionState session,
  }) async {
    final previous = activeMethod(session);
    try {
      await persistMethod(session, SignInSecurityMethod.emailOtp);
    } catch (e) {
      debugPrint('sign_in_security_finalize_email_otp_failed: $e');
      session.setSignInSecurityMethod(previous);
      await persistMethod(session, previous);
      rethrow;
    }
  }
}
