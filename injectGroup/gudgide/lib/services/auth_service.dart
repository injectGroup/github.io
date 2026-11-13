import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';

/// Account create + email OTP used by onboarding (and Fake for widget tests).
abstract class AccountAuthClient {
  Future<void> registerWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
    required String fullLegalName,
  });

  Future<String?> sendRegistrationOtp(SessionState session);

  Future<bool> verifyRegistrationOtp({
    required SessionState session,
    required String code,
  });
}

/// Offline stand-in so onboarding widget tests skip Firebase.
class FakeAccountAuth implements AccountAuthClient {
  static const debugOtp = '123456';

  @override
  Future<void> registerWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
    required String fullLegalName,
  }) async {
    session.applyProfile(
      session.profile.copyWith(
        uid: 'fake-uid',
        email: email.trim(),
        fullLegalName: fullLegalName.trim(),
        emailVerified: false,
      ),
    );
  }

  @override
  Future<String?> sendRegistrationOtp(SessionState session) async {
    session.setPendingDebugOtp(debugOtp);
    return debugOtp;
  }

  @override
  Future<bool> verifyRegistrationOtp({
    required SessionState session,
    required String code,
  }) async {
    if (code.trim() != debugOtp) return false;
    session.patchProfile((p) => p.copyWith(emailVerified: true));
    session.setPendingDebugOtp(null);
    return true;
  }
}

/// Firebase Auth + registration OTP + profile persistence.
class AuthService implements AccountAuthClient {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _db = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  User? get currentUser => _auth.currentUser;

  /// Creates the Firebase Auth account and seeds `users/{uid}`.
  @override
  Future<void> registerWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
    required String fullLegalName,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw StateError('auth_create_failed');
    }
    await user.updateDisplayName(fullLegalName.trim());

    final profile = session.profile.copyWith(
      uid: user.uid,
      email: email.trim(),
      fullLegalName: fullLegalName.trim(),
      emailVerified: false,
    );
    session.applyProfile(profile);

    await _db.collection('users').doc(user.uid).set({
      ...profile.toFirestore(),
      'corridor': session.corridor.name,
      'pathway': session.pathway?.name,
      'readinessStage': session.readinessStage,
      'identityLevel': session.identityLevel,
      'roles': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Requests a confirmation number emailed to the user.
  ///
  /// When SMTP is not configured on Functions, the callable may return
  /// `debugCode` so onboarding can confirm the email.
  @override
  Future<String?> sendRegistrationOtp(SessionState session) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('not_signed_in');
    }
    try {
      final callable = _functions.httpsCallable('sendRegistrationOtp');
      final fullName = session.profile.fullLegalName.trim();
      final firstName = fullName.isEmpty
          ? ''
          : fullName.split(RegExp(r'\s+')).first;
      final result = await callable.call(<String, dynamic>{
        'email': session.profile.email,
        if (firstName.isNotEmpty) 'firstName': firstName,
        if (session.pathway != null) 'pathway': session.pathway!.name,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      final debugCode = data['debugCode'] as String?;
      session.setPendingDebugOtp(debugCode);
      return debugCode;
    } on FirebaseFunctionsException catch (e) {
      // Why: allow local Chrome MVP when Functions are not deployed yet.
      if (kDebugMode || e.code == 'unavailable' || e.code == 'not-found') {
        final code = _localOtpFallback();
        session.setPendingDebugOtp(code);
        return code;
      }
      rethrow;
    } catch (_) {
      if (kDebugMode) {
        final code = _localOtpFallback();
        session.setPendingDebugOtp(code);
        return code;
      }
      rethrow;
    }
  }

  String _localOtpFallback() {
    return (100000 + (DateTime.now().millisecondsSinceEpoch % 900000))
        .toString();
  }

  @override
  Future<bool> verifyRegistrationOtp({
    required SessionState session,
    required String code,
  }) async {
    final trimmed = code.trim();
    final user = _auth.currentUser;

    if (session.pendingDebugOtp != null && session.pendingDebugOtp == trimmed) {
      await _markEmailVerified(session, user?.uid);
      return true;
    }

    if (user == null) return false;

    try {
      final callable = _functions.httpsCallable('verifyRegistrationOtp');
      final result = await callable.call(<String, dynamic>{
        'code': trimmed,
        if (session.pathway != null) 'pathway': session.pathway!.name,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      final ok = data['verified'] == true;
      if (ok) {
        await _markEmailVerified(session, user.uid);
      }
      return ok;
    } on FirebaseFunctionsException catch (_) {
      if (session.pendingDebugOtp == trimmed) {
        await _markEmailVerified(session, user.uid);
        return true;
      }
      return false;
    }
  }

  Future<void> _markEmailVerified(SessionState session, String? uid) async {
    session.patchProfile((p) => p.copyWith(emailVerified: true));
    session.setPendingDebugOtp(null);
    if (uid != null) {
      await _db.collection('users').doc(uid).set({
        'emailVerified': true,
        'identityLevel': session.identityLevel,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  Future<void> persistProfile(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).set({
      ...session.profile.toFirestore(),
      'corridor': session.corridor.name,
      'pathway': session.pathway?.name,
      'readinessStage': session.readinessStage,
      'identityLevel': session.identityLevel,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _db.collection('identityVerification').doc(uid).set({
      'status': session.identityLevel >= 100 ? 'submitted' : 'in_progress',
      'corridor': session.corridor.name,
      'ukIdType': session.profile.ukIdType?.name,
      'hasUkIdImage': session.profile.ukIdImageUrl.isNotEmpty,
      'hasNinImage': session.profile.ninImageUrl.isNotEmpty,
      'hasPassportImage': session.profile.passportImageUrl.isNotEmpty,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> loadProfileInto(SessionState session) async {
    final user = _auth.currentUser;
    if (user == null) return;
    final snap = await _db.collection('users').doc(user.uid).get();
    if (!snap.exists || snap.data() == null) return;
    final data = snap.data()!;
    session.applyProfile(UserProfile.fromFirestore(data, uid: user.uid));
    final corridorName = data['corridor'] as String?;
    if (corridorName == 'uk') {
      session.updateGuide(corridor: Corridor.uk);
    } else if (corridorName == 'nigeria') {
      session.updateGuide(corridor: Corridor.nigeria);
    }
  }

  Future<void> signOut(SessionState session) async {
    await _auth.signOut();
    session.applyProfile(UserProfile());
    session.setRegistrationStep(RegistrationChatStep.idle);
  }
}
