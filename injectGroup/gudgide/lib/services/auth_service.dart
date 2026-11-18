import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/remembered_account_store.dart';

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

  /// Removes a just-created, still-unconfirmed account so the user can sign up
  /// again with a corrected email. Refuses once the email is verified.
  Future<void> discardUnverifiedAccount(SessionState session);

  /// Emails a password-reset link. Returns normally for an unknown address so
  /// callers cannot learn whether an account exists; throws
  /// [FirebaseAuthException] for a malformed email, rate limiting, or network
  /// failure.
  Future<void> sendPasswordResetEmail(String email);

  /// Cold-start: if Auth already has a user, load profile and skip onboarding.
  Future<void> restoreSessionIfSignedIn(SessionState session);
}

/// Offline stand-in so onboarding widget tests skip Firebase.
class FakeAccountAuth implements AccountAuthClient {
  static const debugOtp = '123456';

  /// email (lowercase) → password for simulated Auth.
  final Map<String, String> _passwords = {};

  /// email → whether the fake account is email-verified.
  final Map<String, bool> _emailVerified = {};

  /// Pre-seed an existing account (for email-already-in-use tests).
  void seedAccount({
    required String email,
    required String password,
    bool emailVerified = true,
    String uid = 'fake-existing-uid',
  }) {
    final key = email.trim().toLowerCase();
    _passwords[key] = password;
    _emailVerified[key] = emailVerified;
    _uids[key] = uid;
  }

  final Map<String, String> _uids = {};

  @override
  Future<void> registerWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
    required String fullLegalName,
  }) async {
    final key = email.trim().toLowerCase();
    if (_passwords.containsKey(key)) {
      throw FirebaseAuthException(code: 'email-already-in-use');
    }
    final uid = 'fake-uid-${_passwords.length + 1}';
    _passwords[key] = password;
    _emailVerified[key] = false;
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
    final existingName = session.profile.fullLegalName.trim();
    session.applyProfile(
      session.profile.copyWith(
        uid: uid,
        email: key,
        emailVerified: verified,
        fullLegalName: existingName.isNotEmpty ? existingName : 'Returning User',
      ),
    );
    // Why: mirrors AuthService.loadProfileInto — a verified account already
    // finished the access gate and intake, so sign-in goes straight to the app.
    if (verified) session.restoreCompletedOnboarding();
  }

  /// Emails that were sent a reset link (known accounts only, like Auth).
  final List<String> passwordResetsSentTo = [];

  /// When set, the next [sendPasswordResetEmail] throws this code once.
  String? nextPasswordResetFailureCode;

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
  Future<void> discardUnverifiedAccount(SessionState session) async {
    final key = session.profile.email.trim().toLowerCase();
    if (_emailVerified[key] == true) {
      throw StateError('account_already_verified');
    }
    _passwords.remove(key);
    _emailVerified.remove(key);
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
      email: email.trim().toLowerCase(),
      fullLegalName: fullLegalName.trim(),
      emailVerified: false,
    );
    session.applyProfile(profile);
    await _remembered.remember(
      email: profile.email,
      firstName: RememberedAccountStore.firstNameOf(profile.fullLegalName),
    );

    await _db.collection('users').doc(user.uid).set({
      ...profile.toFirestore(),
      ..._guideFields(session),
      'identityLevel': session.identityLevel,
      'roles': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> signInWithEmailPassword({
    required SessionState session,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw StateError('auth_sign_in_failed');
    }

    final onboardingName = session.profile.fullLegalName.trim();
    await loadProfileInto(session);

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
  }

  /// Re-authenticate, then schedule soft-delete via Cloud Function.
  Future<Map<String, dynamic>> requestAccountDeletion({
    required SessionState session,
    required String password,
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
    final result = await callable.call(<String, dynamic>{});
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
      // Why: always send pathway (default other→diaspora) so Functions never
      // inherit a stale students value from an empty/omitted field alone.
      final result = await callable.call(<String, dynamic>{
        'email': session.profile.email,
        if (firstName.isNotEmpty) 'firstName': firstName,
        'pathway': session.pathway?.name ?? 'other',
        'corridor': session.corridor.name,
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
        'identityLevel': session.identityLevel,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  /// Corridor / pathway / explicit nationality & household for users/{uid}.
  Map<String, Object?> _guideFields(SessionState session) {
    return {
      'corridor': session.corridor.name,
      'pathway': session.pathway?.name,
      'readinessStage': session.readinessStage,
      'citizenHelpFocus': session.citizenHelpFocus,
      'citizenHelpSecondary': session.citizenHelpSecondary,
      'journeyEntryStageId': session.journeyEntryStageId,
      'nationalities': session.nationalities,
      'travelPassportNationality': session.travelPassportNationality,
      // Why: mirror travel passport for older readers / prompts.
      'passportNationality': session.travelPassportNationality,
      'currentResidenceCountry': session.currentResidenceCountry,
      'destinationCountry': session.destinationCountry,
      'householdStatus': session.householdStatus?.name,
      'futureFamilySponsorship': session.futureFamilySponsorship?.name,
      'locationContextNote': session.locationContextNote,
    };
  }

  Future<void> persistProfile(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _db.collection('users').doc(uid).set({
      ...session.profile.toFirestore(),
      ..._guideFields(session),
      'identityLevel': session.identityLevel,
      'onboardingComplete': session.onboardingComplete,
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
      return;
    }
    final data = snap.data()!;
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
    session.applyProfile(loaded);
    // Why: Auth is source of truth for emailVerified after restore.
    if (user.emailVerified && !session.profile.emailVerified) {
      session.applyProfile(
        session.profile.copyWith(emailVerified: true),
      );
    }
    await _hydrateProfilePhotoBytes(session);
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
    final rawNationalities = data['nationalities'];
    List<String>? loadedNationalities;
    if (rawNationalities is List) {
      loadedNationalities = rawNationalities
          .map((e) => '$e'.trim().toUpperCase())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    final travelPassport = (data['travelPassportNationality'] as String?) ??
        (data['passportNationality'] as String?);
    session.updateStructuredProfile(
      nationalities: loadedNationalities ??
          (travelPassport != null && travelPassport.trim().isNotEmpty
              ? [travelPassport.trim().toUpperCase()]
              : null),
      travelPassportNationality: travelPassport,
      currentResidenceCountry: data['currentResidenceCountry'] as String?,
      destinationCountry: data['destinationCountry'] as String?,
      householdStatus: _householdFromName(data['householdStatus'] as String?),
      futureFamilySponsorship: _futureFamilyFromName(
        data['futureFamilySponsorship'] as String?,
      ),
      locationContextNote: data['locationContextNote'] as String?,
    );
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
    // Why: re-evaluate first-claimer lock + invite visibility after profile load.
    await AdminAccessService(auth: _auth, firestore: _db)
        .refreshAccess(session);

    final storedComplete = data['onboardingComplete'] == true;
    // Why: legacy users may lack the flag but already finished account intake.
    final legacyComplete = user.emailVerified || session.profile.emailVerified;
    if (storedComplete || legacyComplete) {
      session.restoreCompletedOnboarding(
        corridor: corridor,
        pathway: pathway,
        readinessStage: readiness,
      );
    }
    // Why: Journey progress lives under journeys/{uid}; seed after profile restore.
    try {
      await JourneyService(auth: _auth, firestore: _db).ensureSeeded(session);
    } catch (e) {
      debugPrint('journey_seed_on_restore_failed: $e');
    }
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
  Future<void> _hydrateProfilePhotoBytes(SessionState session) async {
    final url = session.profile.profilePhotoUrl.trim();
    if (!_isHttpPhotoUrl(url)) return;
    if (session.profilePhotoBytes != null &&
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

  /// Cold-start restore: any Auth account skips launch + onboarding.
  @override
  Future<void> restoreSessionIfSignedIn(SessionState session) async {
    final user = _auth.currentUser;
    if (user == null) return;
    await loadProfileInto(session);
    if (!session.onboardingComplete) {
      // Why: account detected even without a Firestore profile row yet.
      session.restoreCompletedOnboarding();
    }
    // Why: a persisted Auth session after soft-delete means the user returned —
    // treat as cancel (same as signing back in during the grace period).
    if (session.isScheduledForDeletion) {
      await cancelAccountDeletion(session);
    }
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      // Why: with email-enumeration protection off, Auth reports unknown
      // addresses. Swallow it so the reply is identical for every address.
      if (e.code == 'user-not-found') return;
      rethrow;
    }
  }

  /// Clears the device hint only. [signOut] deliberately keeps it so the user
  /// can sign back in without repeating onboarding.
  Future<void> forgetRememberedAccount() => _remembered.forget();

  Future<void> signOut(SessionState session) async {
    await _auth.signOut();
    session.setProfilePhotoBytes(null);
    session.applyProfile(UserProfile());
    session.accountStatus = null;
    session.clearAdminAccess();
    session.resetForSignedOut();
  }
}
