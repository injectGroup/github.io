import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/deletion_survey.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/sign_in_security_method.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/device_reminder_cleanup.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/services/remembered_account_store.dart';
import 'package:gudgide/services/reputation_scoring.dart';

/// Pull a 6-digit confirmation code from free-text (paste / spaces / punctuation).
///
/// Why: Functions reject anything that is not exactly `^\d{6}$`; users often
/// paste “123 456” or a sentence that contains the number.
String? normalizeRegistrationOtp(String raw) {
  final digits = raw.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 6) return digits;
  final match = RegExp(r'\d{6}').firstMatch(raw);
  return match?.group(0);
}

/// Maps a security-mail callable failure to the [FirebaseAuthException] codes
/// the screens already understand (see `describeAuthError`).
@visibleForTesting
FirebaseAuthException authErrorFromCallable(FirebaseFunctionsException e) {
  final code = switch (e.code) {
    'invalid-argument' => 'invalid-email',
    'resource-exhausted' => 'too-many-requests',
    'already-exists' => 'email-already-in-use',
    'failed-precondition' || 'unauthenticated' => 'requires-recent-login',
    'unavailable' || 'deadline-exceeded' => 'network-request-failed',
    _ => 'unknown',
  };
  return FirebaseAuthException(code: code, message: e.message);
}

/// Access-gate flags for a lean `users/{uid}` merge (no guide / identity).
@visibleForTesting
Map<String, Object?> accessGateFieldsForPersist(SessionState session) {
  final out = <String, Object?>{
    'locationGranted': session.locationGranted,
    'legalAgeConfirmed': session.legalAgeConfirmed,
    'vpnAttestedClear': session.vpnAttestedClear,
  };
  // Why: write-once-to-true — never merge false from a transient session.
  if (session.onboardingComplete) {
    out['onboardingComplete'] = true;
  }
  return out;
}

/// Guide / intake fields for a `users/{uid}` merge write.
///
/// Why keys are omitted (not written as null/`[]`): Firestore `set(..., merge:
/// true)` overwrites listed keys. An unhydrated session still has empty lists
/// and null scalars; writing those wipes stored nationalities/pathway. Absent
/// key => leave the stored value alone. Pass [includeEmptyGuideLists] only for
/// an intentional clear of list fields.
@visibleForTesting
Map<String, Object?> guideFieldsForPersist(
  SessionState session, {
  bool includeEmptyGuideLists = false,
}) {
  final out = <String, Object?>{
    'corridor': session.corridor.name,
  };
  final pathway = session.pathway?.name;
  if (pathway != null) out['pathway'] = pathway;
  final readiness = session.readinessStage;
  if (readiness != null && readiness.isNotEmpty) {
    out['readinessStage'] = readiness;
  }
  final helpFocus = session.citizenHelpFocus;
  if (helpFocus != null && helpFocus.isNotEmpty) {
    out['citizenHelpFocus'] = helpFocus;
  }
  final helpSecondary = session.citizenHelpSecondary;
  if (helpSecondary != null && helpSecondary.isNotEmpty) {
    out['citizenHelpSecondary'] = helpSecondary;
  }
  final entryStage = session.journeyEntryStageId;
  if (entryStage != null && entryStage.isNotEmpty) {
    out['journeyEntryStageId'] = entryStage;
  }
  if (session.nationalities.isNotEmpty || includeEmptyGuideLists) {
    out['nationalities'] = session.nationalities;
  }
  if (session.travelPassports.isNotEmpty || includeEmptyGuideLists) {
    out['travelPassportNationalities'] = session.travelPassports;
    // Why: mirror the primary travel passport for older readers / prompts.
    out['travelPassportNationality'] = session.travelPassportNationality;
    out['passportNationality'] = session.travelPassportNationality;
  } else if (session.travelPassportNationality != null) {
    out['travelPassportNationality'] = session.travelPassportNationality;
    out['passportNationality'] = session.travelPassportNationality;
  }
  final residence = session.currentResidenceCountry;
  if (residence != null && residence.isNotEmpty) {
    out['currentResidenceCountry'] = residence;
  }
  final destination = session.destinationCountry;
  if (destination != null && destination.isNotEmpty) {
    out['destinationCountry'] = destination;
  }
  final household = session.householdStatus?.name;
  if (household != null) out['householdStatus'] = household;
  final family = session.futureFamilySponsorship?.name;
  if (family != null) out['futureFamilySponsorship'] = family;
  final note = session.locationContextNote;
  if (note != null && note.isNotEmpty) {
    out['locationContextNote'] = note;
  }
  return out;
}

/// Account create + email OTP used by onboarding (and Fake for widget tests).
abstract class AccountAuthClient {
  Future<void> registerWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
    required String fullLegalName,
  });

  /// Signs in an existing account and loads `users/{uid}` into [session].
  Future<void> signInWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
  });

  Future<String?> sendRegistrationOtp(SessionState session);

  Future<bool> verifyRegistrationOtp({
    required SessionState session,
    required String code,
  });

  /// Emails a sign-in confirmation number when login email OTP is enabled.
  Future<String?> sendLoginOtp(SessionState session);

  /// Re-sends login OTP while still signed out (Auth MFA factors enrolled).
  ///
  /// Uses [SessionState.pendingLoginOtpPassword] + [beginEmailLoginOtpSignIn].
  Future<String?> resendPreAuthLoginOtp(SessionState session);

  /// Confirms the login email code and clears [SessionState.loginOtpPending].
  Future<bool> verifyLoginOtp({
    required SessionState session,
    required String code,
  });

  /// Removes a just-created, still-unconfirmed account so the user can sign up
  /// again with a corrected email. Refuses once the email is verified.
  Future<void> discardUnverifiedAccount(SessionState session);

  /// Emails a password-reset link. Returns normally for an unknown address so
  /// callers cannot learn whether an account exists; throws
  /// [FirebaseAuthException] for a malformed email, rate limiting, or network
  /// failure.
  Future<void> sendPasswordResetEmail(String email);

  /// Whether [email] already has an account, so onboarding can offer login
  /// instead of sign-up. Null means the check could not run (offline,
  /// throttled, not deployed); callers must then fall back to the
  /// register-then-sign-in path instead of guessing.
  Future<bool?> emailHasAccount(String email);

  /// Cold-start: if Auth already has a user, load profile and skip onboarding.
  Future<void> restoreSessionIfSignedIn(SessionState session);

  /// After a hung restore timeout: enter the shell when Auth still has a
  /// verified user so members are never stranded on the AI intro.
  Future<void> recoverShellAfterRestoreTimeout(SessionState session);
}

/// Offline stand-in so onboarding widget tests skip Firebase.
class FakeAccountAuth implements AccountAuthClient {
  static const debugOtp = '123456';

  /// email (lowercase) → password for simulated Auth.
  final Map<String, String> _passwords = {};

  /// email → whether the fake account is email-verified.
  final Map<String, bool> _emailVerified = {};

  /// email → whether Start exploring finished (not merely email verified).
  final Map<String, bool> _onboardingComplete = {};

  /// email → optional login email OTP preference.
  final Map<String, bool> _emailLoginOtpEnabled = {};

  /// email → persisted access-gate progress for incomplete resumes.
  final Map<String, ({bool location, bool age, bool vpn})> _accessGate = {};

  /// Pre-seed an existing account (for email-already-in-use tests).
  ///
  /// [onboardingComplete] defaults to [emailVerified] so returning-user tests
  /// still enter the shell. Pass `false` for Cynthia-class stuck accounts that
  /// verified email but never finished location / 18+ / VPN.
  void seedAccount({
    required String email,
    required String password,
    bool emailVerified = true,
    bool? onboardingComplete,
    bool emailLoginOtpEnabled = false,
    bool locationGranted = false,
    bool legalAgeConfirmed = false,
    bool vpnAttestedClear = false,
    String uid = 'fake-existing-uid',
  }) {
    final key = email.trim().toLowerCase();
    _passwords[key] = password;
    _emailVerified[key] = emailVerified;
    _uids[key] = uid;
    final finished = onboardingComplete ?? emailVerified;
    _onboardingComplete[key] = finished;
    _emailLoginOtpEnabled[key] = emailLoginOtpEnabled;
    _accessGate[key] = (
      location: finished || locationGranted,
      age: finished || legalAgeConfirmed,
      vpn: finished || vpnAttestedClear,
    );
  }

  final Map<String, String> _uids = {};

  @override
  Future<void> registerWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
    required String fullLegalName,
  }) async {
    final failure = nextRegisterFailureCode;
    if (failure != null) {
      nextRegisterFailureCode = null;
      throw FirebaseAuthException(code: failure);
    }
    final key = email.trim().toLowerCase();
    if (_passwords.containsKey(key)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    final uid = 'fake-uid-${_passwords.length + 1}';
    _passwords[key] = password;
    _emailVerified[key] = false;
    _onboardingComplete[key] = false;
    _accessGate[key] = (location: false, age: false, vpn: false);
    _uids[key] = uid;
    session.applyProfile(
      session.profile.copyWith(
        uid: uid,
        email: key,
        fullLegalName: fullLegalName.trim(),
        emailVerified: false,
      ),
    );
  }

  @override
  Future<void> signInWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    final stored = _passwords[key];
    if (stored == null) {
      throw FirebaseAuthException(code: 'user-not-found');
    }
    if (stored != password) {
      throw FirebaseAuthException(code: 'wrong-password');
    }
    final uid = _uids[key] ?? 'fake-uid';
    final verified = _emailVerified[key] ?? false;
    final loginOtpOn = _emailLoginOtpEnabled[key] == true;
    final existingName = session.profile.fullLegalName.trim();
    session.applyProfile(
      session.profile.copyWith(
        uid: uid,
        email: key,
        emailVerified: verified,
        emailLoginOtpEnabled: loginOtpOn,
        signInSecurityMethod: loginOtpOn
            ? SignInSecurityMethod.emailOtp
            : SignInSecurityMethod.none,
        fullLegalName: existingName.isNotEmpty ? existingName : 'Returning User',
      ),
    );
    // Why: mirrors AuthService.loadProfileInto — only finished intake enters
    // the shell; verified-but-stuck accounts resume the access gate.
    final finished = SessionState.shouldEnterShellFromProfile(
      storedOnboardingComplete: _onboardingComplete[key] == true,
    );
    if (finished && verified && loginOtpOn) {
      // Why: one notify with complete + pending — never paint the shell between.
      session.restoreCompletedOnboarding(holdLoginOtp: true);
      final gate = _accessGate[key];
      session.applyAccessGateFromProfile(
        locationGranted: gate?.location ?? true,
        legalAgeConfirmed: gate?.age ?? true,
        vpnAttestedClear: gate?.vpn ?? true,
      );
    } else if (finished) {
      session.restoreCompletedOnboarding();
    } else {
      final gate = _accessGate[key];
      session.applyAccessGateFromProfile(
        locationGranted: gate?.location ?? false,
        legalAgeConfirmed: gate?.age ?? false,
        vpnAttestedClear: gate?.vpn ?? false,
      );
    }
  }

  /// Emails that were sent a reset link (known accounts only, like Auth).
  final List<String> passwordResetsSentTo = [];

  /// When set, the next [sendPasswordResetEmail] throws this code once.
  String? nextPasswordResetFailureCode;

  /// When set, the next [registerWithEmailPassword] throws this code once.
  String? nextRegisterFailureCode;

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    final failure = nextPasswordResetFailureCode;
    if (failure != null) {
      nextPasswordResetFailureCode = null;
      throw FirebaseAuthException(code: failure);
    }
    final key = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(key)) {
      throw FirebaseAuthException(code: 'invalid-email');
    }
    // Why: unknown addresses return normally so tests can prove the UI never
    // reveals whether an account exists.
    if (_passwords.containsKey(key)) passwordResetsSentTo.add(key);
  }

  /// Set false to simulate the existence check being down or throttled.
  bool emailCheckAvailable = true;

  @override
  Future<bool?> emailHasAccount(String email) async {
    if (!emailCheckAvailable) return null;
    return _passwords.containsKey(email.trim().toLowerCase());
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
    final normalized = normalizeRegistrationOtp(code);
    if (normalized == null || normalized != debugOtp) return false;
    session.patchProfile((p) => p.copyWith(emailVerified: true));
    final email = session.profile.email.trim().toLowerCase();
    if (email.isNotEmpty) {
      _emailVerified[email] = true;
    }
    session.setPendingDebugOtp(null);
    return true;
  }

  @override
  Future<String?> sendLoginOtp(SessionState session) async {
    session.setPendingDebugOtp(debugOtp);
    return debugOtp;
  }

  @override
  Future<String?> resendPreAuthLoginOtp(SessionState session) async {
    session.setPendingDebugOtp(debugOtp);
    return debugOtp;
  }

  @override
  Future<bool> verifyLoginOtp({
    required SessionState session,
    required String code,
  }) async {
    final normalized = normalizeRegistrationOtp(code);
    if (normalized == null || normalized != debugOtp) return false;
    final email = session.profile.email.trim().toLowerCase();
    final restoreShell = _onboardingComplete[email] == true;
    session.clearLoginOtpChallenge(restoreShell: restoreShell);
    return true;
  }

  /// Persist login-OTP preference for Fake tests / offline Settings.
  Future<void> persistEmailLoginOtpPref(SessionState session) async {
    final key = session.profile.email.trim().toLowerCase();
    if (key.isEmpty) throw StateError('not_signed_in');
    _emailLoginOtpEnabled[key] = session.profile.emailLoginOtpEnabled;
  }

  @override
  Future<void> discardUnverifiedAccount(SessionState session) async {
    final key = session.profile.email.trim().toLowerCase();
    if (_emailVerified[key] == true) {
      throw StateError('account_already_verified');
    }
    _passwords.remove(key);
    _emailVerified.remove(key);
    _onboardingComplete.remove(key);
    _accessGate.remove(key);
    _uids.remove(key);
    session.setPendingDebugOtp(null);
    session.applyProfile(
      session.profile.copyWith(emailVerified: false)..uid = null,
    );
  }

  @override
  Future<void> restoreSessionIfSignedIn(SessionState session) async {
    // Why: widget tests and offline Fake have no persisted Auth session.
  }

  @override
  Future<void> recoverShellAfterRestoreTimeout(SessionState session) async {
    // Why: Fake never holds a hung Firebase session.
  }
}

/// Firebase Auth + registration OTP + profile persistence.
class AuthService implements AccountAuthClient {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    RememberedAccountStore? rememberedAccounts,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _db = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instance,
       _remembered = rememberedAccounts ?? RememberedAccountStore();

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final RememberedAccountStore _remembered;

  /// Why: callers construct `AuthService()` per call; the watch must be static
  /// so we do not stack duplicate `users/{uid}` listeners.
  static StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>?
      _userDocSub;
  static String? _watchingUid;
  static SessionState? _watchingSession;

  User? get currentUser => _auth.currentUser;

  /// Creates the Firebase Auth account and seeds `users/{uid}`.
  ///
  /// Why: once Auth holds the email + password, registration has effectively
  /// succeeded — display name, device hint, and Firestore seed are best-effort.
  /// Hard-failing those left an orphan Auth account the UI called a “failed
  /// signup”, and password recovery looked broken even though the account
  /// existed.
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
    // Why: brand-new uid on a shared device must not inherit prior AlarmKit /
    // calendar launches (sign-out cleanup can be skipped on some register paths).
    try {
      await clearDeviceReminderStateForAccountSwitch();
    } catch (e, st) {
      debugPrint('register_reminder_cleanup_failed: $e\n$st');
    }

    final profile = session.profile.copyWith(
      uid: user.uid,
      email: email.trim().toLowerCase(),
      fullLegalName: fullLegalName.trim(),
      emailVerified: false,
    );
    session.applyProfile(profile);

    try {
      await user.updateDisplayName(fullLegalName.trim());
    } catch (e, st) {
      debugPrint('register_display_name_failed: $e\n$st');
    }
    try {
      await _remembered.remember(
        email: profile.email,
        firstName: RememberedAccountStore.firstNameOf(profile.fullLegalName),
      );
    } catch (e, st) {
      debugPrint('register_remember_failed: $e\n$st');
    }
    try {
      await _db.collection('users').doc(user.uid).set({
        ...profile.toFirestore(),
        'email': profile.email,
        ..._guideFields(session),
        // Why: identityLevel is Functions-owned — seed 0 only; sync later.
        'identityLevel': 0,
        'onboardingComplete': false,
        'locationGranted': session.locationGranted,
        'legalAgeConfirmed': session.legalAgeConfirmed,
        'vpnAttestedClear': session.vpnAttestedClear,
        'roles': <String>[],
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e, st) {
      debugPrint('register_profile_seed_failed: $e\n$st');
    }
  }

  @override
  Future<void> signInWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
  }) async {
    late final UserCredential credential;
    try {
      credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthMultiFactorException catch (e) {
      // Why: if Email OTP is the active method, authenticator may still be
      // enrolled (kept on switch). Prefer the Email OTP custom-token path.
      final normalized = email.trim().toLowerCase();
      try {
        final begin = _functions.httpsCallable('beginEmailLoginOtpSignIn');
        final result = await begin.call(<String, dynamic>{
          'email': normalized,
          'password': password,
          'firstName': RememberedAccountStore.firstNameOf(
            session.profile.fullLegalName,
          ),
        });
        final data = Map<String, dynamic>.from(result.data as Map);
        session.applyProfile(
          session.profile.copyWith(
            email: normalized,
            // Why: Auth MFA enrollment already required a verified email.
            emailVerified: true,
            emailLoginOtpEnabled: true,
            signInSecurityMethod: SignInSecurityMethod.emailOtp,
          ),
        );
        session.pendingLoginOtpPassword = password;
        session.beginLoginOtpChallenge();
        final debug = data['debugCode']?.toString();
        if (debug != null && debug.isNotEmpty) {
          session.setPendingDebugOtp(debug);
        }
        return;
      } on FirebaseFunctionsException catch (fe) {
        debugPrint(
          'begin_email_login_otp_sign_in_failed: ${fe.code} ${fe.message}',
        );
        // Why: failed-precondition ⇒ active method is authenticator — use MFA.
        // Other failures (e.g. password REST mismatch) must not force the
        // authenticator UI when the member chose Email OTP in Settings.
        if (fe.code == 'failed-precondition') {
          throw AdminMfaChallengeException(
            resolver: e.resolver,
            email: normalized,
            password: password,
          );
        }
        throw StateError('email_login_otp_begin_failed:${fe.code}');
      }
    }
    final user = credential.user;
    if (user == null) {
      throw StateError('auth_sign_in_failed');
    }

    final onboardingName = session.profile.fullLegalName.trim();
    // Why: holdLoginOtpAfterPassword sets complete + loginOtpPending together so
    // AppShell never paints tabs between password success and the code step.
    await loadProfileInto(session, holdLoginOtpAfterPassword: true);

    // Why: Auth is source of truth for emailVerified; keep onboarding name if
    // Firestore profile has no legal name yet.
    final loadedName = session.profile.fullLegalName.trim();
    session.applyProfile(
      session.profile.copyWith(
        uid: user.uid,
        email: (user.email ?? email).trim().toLowerCase(),
        emailVerified: user.emailVerified || session.profile.emailVerified,
        fullLegalName: loadedName.isNotEmpty ? loadedName : onboardingName,
      ),
    );

    if (onboardingName.isNotEmpty && loadedName.isEmpty) {
      await user.updateDisplayName(onboardingName);
      await _db.collection('users').doc(user.uid).set({
        'fullLegalName': onboardingName,
        'corridor': session.corridor.name,
        'pathway': session.pathway?.name,
        'readinessStage': session.readinessStage,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    await _remembered.remember(
      email: session.profile.email,
      firstName: RememberedAccountStore.firstNameOf(
        session.profile.fullLegalName,
      ),
    );

    // Why: logging in during the 30-day grace period cancels deletion.
    if (session.isScheduledForDeletion) {
      await cancelAccountDeletion(session);
    }

    // Why: Email OTP method — belt-and-suspenders if load did not hold yet
    // (e.g. profile missing onboardingComplete until a later write). Cold-start
    // restore never passes holdLoginOtpAfterPassword.
    if (session.profile.wantsLoginEmailOtp &&
        session.profile.emailVerified &&
        session.onboardingComplete &&
        !session.loginOtpPending) {
      session.beginLoginOtpChallenge();
    }
  }

  /// Re-authenticate, then schedule soft-delete via Cloud Function.
  /// [survey] carries the exit reason and how the team should follow up.
  Future<Map<String, dynamic>> requestAccountDeletion({
    required SessionState session,
    required String password,
    DeletionSurvey? survey,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('not_signed_in');
    }
    final email = (user.email ?? session.profile.email).trim();
    if (email.isEmpty) {
      throw StateError('missing_email');
    }
    final credential = EmailAuthProvider.credential(
      email: email,
      password: password,
    );
    await user.reauthenticateWithCredential(credential);

    final callable = _functions.httpsCallable('requestAccountDeletion');
    final result = await callable.call(
      survey?.toCallablePayload() ?? <String, dynamic>{},
    );
    final data = Map<String, dynamic>.from(result.data as Map);
    session.accountStatus = 'scheduled_for_deletion';
    return data;
  }

  /// Clears a pending soft-delete (grace-period cancel).
  Future<bool> cancelAccountDeletion(SessionState session) async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      final callable = _functions.httpsCallable('cancelAccountDeletion');
      final result = await callable.call(<String, dynamic>{});
      final data = Map<String, dynamic>.from(result.data as Map);
      final cancelled = data['cancelled'] == true;
      if (cancelled) {
        session.accountStatus = null;
        session.deletionCancelledThisSession = true;
      }
      return cancelled;
    } on FirebaseFunctionsException catch (e) {
      debugPrint('cancel_account_deletion_failed: ${e.code} ${e.message}');
      return false;
    }
  }

  /// Requests a confirmation number emailed to the user.
  ///
  /// Debug builds may receive a `debugCode` (local Functions with
  /// OTP_RETURN_CODE=true). Release builds never accept or generate a code on
  /// the device: the email is the only proof of ownership.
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
      // Why: always send pathway (default other→diaspora) so Functions never
      // inherit a stale students value from an empty/omitted field alone.
      final result = await callable.call(<String, dynamic>{
        'email': session.profile.email,
        if (firstName.isNotEmpty) 'firstName': firstName,
        'pathway': session.pathway?.name ?? 'other',
        'corridor': session.corridor.name,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      final debugCode = kDebugMode ? data['debugCode'] as String? : null;
      session.setPendingDebugOtp(debugCode);
      return debugCode;
    } on FirebaseFunctionsException catch (e) {
      // Why: allow local Chrome MVP when Functions are not deployed yet.
      if (kDebugMode) {
        final code = _localOtpFallback();
        session.setPendingDebugOtp(code);
        return code;
      }
      // Why: the user can ask for a new code in the chat; never fall back to a
      // code made on the device, which would let anyone verify any email.
      if (e.code == 'unavailable' || e.code == 'not-found') {
        debugPrint('registration_otp_unavailable: ${e.code} ${e.message}');
        return null;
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
    // Why: avoid Functions invalid-argument 400 on spaced / pasted codes.
    final trimmed = normalizeRegistrationOtp(code);
    if (trimmed == null) return false;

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

  /// Requests a sign-in confirmation number (login email OTP preference).
  @override
  Future<String?> sendLoginOtp(SessionState session) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('not_signed_in');
    }
    try {
      final callable = _functions.httpsCallable('sendLoginOtp');
      final fullName = session.profile.fullLegalName.trim();
      final firstName = fullName.isEmpty
          ? ''
          : fullName.split(RegExp(r'\s+')).first;
      final result = await callable.call(<String, dynamic>{
        'email': session.profile.email,
        if (firstName.isNotEmpty) 'firstName': firstName,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      final debugCode = kDebugMode ? data['debugCode'] as String? : null;
      session.setPendingDebugOtp(debugCode);
      return debugCode;
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        final code = _localOtpFallback();
        session.setPendingDebugOtp(code);
        return code;
      }
      if (e.code == 'unavailable' || e.code == 'not-found') {
        debugPrint('login_otp_unavailable: ${e.code} ${e.message}');
        return null;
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

  /// Pre-auth resend when MFA factors block password sign-in (no Auth session).
  @override
  Future<String?> resendPreAuthLoginOtp(SessionState session) async {
    final password = session.pendingLoginOtpPassword;
    final email = session.profile.email.trim().toLowerCase();
    if (password == null || password.isEmpty || email.isEmpty) {
      throw StateError('preauth_login_otp_unavailable');
    }
    try {
      final begin = _functions.httpsCallable('beginEmailLoginOtpSignIn');
      final result = await begin.call(<String, dynamic>{
        'email': email,
        'password': password,
        'firstName': RememberedAccountStore.firstNameOf(
          session.profile.fullLegalName,
        ),
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      final debug = data['debugCode']?.toString();
      if (debug != null && debug.isNotEmpty) {
        session.setPendingDebugOtp(debug);
        return debug;
      }
      session.setPendingDebugOtp(null);
      return null;
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        'resend_preauth_login_otp_failed: ${e.code} ${e.message}',
      );
      rethrow;
    }
  }

  @override
  Future<bool> verifyLoginOtp({
    required SessionState session,
    required String code,
  }) async {
    final trimmed = normalizeRegistrationOtp(code);
    if (trimmed == null) return false;

    // Why: beginLoginOtpChallenge only runs when onboarding was already
    // complete, so a matched code always restores the shell.
    void accept() => session.clearLoginOtpChallenge(restoreShell: true);

    // Why: Auth MFA may still be enrolled while Email OTP is active — complete
    // via custom token using the password held only for this pending challenge.
    final pendingPassword = session.pendingLoginOtpPassword;
    if (pendingPassword != null && pendingPassword.isNotEmpty) {
      try {
        final callable =
            _functions.httpsCallable('completeEmailLoginOtpSignIn');
        final result = await callable.call(<String, dynamic>{
          'email': session.profile.email.trim().toLowerCase(),
          'password': pendingPassword,
          'code': trimmed,
        });
        final data = Map<String, dynamic>.from(result.data as Map);
        final token = '${data['customToken'] ?? ''}'.trim();
        if (token.isEmpty) return false;
        await _auth.signInWithCustomToken(token);
        await loadProfileInto(session);
        accept();
        return true;
      } on FirebaseFunctionsException catch (e) {
        debugPrint(
          'complete_email_login_otp_sign_in_failed: ${e.code} ${e.message}',
        );
        return false;
      }
    }

    if (session.pendingDebugOtp != null && session.pendingDebugOtp == trimmed) {
      accept();
      return true;
    }

    final user = _auth.currentUser;
    if (user == null) return false;

    try {
      final callable = _functions.httpsCallable('verifyLoginOtp');
      final result = await callable.call(<String, dynamic>{'code': trimmed});
      final data = Map<String, dynamic>.from(result.data as Map);
      final ok = data['verified'] == true;
      if (ok) accept();
      return ok;
    } on FirebaseFunctionsException catch (_) {
      if (session.pendingDebugOtp == trimmed) {
        accept();
        return true;
      }
      return false;
    }
  }

  /// Saves [UserProfile.emailLoginOtpEnabled] without rewriting identity fields.
  Future<void> persistEmailLoginOtpPref(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('not_signed_in');
    }
    await _db.collection('users').doc(uid).set({
      'emailLoginOtpEnabled': session.profile.emailLoginOtpEnabled,
      'signInSecurityMethod': session.profile.signInSecurityMethod.name,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> discardUnverifiedAccount(SessionState session) async {
    final user = _auth.currentUser;
    if (user == null) return;
    if (user.emailVerified || session.profile.emailVerified) {
      throw StateError('account_already_verified');
    }
    // Why: Firestore rules block client deletes of users/{uid}, so scrub the
    // typo'd email and name before the Auth user (the only key to it) goes.
    try {
      await _db.collection('users').doc(user.uid).set({
        'email': '',
        'fullLegalName': '',
        'emailVerified': false,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e, st) {
      debugPrint('discard_unverified_scrub_failed: $e\n$st');
    }
    // Why: a just-registered account is a recent login, so delete() needs no
    // re-authentication; any other failure should surface to the caller.
    await user.delete();
    await _remembered.forget();
    session.setPendingDebugOtp(null);
    session.applyProfile(
      session.profile.copyWith(emailVerified: false)..uid = null,
    );
  }

  Future<void> _markEmailVerified(SessionState session, String? uid) async {
    session.patchProfile((p) => p.copyWith(emailVerified: true));
    session.setPendingDebugOtp(null);
    if (uid != null) {
      await _db.collection('users').doc(uid).set({
        'emailVerified': true,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      // Why: verification bumps readiness — server recomputes identityLevel.
      await persistIdentityLevelForChat(session);
    }
  }

  /// Corridor / pathway / explicit nationality & household for users/{uid}.
  ///
  /// Delegates to [guideFieldsForPersist] — omit null/empty unloaded values.
  Map<String, Object?> _guideFields(
    SessionState session, {
    bool includeEmptyGuideLists = false,
  }) =>
      guideFieldsForPersist(
        session,
        includeEmptyGuideLists: includeEmptyGuideLists,
      );

  /// Saves the profile to `users/{uid}`.
  ///
  /// [stampFields] are [ProfileField] keys the user just confirmed: each gets a
  /// server `confirmedAt` + incremented `changeCount` in the SAME write as the
  /// value, which is what `firestore.rules` checks for lock / once-only /
  /// cooldown. Only pass fields whose value actually changed.
  Future<void> persistProfile(
    SessionState session, {
    Iterable<String> stampFields = const [],
  }) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    // Why: Silver themes + Sovereign listing are client-persisted fields;
    // clamp here so a Member cannot keep unlocks after a rules/UI miss
    // (server reputation.tier remains Functions-owned).
    final tier = session.profile.reputation.tier;
    final accent = normalizeProfileAccent(
      tier: tier,
      accent: session.profile.profileAccent,
    );
    final listing = normalizeMentorshipListingActive(
      tier: tier,
      active: session.profile.mentorshipListingActive,
    );
    if (accent != session.profile.profileAccent ||
        listing != session.profile.mentorshipListingActive) {
      session.patchProfile(
        (cur) => cur.copyWith(
          profileAccent: accent,
          mentorshipListingActive: listing,
        ),
      );
    }
    final stamps = stampFields.toSet();
    await _db.collection('users').doc(uid).set({
      ...session.profile.toFirestore(),
      // Why: restore-timeout can mark the shell complete before guide hydrate.
      // Merging empty nationalities/null pathway would wipe stored fields.
      if (session.guideHydrated) ..._guideFields(session),
      // Why: identityLevel is Functions-owned — never client-merge it here.
      // Why: write-once-to-true. Never merge `onboardingComplete: false` from a
      // transient session state (Email OTP used to flip it off in memory and a
      // later persist could erase durable completion on the user doc).
      if (session.onboardingComplete) 'onboardingComplete': true,
      // Why: stuck login→register accounts must resume location / 18+ / VPN on
      // the next sign-in; without these flags email+pathway looked "done".
      'locationGranted': session.locationGranted,
      'legalAgeConfirmed': session.legalAgeConfirmed,
      'vpnAttestedClear': session.vpnAttestedClear,
      'updatedAt': FieldValue.serverTimestamp(),
      if (stamps.isNotEmpty)
        'fieldMeta': {
          for (final field in stamps)
            field: {
              'confirmedAt': FieldValue.serverTimestamp(),
              'changeCount': FieldValue.increment(1),
            },
        },
    }, SetOptions(merge: true));
    if (stamps.isNotEmpty) _recordStampsLocally(session, stamps);

    await _db.collection('identityVerification').doc(uid).set({
      'status': session.identityLevel >= 100 ? 'submitted' : 'in_progress',
      'corridor': session.corridor.name,
      'ukIdType': session.profile.ukIdType?.name,
      'hasUkIdImage': session.profile.ukIdImageUrl.isNotEmpty,
      'hasNinImage': session.profile.ninImageUrl.isNotEmpty,
      'hasPassportImage': session.profile.passportImageUrl.isNotEmpty,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    // Why: profile fields changed — ask Functions to recompute identityLevel.
    unawaited(persistIdentityLevelForChat(session));
  }

  /// Ask Functions to recompute and store `users/{uid}.identityLevel`.
  ///
  /// Why: identityLevel is Functions-owned. A direct client write would be
  /// rejected by rules and would also let a forged client unlock Lounge.
  Future<void> persistIdentityLevelForChat(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    try {
      final callable = _functions.httpsCallable('syncIdentityLevel');
      final result = await callable.call(<String, dynamic>{});
      final data = Map<String, dynamic>.from(result.data as Map);
      final level = (data['identityLevel'] as num?)?.toInt();
      if (level != null) {
        session.setIdentityLevel(level.clamp(0, 100));
      }
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        'sync_identity_level_failed: ${e.code} ${e.message}',
      );
      rethrow;
    }
  }

  /// Access-gate checkpoint only — never touches guide / identity / contact.
  ///
  /// Why: onboarding used full [persistProfile] after location / 18+ / VPN,
  /// which could merge unhydrated guide empties or hit protected-field rules.
  Future<void> persistAccessGateFlags(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).set({
      ...accessGateFieldsForPersist(session),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Coach-tour completion flag only.
  Future<void> persistShellTourComplete(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).set({
      'shellTourComplete': true,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Discover saved-listing ids only.
  Future<void> persistSavedListingIds(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).set({
      'savedListingIds': session.profile.savedListingIds,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Journey / reputation honour-badge shelf only.
  Future<void> persistPinnedBadgeIds(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).set({
      'pinnedBadgeIds': session.profile.pinnedBadgeIds.take(24).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Saves only notification preference fields on `users/{uid}`.
  ///
  /// Why: Settings toggles used full [persistProfile], which also rewrites
  /// identity / contact fields and identityVerification. A rules denial on any
  /// of those snapped the switch back even when the preference itself was fine.
  /// A narrow merge avoids that and keeps the live user-doc watch from racing
  /// unrelated profile stamps into a failed save.
  Future<void> persistNotificationPrefs(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('not_signed_in');
    }
    final profile = session.profile;
    _holdNotificationPrefs(session);
    try {
      await _db.collection('users').doc(uid).set({
        'notificationsEnabled': profile.notificationsEnabled,
        'emailNotificationsEnabled': profile.emailNotificationsEnabled,
        'notificationVibrationEnabled': profile.notificationVibrationEnabled,
        'messageNotificationSoundId': profile.messageNotificationSoundId,
        'systemNotificationSoundId': profile.systemNotificationSoundId,
        'alarmNotificationSoundId': profile.alarmNotificationSoundId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      _clearNotificationPrefsHold();
      rethrow;
    }
  }

  /// Saves [UserProfile.aiAppAgencyEnabled] without rewriting identity fields.
  Future<void> persistAiAppAgency(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('not_signed_in');
    }
    _holdAiAppAgency(session);
    try {
      await _db.collection('users').doc(uid).set({
        'aiAppAgencyEnabled': session.profile.aiAppAgencyEnabled,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      _clearAiAppAgencyHold();
      rethrow;
    }
  }

  /// Brief window where live user-doc snapshots must not overwrite in-flight
  /// Settings notification choices (optimistic UI vs delayed snapshot apply).
  static DateTime? _notificationPrefsHoldUntil;
  static SessionState? _notificationPrefsHoldSession;
  static bool? _heldNotificationsEnabled;
  static bool? _heldEmailNotificationsEnabled;
  static bool? _heldNotificationVibrationEnabled;
  static String? _heldMessageNotificationSoundId;
  static String? _heldSystemNotificationSoundId;
  static String? _heldAlarmNotificationSoundId;

  static DateTime? _aiAppAgencyHoldUntil;
  static SessionState? _aiAppAgencyHoldSession;
  static bool? _heldAiAppAgencyEnabled;

  void _holdNotificationPrefs(SessionState session) {
    _notificationPrefsHoldSession = session;
    _notificationPrefsHoldUntil =
        DateTime.now().add(const Duration(seconds: 3));
    _heldNotificationsEnabled = session.profile.notificationsEnabled;
    _heldEmailNotificationsEnabled = session.profile.emailNotificationsEnabled;
    _heldNotificationVibrationEnabled =
        session.profile.notificationVibrationEnabled;
    _heldMessageNotificationSoundId =
        session.profile.messageNotificationSoundId;
    _heldSystemNotificationSoundId =
        session.profile.systemNotificationSoundId;
    _heldAlarmNotificationSoundId = session.profile.alarmNotificationSoundId;
  }

  void _clearNotificationPrefsHold() {
    _notificationPrefsHoldUntil = null;
    _notificationPrefsHoldSession = null;
    _heldNotificationsEnabled = null;
    _heldEmailNotificationsEnabled = null;
    _heldNotificationVibrationEnabled = null;
    _heldMessageNotificationSoundId = null;
    _heldSystemNotificationSoundId = null;
    _heldAlarmNotificationSoundId = null;
  }

  void _holdAiAppAgency(SessionState session) {
    _aiAppAgencyHoldSession = session;
    _aiAppAgencyHoldUntil = DateTime.now().add(const Duration(seconds: 3));
    _heldAiAppAgencyEnabled = session.profile.aiAppAgencyEnabled;
  }

  void _clearAiAppAgencyHold() {
    _aiAppAgencyHoldUntil = null;
    _aiAppAgencyHoldSession = null;
    _heldAiAppAgencyEnabled = null;
  }

  UserProfile _mergeHeldAiAppAgency(SessionState session, UserProfile loaded) {
    final until = _aiAppAgencyHoldUntil;
    if (until == null || DateTime.now().isAfter(until)) {
      _clearAiAppAgencyHold();
      return loaded;
    }
    if (!identical(_aiAppAgencyHoldSession, session)) return loaded;
    return loaded.copyWith(
      aiAppAgencyEnabled:
          _heldAiAppAgencyEnabled ?? loaded.aiAppAgencyEnabled,
    );
  }

  UserProfile _mergeHeldNotificationPrefs(
    SessionState session,
    UserProfile loaded,
  ) {
    final until = _notificationPrefsHoldUntil;
    if (until == null || DateTime.now().isAfter(until)) {
      _clearNotificationPrefsHold();
      return loaded;
    }
    if (!identical(_notificationPrefsHoldSession, session)) return loaded;
    return loaded.copyWith(
      notificationsEnabled:
          _heldNotificationsEnabled ?? loaded.notificationsEnabled,
      emailNotificationsEnabled:
          _heldEmailNotificationsEnabled ?? loaded.emailNotificationsEnabled,
      notificationVibrationEnabled: _heldNotificationVibrationEnabled ??
          loaded.notificationVibrationEnabled,
      messageNotificationSoundId:
          _heldMessageNotificationSoundId ?? loaded.messageNotificationSoundId,
      systemNotificationSoundId:
          _heldSystemNotificationSoundId ?? loaded.systemNotificationSoundId,
      alarmNotificationSoundId:
          _heldAlarmNotificationSoundId ?? loaded.alarmNotificationSoundId,
    );
  }

  /// Mirrors the server stamp so lock / cooldown UI reacts without a reload.
  void _recordStampsLocally(SessionState session, Set<String> fields) {
    final now = DateTime.now();
    session.patchProfile((cur) {
      final next = Map<String, FieldMeta>.of(cur.fieldMeta);
      for (final field in fields) {
        final prior = cur.metaFor(field);
        next[field] = FieldMeta(
          confirmedAt: now,
          changeCount: prior.changeCount + 1,
        );
      }
      return cur.copyWith(fieldMeta: next);
    });
  }

  /// Re-checks the signed-in user's password (needed before email / password
  /// changes). Throws [FirebaseAuthException] with Firebase's code on failure.
  /// Throws [AdminMfaChallengeException] when MFA is required after password.
  Future<User> reauthenticate({
    required SessionState session,
    required String password,
  }) async {
    final user = _auth.currentUser;
    if (user == null) throw StateError('not_signed_in');
    final email = (user.email ?? session.profile.email).trim();
    if (email.isEmpty) throw StateError('missing_email');
    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );
    } on FirebaseAuthMultiFactorException catch (e) {
      throw AdminMfaChallengeException(
        resolver: e.resolver,
        email: email.toLowerCase(),
        password: password,
      );
    }
    return user;
  }

  /// Finishes sign-in after [AdminMfaChallengeException] with a TOTP code.
  Future<void> completeMfaSignIn({
    required SessionState session,
    required AdminMfaChallengeException challenge,
    required String oneTimePassword,
    AdminMfaService? mfa,
  }) async {
    final service = mfa ?? AdminMfaService();
    final credential = await service.resolveTotpSignIn(
      resolver: challenge.resolver,
      oneTimePassword: oneTimePassword,
    );
    await _finishMfaSession(
      session: session,
      user: credential.user,
      emailFallback: challenge.email,
    );
  }

  /// Finishes MFA challenge using a one-time backup recovery code.
  Future<void> completeMfaWithBackupCode({
    required SessionState session,
    required AdminMfaChallengeException challenge,
    required String backupCode,
    String? password,
    AdminMfaService? mfa,
  }) async {
    final pass = (password ?? challenge.password ?? '').trim();
    if (pass.isEmpty) {
      throw FirebaseAuthException(code: 'requires-recent-login');
    }
    final service = mfa ?? AdminMfaService();
    final credential = await service.resolveBackupCodeSignIn(
      email: challenge.email,
      password: pass,
      backupCode: backupCode,
    );
    await _finishMfaSession(
      session: session,
      user: credential.user,
      emailFallback: challenge.email,
    );
  }

  Future<void> _finishMfaSession({
    required SessionState session,
    required User? user,
    required String emailFallback,
  }) async {
    if (user == null) throw StateError('auth_mfa_sign_in_failed');
    await loadProfileInto(session);
    session.applyProfile(
      session.profile.copyWith(
        uid: user.uid,
        email: (user.email ?? emailFallback).trim().toLowerCase(),
        emailVerified: user.emailVerified || session.profile.emailVerified,
      ),
    );
    await _remembered.remember(
      email: session.profile.email,
      firstName: RememberedAccountStore.firstNameOf(
        session.profile.fullLegalName,
      ),
    );
    if (session.isScheduledForDeletion) {
      await cancelAccountDeletion(session);
    }
  }

  /// Sends a verification link to [newEmail]; Firebase switches the sign-in
  /// email only after the link is opened. Call [syncEmailFromAuth] afterwards.
  Future<void> requestEmailChange({
    required SessionState session,
    required String newEmail,
    required String password,
  }) async {
    final decision = ProfileChangePolicy.evaluate(
      ProfileField.email,
      session.profile,
    );
    if (!decision.allowed) {
      throw StateError('email_change_cooldown');
    }
    final user = await reauthenticate(session: session, password: password);
    // Why: the server requires a recent `auth_time`, and the cached ID token
    // predates the re-authentication above until it is force-refreshed.
    await user.getIdToken(true);
    try {
      await _functions.httpsCallable('sendEmailChangeVerification').call(
        <String, dynamic>{'newEmail': newEmail.trim().toLowerCase()},
      );
    } on FirebaseFunctionsException catch (e) {
      throw authErrorFromCallable(e);
    }
  }

  /// Replaces the password after re-authentication.
  Future<void> changePassword({
    required SessionState session,
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = await reauthenticate(
      session: session,
      password: currentPassword,
    );
    await user.updatePassword(newPassword);
  }

  Future<void> sendPasswordReset(String email) => sendPasswordResetEmail(email);

  /// Pulls the verified sign-in email from Firebase Auth into the profile.
  ///
  /// Why: after the user opens the verification link Auth has the new email but
  /// Firestore / the session still show the old one. Returns true when updated.
  Future<bool> syncEmailFromAuth(SessionState session) async {
    final user = _auth.currentUser;
    if (user == null) return false;
    try {
      await user.reload();
    } on FirebaseAuthException catch (e) {
      debugPrint('sync_email_reload_failed: ${e.code}');
      return false;
    }
    final fresh = _auth.currentUser;
    final authEmail = (fresh?.email ?? '').trim().toLowerCase();
    if (fresh == null || authEmail.isEmpty) return false;
    if (authEmail == session.profile.email.trim().toLowerCase()) return false;
    session.patchProfile(
      (cur) => cur.copyWith(email: authEmail, emailVerified: fresh.emailVerified),
    );
    await _db.collection('users').doc(fresh.uid).set({
      'email': authEmail,
      'emailVerified': fresh.emailVerified,
      'updatedAt': FieldValue.serverTimestamp(),
      'fieldMeta': {
        ProfileField.email: {
          'confirmedAt': FieldValue.serverTimestamp(),
          'changeCount': FieldValue.increment(1),
        },
      },
    }, SetOptions(merge: true));
    _recordStampsLocally(session, {ProfileField.email});
    await _remembered.remember(
      email: authEmail,
      firstName: RememberedAccountStore.firstNameOf(session.profile.fullLegalName),
    );
    return true;
  }

  Future<void> loadProfileInto(
    SessionState session, {
    bool holdLoginOtpAfterPassword = false,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      _stopWatchingUserDoc();
      return;
    }
    final snap = await _db.collection('users').doc(user.uid).get();
    if (!snap.exists || snap.data() == null) {
      // Why: Auth user exists but profile doc missing — still skip onboarding;
      // Profile menu collects remaining identity.
      session.applyProfile(
        session.profile.copyWith(
          uid: user.uid,
          email: (user.email ?? session.profile.email).trim().toLowerCase(),
          emailVerified: user.emailVerified || session.profile.emailVerified,
          fullLegalName: session.profile.fullLegalName.isNotEmpty
              ? session.profile.fullLegalName
              : (user.displayName ?? ''),
        ),
      );
      _startWatchingUserDoc(session, user.uid);
      return;
    }
    await _applyUserDoc(
      session,
      user: user,
      data: snap.data()!,
      heavySideEffects: true,
      holdLoginOtpAfterPassword: holdLoginOtpAfterPassword,
    );
    _startWatchingUserDoc(session, user.uid);
  }

  /// Applies a `users/{uid}` document into [session].
  ///
  /// [heavySideEffects] runs email sync, admin access refresh, and journey
  /// seed — used on cold load / pull-to-refresh, not on every live snapshot.
  ///
  /// [holdLoginOtpAfterPassword] is only for password sign-in — cold restore
  /// must stay false so trusted sessions enter the shell without Email OTP.
  Future<void> _applyUserDoc(
    SessionState session, {
    required User user,
    required Map<String, dynamic> data,
    required bool heavySideEffects,
    bool holdLoginOtpAfterPassword = false,
  }) async {
    final previousPhotoUrl = session.profile.profilePhotoUrl.trim();
    session.accountStatus = data['accountStatus'] as String?;
    session.applyModerationState(
      strikes: (data['banStrikes'] as num?)?.toInt() ?? 0,
      banned: data['banned'] == true,
    );
    var loaded = UserProfile.fromFirestore(data, uid: user.uid);
    // Why: strip legacy local:// preview tokens so chat/Profile never keep
    // a URL that NetworkImage cannot render after restart.
    if (!_isHttpPhotoUrl(loaded.profilePhotoUrl) &&
        loaded.profilePhotoUrl.trim().isNotEmpty) {
      loaded = loaded.copyWith(profilePhotoUrl: '');
    }
    // Why: a delayed snapshot from before Settings saved must not snap the
    // notification switches / sound picks back while the narrow write is live.
    loaded = _mergeHeldNotificationPrefs(session, loaded);
    loaded = _mergeHeldAiAppAgency(session, loaded);
    session.applyProfile(loaded);
    // Why: Auth is source of truth for emailVerified after restore.
    if (user.emailVerified && !session.profile.emailVerified) {
      session.applyProfile(
        session.profile.copyWith(emailVerified: true),
      );
    }
    if (heavySideEffects) {
      try {
        // Why: a verified email change happens outside the app (link in inbox).
        await syncEmailFromAuth(session);
      } catch (e) {
        debugPrint('sync_email_on_load_failed: $e');
      }
    }
    final nextPhotoUrl = session.profile.profilePhotoUrl.trim();
    final photoChanged = previousPhotoUrl != nextPhotoUrl;
    if (photoChanged) {
      // Why: drop bytes tied to the old URL so NetworkImage / MemoryImage match.
      session.setProfilePhotoBytes(null);
      PublicProfileService.invalidate(user.uid);
    }
    await _hydrateProfilePhotoBytes(session, force: photoChanged);
    final corridorName = data['corridor'] as String?;
    Corridor? corridor;
    if (corridorName == 'uk') {
      corridor = Corridor.uk;
    } else if (corridorName == 'nigeria') {
      corridor = Corridor.nigeria;
    }
    final pathway = _pathwayFromName(data['pathway'] as String?);
    final readiness = data['readinessStage'] as String?;
    final entryStage = data['journeyEntryStageId'] as String?;
    if (entryStage != null && entryStage.isNotEmpty) {
      session.journeyEntryStageId = entryStage;
    }
    if (corridor != null || pathway != null || readiness != null) {
      session.updateGuide(
        corridor: corridor,
        pathway: pathway,
        readinessStage: readiness,
      );
    }
    final helpPrimary = data['citizenHelpFocus'] as String?;
    final helpSecondary = data['citizenHelpSecondary'] as String?;
    if (helpPrimary != null && helpPrimary.isNotEmpty) {
      session.updateCitizenHelpFocus(
        primary: helpPrimary,
        secondary: helpSecondary,
      );
    }
    List<String>? codesFrom(Object? raw) => raw is List
        ? raw
              .map((e) => '$e'.trim().toUpperCase())
              .where((e) => e.isNotEmpty)
              .toList()
        : null;
    final loadedNationalities = codesFrom(data['nationalities']);
    // Why: accounts saved before multiple passports only have the single field.
    final legacyTravelPassport =
        ((data['travelPassportNationality'] as String?) ??
                (data['passportNationality'] as String?))
            ?.trim();
    final loadedTravelPassports =
        codesFrom(data['travelPassportNationalities']) ??
        (legacyTravelPassport != null && legacyTravelPassport.isNotEmpty
            ? [legacyTravelPassport]
            : null);
    session.updateStructuredProfile(
      nationalities: loadedNationalities ?? loadedTravelPassports,
      travelPassports: loadedTravelPassports,
      currentResidenceCountry: data['currentResidenceCountry'] as String?,
      destinationCountry: data['destinationCountry'] as String?,
      householdStatus: _householdFromName(data['householdStatus'] as String?),
      futureFamilySponsorship: _futureFamilyFromName(
        data['futureFamilySponsorship'] as String?,
      ),
      locationContextNote: data['locationContextNote'] as String?,
    );
    // Why: even when the doc has no nationalities key, we have observed server
    // state — further persists may include guide fields without wiping unknowns.
    session.guideHydrated = true;
    if (data['roles'] is List) {
      final roles = (data['roles'] as List).map((e) => '$e').toList();
      session.applyAdminAccess(
        roles: roles,
        bootstrapClaimed: session.adminBootstrapClaimed,
        canSeeAdminSwitch: session.canSeeAdminSwitch,
        isAdmin: roles.contains('superAdmin') ||
            roles.contains('staff') ||
            roles.contains('partner'),
      );
    }

    final storedComplete = data['onboardingComplete'] == true;
    // Why: Cynthia-class accounts can have verified email + pathway + readiness
    // and still owe location / 18+ / VPN. Never enter the shell unless Start
    // exploring actually persisted onboardingComplete.
    if (SessionState.shouldEnterShellFromProfile(
      storedOnboardingComplete: storedComplete,
    )) {
      final holdOtp = holdLoginOtpAfterPassword &&
          session.profile.wantsLoginEmailOtp &&
          (user.emailVerified || session.profile.emailVerified);
      session.restoreCompletedOnboarding(
        corridor: corridor,
        pathway: pathway,
        readinessStage: readiness,
        holdLoginOtp: holdOtp,
      );
    } else {
      session.applyAccessGateFromProfile(
        locationGranted: data['locationGranted'] == true,
        legalAgeConfirmed: data['legalAgeConfirmed'] == true,
        vpnAttestedClear: data['vpnAttestedClear'] == true,
      );
    }

    if (!heavySideEffects) return;

    // Why: re-evaluate first-claimer lock + invite visibility after profile load.
    await AdminAccessService(auth: _auth, firestore: _db)
        .refreshAccess(session);

    // Why: Journey progress lives under journeys/{uid}; seed after profile restore.
    try {
      await JourneyService(auth: _auth, firestore: _db).ensureSeeded(session);
    } catch (e) {
      debugPrint('journey_seed_on_restore_failed: $e');
    }

    // Why: hello.haldu-class wipes emptied users/{uid} pathway while journeys
    // still held the truth — mirror recoverable scalars back (never invent
    // nationalities / household).
    await _healGuideScalarsFromJourney(session, user.uid);
  }

  /// Copies pathway / readiness from `journeys/{uid}` onto the user doc when
  /// the profile guide scalars are missing after a client wipe.
  Future<void> _healGuideScalarsFromJourney(
    SessionState session,
    String uid,
  ) async {
    final needsPathway = session.pathway == null;
    final needsReadiness =
        session.readinessStage == null || session.readinessStage!.isEmpty;
    if (!needsPathway && !needsReadiness) return;
    try {
      final snap = await _db.collection('journeys').doc(uid).get();
      final data = snap.data();
      if (data == null) return;
      final journeyPathway = _pathwayFromName(data['pathway'] as String?);
      final journeyReadiness = (data['readinessStage'] as String?)?.trim();
      final patch = <String, Object?>{};
      if (needsPathway && journeyPathway != null) {
        session.updateGuide(pathway: journeyPathway);
        patch['pathway'] = journeyPathway.name;
      }
      if (needsReadiness &&
          journeyReadiness != null &&
          journeyReadiness.isNotEmpty) {
        session.updateGuide(readinessStage: journeyReadiness);
        patch['readinessStage'] = journeyReadiness;
      }
      if (patch.isEmpty) return;
      patch['updatedAt'] = FieldValue.serverTimestamp();
      await _db.collection('users').doc(uid).set(
            patch,
            SetOptions(merge: true),
          );
    } catch (e, st) {
      debugPrint('heal_guide_from_journey_failed: $e\n$st');
    }
  }

  void _stopWatchingUserDoc() {
    _userDocSub?.cancel();
    _userDocSub = null;
    _watchingUid = null;
    _watchingSession = null;
  }

  void _startWatchingUserDoc(SessionState session, String uid) {
    if (_watchingUid == uid &&
        _userDocSub != null &&
        identical(_watchingSession, session)) {
      return;
    }
    _stopWatchingUserDoc();
    _watchingUid = uid;
    _watchingSession = session;
    // Why: use this instance's `_db` / `_auth` for the listen; static fields
    // only hold the subscription so later `AuthService()` calls share it.
    _userDocSub = _db.collection('users').doc(uid).snapshots().listen(
      (snap) {
        final liveSession = _watchingSession;
        if (liveSession == null) return;
        final user = FirebaseAuth.instance.currentUser;
        if (user == null || user.uid != uid) return;
        if (!snap.exists || snap.data() == null) return;
        // Why: metadata-only events still carry full data; apply is cheap vs
        // missing a photo/name write from another device or Cloud Function.
        unawaited(
          AuthService()._applyUserDoc(
            liveSession,
            user: user,
            data: snap.data()!,
            heavySideEffects: false,
          ),
        );
      },
      onError: (Object e, StackTrace st) {
        debugPrint('user_doc_watch_failed: $e\n$st');
      },
    );
  }

  MigrationPathway? _pathwayFromName(String? name) {
    if (name == null || name.isEmpty) return null;
    for (final value in MigrationPathway.values) {
      if (value.name == name) return value;
    }
    return null;
  }

  HouseholdStatus? _householdFromName(String? name) {
    if (name == null || name.isEmpty) return null;
    for (final value in HouseholdStatus.values) {
      if (value.name == name) return value;
    }
    return null;
  }

  FutureFamilySponsorship? _futureFamilyFromName(String? name) {
    if (name == null || name.isEmpty) return null;
    for (final value in FutureFamilySponsorship.values) {
      if (value.name == name) return value;
    }
    return null;
  }

  static bool _isHttpPhotoUrl(String raw) {
    final url = raw.trim();
    return url.startsWith('https://') || url.startsWith('http://');
  }

  /// Prefer MemoryImage after restart — web NetworkImage can still fail on CORS.
  Future<void> _hydrateProfilePhotoBytes(
    SessionState session, {
    bool force = false,
  }) async {
    final url = session.profile.profilePhotoUrl.trim();
    if (!_isHttpPhotoUrl(url)) return;
    if (!force &&
        session.profilePhotoBytes != null &&
        session.profilePhotoBytes!.isNotEmpty) {
      return;
    }
    try {
      final bytes = await FirebaseStorage.instance
          .refFromURL(url)
          .getData(3 * 1024 * 1024);
      if (bytes != null && bytes.isNotEmpty) {
        session.setProfilePhotoBytes(bytes);
      }
    } catch (e) {
      debugPrint('hydrate_profile_photo_failed: $e');
    }
  }

  /// How long to wait for Auth to deliver a persisted user on cold start.
  static const _persistedUserWait = Duration(seconds: 3);

  /// Firestore profile read budget — photo/email/admin must not share this.
  static const _profileDocWait = Duration(seconds: 4);

  /// Cold-start restore: finished accounts skip launch + onboarding; incomplete
  /// registrations stay in onboarding so location / 18+ / VPN can resume.
  ///
  /// Why: `loadProfileInto` used to await photo hydrate, email reload, admin
  /// refresh, and journey seed. On a slow network that exceeded AppShell's
  /// 8s timeout, `onboardingComplete` stayed false and the AI intro appeared
  /// for a signed-in member. Light profile + gate flags must finish first;
  /// heavy work continues in the background.
  @override
  Future<void> restoreSessionIfSignedIn(SessionState session) async {
    // Why: on web (and slow devices) `currentUser` is null until Auth has read
    // its persisted session; the first authStateChanges event is the reliable
    // signal, so a signed-in member is not mistaken for a new visitor.
    final user = _auth.currentUser ??
        await _auth
            .authStateChanges()
            .first
            .timeout(_persistedUserWait, onTimeout: () => null);
    if (user == null) return;
    try {
      await _restoreProfileLight(session, user);
      // Why: a persisted Auth session after soft-delete means the user returned —
      // treat as cancel (same as signing back in during the grace period).
      if (session.isScheduledForDeletion) {
        unawaited(cancelAccountDeletion(session));
      }
      unawaited(_runRestoreHeavySideEffects(session, user));
    } catch (e, st) {
      debugPrint('restore_profile_failed: $e\n$st');
      // Why: offline members who already finished must not be trapped in
      // onboarding when Firestore is unreachable. Incomplete accounts that
      // never stored onboardingComplete still need a successful load to resume
      // the access gate — rare offline edge for Cynthia-class users.
      if (user.emailVerified) {
        _applyVerifiedAuthIdentity(session, user);
        session.restoreCompletedOnboarding();
        unawaited(_runRestoreHeavySideEffects(session, user));
      }
    }
  }

  @override
  Future<void> recoverShellAfterRestoreTimeout(SessionState session) async {
    if (session.onboardingComplete) return;
    final user = _auth.currentUser;
    if (user == null || !user.emailVerified) return;
    // Why: AppShell's Future.timeout aborts before this class's catch runs —
    // without this, a verified member stays on AiLaunchScreen for minutes.
    _applyVerifiedAuthIdentity(session, user);
    session.restoreCompletedOnboarding();
    unawaited(_runRestoreHeavySideEffects(session, user));
  }

  void _applyVerifiedAuthIdentity(SessionState session, User user) {
    session.applyProfile(
      session.profile.copyWith(
        uid: user.uid,
        email: (user.email ?? session.profile.email).trim().toLowerCase(),
        emailVerified: true,
        fullLegalName: session.profile.fullLegalName.isNotEmpty
            ? session.profile.fullLegalName
            : (user.displayName ?? ''),
      ),
    );
  }

  /// Firestore doc + onboarding/access flags only — no Storage / Functions.
  Future<void> _restoreProfileLight(SessionState session, User user) async {
    final snap = await _db
        .collection('users')
        .doc(user.uid)
        .get()
        .timeout(_profileDocWait);
    if (!snap.exists || snap.data() == null) {
      // Why: Auth user exists but profile doc missing — still skip onboarding
      // when verified; Profile menu collects remaining identity.
      session.applyProfile(
        session.profile.copyWith(
          uid: user.uid,
          email: (user.email ?? session.profile.email).trim().toLowerCase(),
          emailVerified: user.emailVerified || session.profile.emailVerified,
          fullLegalName: session.profile.fullLegalName.isNotEmpty
              ? session.profile.fullLegalName
              : (user.displayName ?? ''),
        ),
      );
      if (user.emailVerified) {
        session.restoreCompletedOnboarding();
      }
      _startWatchingUserDoc(session, user.uid);
      return;
    }
    await _applyUserDoc(
      session,
      user: user,
      data: snap.data()!,
      heavySideEffects: false,
    );
    _startWatchingUserDoc(session, user.uid);
  }

  /// Full profile hydrate (photo / email / admin / journey) after first paint.
  Future<void> _runRestoreHeavySideEffects(
    SessionState session,
    User user,
  ) async {
    try {
      // Why: light restore already set shell entry; this fills photo and roles
      // without blocking AiLaunch vs shell. Idempotent with the live doc watch.
      await loadProfileInto(session);
    } catch (e, st) {
      debugPrint('restore_heavy_failed uid=${user.uid}: $e\n$st');
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    // Why: Functions send the branded email (Firebase's default template cannot
    // be styled) and answer identically for known and unknown addresses.
    try {
      await _functions.httpsCallable('sendPasswordResetEmail').call(
        <String, dynamic>{'email': email.trim()},
      );
    } on FirebaseFunctionsException catch (e) {
      throw authErrorFromCallable(e);
    }
  }

  @override
  Future<bool?> emailHasAccount(String email) async {
    try {
      final result = await _functions
          .httpsCallable('checkEmailRegistered')
          .call(<String, dynamic>{'email': email.trim()});
      final data = result.data;
      if (data is Map && data['registered'] is bool) {
        return data['registered'] as bool;
      }
      debugPrint('email_check_unexpected_response');
      return null;
    } on FirebaseFunctionsException catch (e) {
      // Why: not deployed, throttled or offline must not block sign-up; the
      // caller falls back to register-then-sign-in.
      debugPrint('email_check_unavailable: ${e.code} ${e.message}');
      return null;
    }
  }

  /// Clears the device hint only. [signOut] deliberately keeps it so the user
  /// can sign back in without repeating onboarding.
  Future<void> forgetRememberedAccount() => _remembered.forget();

  Future<void> signOut(SessionState session) async {
    _stopWatchingUserDoc();
    // Why: before Auth clears — leftover AlarmKit / FLN / watch slots are
    // device-global and would otherwise ring for the next registrant.
    try {
      await clearDeviceReminderStateForAccountSwitch();
    } catch (e, st) {
      debugPrint('sign_out_reminder_cleanup_failed: $e\n$st');
    }
    await _auth.signOut();
    session.setProfilePhotoBytes(null);
    session.applyProfile(UserProfile());
    session.accountStatus = null;
    session.clearAdminAccess();
    session.resetForSignedOut();
  }
}
