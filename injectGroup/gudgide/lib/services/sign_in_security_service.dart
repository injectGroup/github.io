import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/sign_in_security_method.dart';
import 'package:gudgide/services/admin_mfa_service.dart';

/// Orchestrates either/or Email OTP ↔ authenticator with fail-closed switches.
///
/// UI collects password + enroll confirmation; this service persists method and
/// disables the previous factor only after the new one is confirmed.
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
  Future<void> reauthenticate(String password) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('not_signed_in');
    final email = (user.email ?? '').trim();
    if (email.isEmpty) throw StateError('missing_email');
    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    await user.reauthenticateWithCredential(credential);
  }

  Future<void> persistMethod(
    SessionState session,
    SignInSecurityMethod method,
  ) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) throw StateError('not_signed_in');
    session.setSignInSecurityMethod(method);
    await _db.collection('users').doc(uid).set({
      'signInSecurityMethod': method.firestoreValue,
      'emailLoginOtpEnabled': method == SignInSecurityMethod.emailOtp,
      // Why: staff Email OTP trust must not survive a switch to authenticator/none.
      if (method != SignInSecurityMethod.emailOtp)
        'staffSecondStepOkUntil': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Starts authenticator enrollment after [reauthenticate].
  Future<AdminTotpEnrollmentDraft> beginAuthenticatorEnrollment({
    required String password,
  }) {
    return _mfa.beginTotpEnrollment(password: password);
  }

  /// Confirms TOTP, then disables Email OTP and persists authenticator method.
  Future<void> confirmAuthenticatorEnrollment({
    required SessionState session,
    required AdminTotpEnrollmentDraft draft,
    required String oneTimePassword,
    String displayName = 'Authenticator',
  }) async {
    await _mfa.confirmTotpEnrollment(
      draft: draft,
      oneTimePassword: oneTimePassword,
      displayName: displayName,
    );
    await persistMethod(session, SignInSecurityMethod.authenticator);
  }

  /// Enables Email OTP when the caller already verified a fresh login code
  /// (UI flow: send → enter code → call this). Unenrolls TOTP after success.
  Future<void> finalizeEmailOtpAfterVerifiedCode({
    required SessionState session,
    required String password,
  }) async {
    await reauthenticate(password);
    final previous = activeMethod(session);
    try {
      await _unenrollAllTotpFactors();
      await persistMethod(session, SignInSecurityMethod.emailOtp);
    } catch (e) {
      debugPrint('sign_in_security_finalize_email_otp_failed: $e');
      session.setSignInSecurityMethod(previous);
      await persistMethod(session, previous);
      rethrow;
    }
  }

  /// Turns security off (password only) after password confirm + dialog.
  Future<void> disableExtraSecurity({
    required SessionState session,
    required String password,
  }) async {
    await reauthenticate(password);
    final previous = activeMethod(session);
    try {
      await _unenrollAllTotpFactors();
      await persistMethod(session, SignInSecurityMethod.none);
    } catch (e) {
      debugPrint('sign_in_security_disable_failed: $e');
      session.setSignInSecurityMethod(previous);
      await persistMethod(session, previous);
      rethrow;
    }
  }

  Future<void> _unenrollAllTotpFactors() async {
    final factors = await _mfa.enrolledFactors();
    for (final f in factors) {
      try {
        await _mfa.unenrollFactor(f);
      } catch (e) {
        debugPrint('sign_in_security_unenroll_failed: $e');
        rethrow;
      }
    }
  }
}
