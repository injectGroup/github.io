import 'package:flutter/foundation.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/sign_in_security_method.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/strike_policy.dart';

/// The onboarding requirement that still blocks finishing, in gate order.
enum OnboardingBlocker { location, legalAge, vpnCheck, emailVerification }

/// In-memory session for MVP flows (Firestore-backed per uid when signed in).
class SessionState extends ChangeNotifier {
  bool onboardingComplete = false;

  /// True after guide fields were loaded from Firestore or set by the user.
  ///
  /// Why: restore-timeout can open the shell before `users/{uid}` hydrates.
  /// [AuthService.persistProfile] must not merge empty in-memory nationalities
  /// (etc.) over stored values while this is still false.
  bool guideHydrated = false;

  bool vpnLocked = false;
  bool locationGranted = false;
  bool legalAgeConfirmed = false;

  /// True when the user last chose under-18 — recoverable by choosing 18+.
  bool legalAgeRejected = false;
  bool vpnAttestedClear = false;
  Corridor corridor = Corridor.nigeria;
  MigrationPathway? pathway;
  String? readinessStage;

  /// Primary life-help focus for British / dual nationals (job, housing, …).
  String? citizenHelpFocus;

  /// Optional second priority; null when they only named a primary focus.
  String? citizenHelpSecondary;

  /// All nationalities held (ISO alpha-2), e.g. `['NG', 'GB']` for dual citizens.
  List<String> nationalities = [];

  /// ISO alpha-2 of every passport they may travel with for this journey.
  ///
  /// Invariant: each code is also in [nationalities].
  List<String> travelPassports = [];

  /// Primary travel passport (first of [travelPassports]) for older readers.
  ///
  /// Why: Firestore docs, Functions and prompts predate multiple passports and
  /// still read a single `travelPassportNationality`.
  String? get travelPassportNationality =>
      travelPassports.isEmpty ? null : travelPassports.first;

  /// Legacy alias — same as [travelPassportNationality] (older docs / prompts).
  String? get passportNationality => travelPassportNationality;

  /// ISO alpha-2 of where the user currently lives.
  String? currentResidenceCountry;

  bool get holdsBritishCitizenship =>
      nationalities.map((c) => c.toUpperCase()).contains('GB');

  bool get holdsNigerianCitizenship =>
      nationalities.map((c) => c.toUpperCase()).contains('NG');

  /// ISO alpha-2 destination — Gudgide MVP confirms United Kingdom (`GB`).
  String? destinationCountry;

  /// Who is relocating with the user now.
  HouseholdStatus? householdStatus;

  /// Asked when [householdStatus] is Solo — future family sponsorship intent.
  FutureFamilySponsorship? futureFamilySponsorship;

  /// Short note from onboarding clarification (GPS vs residence, etc.).
  String? locationContextNote;

  /// Where the user pinned their Journey at onboarding (`stage-1` … `stage-5`).
  String? journeyEntryStageId;

  /// True when returning users still need to declare nationality / travel passport.
  bool get needsPassportNationality =>
      onboardingComplete &&
      (nationalities.isEmpty || travelPassports.isEmpty);

  /// Guide intake gaps that Settings must surface even when identity is 100%.
  ///
  /// Why: Profile readiness is identity-only; a wiped pathway/household still
  /// showed 100% while Settings looked empty (hello.haldu incident).
  bool get guideIntakeIncomplete =>
      onboardingComplete &&
      (pathway == null ||
          (readinessStage == null || readinessStage!.isEmpty) ||
          nationalities.isEmpty ||
          travelPassports.isEmpty ||
          currentResidenceCountry == null ||
          currentResidenceCountry!.isEmpty ||
          householdStatus == null);
  int identityLevel = 0;
  int banStrikes = 0;
  bool banned = false;
  final List<ChatLine> communityMessages = [];

  /// Durable Journey progress (seeded from catalog / Firestore).
  JourneyProgress? journey;

  /// Convenience mirrors from [journey] for Profile / chat badges.
  List<String> get badges => journey?.badges ?? const [];

  String paymentRegion = 'NG'; // NG → NGN, UK → GBP
  final List<FeedbackItem> feedback = [];
  final List<ModerationFlag> flags = [];
  final List<String> staffEmails = [];
  bool isAdmin = false;

  /// RBAC roles from `users/{uid}.roles` (e.g. superAdmin, staff, partner).
  List<String> roles = [];

  /// Effective Admin module privileges (see [AdminPrivilege]).
  /// Super admin always has the full assignable set; staff use stored or defaults.
  List<String> adminPrivileges = [];

  /// True after `config/adminBootstrap` exists (first claimer locked).
  bool adminBootstrapClaimed = false;

  /// Settings shows Staff / admin switch only when this is true.
  bool canSeeAdminSwitch = true;

  UserProfile profile = UserProfile();

  /// Firestore `users.accountStatus` — e.g. `scheduled_for_deletion`.
  String? accountStatus;

  bool get isScheduledForDeletion => accountStatus == 'scheduled_for_deletion';

  /// Set when grace-period deletion was cancelled on this login/restore.
  bool deletionCancelledThisSession = false;

  RegistrationChatStep registrationStep = RegistrationChatStep.idle;
  bool registrationFlowStarted = false;

  /// Local preview bytes for the profile photo (web CORS-safe until reload).
  Uint8List? profilePhotoBytes;

  /// Pending OTP shown only when Cloud Function returns a debug code.
  String? pendingDebugOtp;

  /// True after password sign-in when [UserProfile.emailLoginOtpEnabled] and
  /// the emailed login code has not been confirmed yet. Blocks the shell.
  bool loginOtpPending = false;

  /// Password held only while [loginOtpPending] uses the pre-auth Email OTP
  /// custom-token path (Auth MFA factors may still be enrolled). Cleared after
  /// verify or cancel — never persisted.
  String? pendingLoginOtpPassword;

  /// Name + verified email + corridor phone/address — Private AI unlocked.
  bool get canUsePrivateAi =>
      identityLevel >= UserProfile.accountReadyIdentityLevel &&
      !banned &&
      !vpnLocked;

  bool get canJoinCommunityChat =>
      identityLevel >= UserProfile.communityReadyIdentityLevel &&
      !banned &&
      !vpnLocked;

  /// Mentorship / premium-offer posts need Journey credibility (Trailblazer or
  /// no open Skipped stages) plus full identity.
  bool get canOfferMentorship =>
      canJoinCommunityChat && (journey?.journeyCredibilityReady ?? false);

  /// Still below community-ready after onboarding — phone/address and/or ID.
  bool get needsRegistration =>
      onboardingComplete &&
      identityLevel < UserProfile.communityReadyIdentityLevel;

  /// Below account-ready — finish light profile before Private AI.
  bool get needsAccountBasics =>
      onboardingComplete &&
      identityLevel < UserProfile.accountReadyIdentityLevel;

  /// Account-ready but missing government ID for peer community chat.
  bool get needsCommunityIdentity =>
      onboardingComplete &&
      identityLevel >= UserProfile.accountReadyIdentityLevel &&
      identityLevel < UserProfile.communityReadyIdentityLevel;

  /// One-shot community nudge pointing incomplete users to Profile.
  bool profileRegistrationNudgeShown = false;

  /// Whether the shell spotlight tour was finished or skipped.
  bool get shellTourComplete => profile.shellTourComplete;

  /// Location + age + no-VPN attestation — required before intake continues.
  bool get accessGateComplete =>
      locationGranted && legalAgeConfirmed && vpnAttestedClear && !vpnLocked;

  /// True when Start exploring can finish (gate + verified email).
  ///
  /// Why: email verification alone must not skip the access gate — login and
  /// login→register used to show Start exploring while location was still open.
  bool get canFinishOnboardingHandoff =>
      accessGateComplete && profile.emailVerified;

  /// First requirement still missing before [completeOnboarding] can finish,
  /// or null when it can.
  ///
  /// Why: [completeOnboarding] returns silently when a requirement is unmet, so
  /// the Start exploring button looked dead. The UI reads this to say what is
  /// missing. Keep the checks in the same order as [completeOnboarding].
  OnboardingBlocker? get onboardingBlocker {
    if (!locationGranted) return OnboardingBlocker.location;
    if (!legalAgeConfirmed) return OnboardingBlocker.legalAge;
    if (!vpnAttestedClear || vpnLocked) return OnboardingBlocker.vpnCheck;
    if (!profile.emailVerified) return OnboardingBlocker.emailVerification;
    return null;
  }

  void setVpnLocked(bool value) {
    vpnLocked = value;
    if (value) {
      vpnAttestedClear = false;
    }
    notifyListeners();
  }

  void markLocationGranted() {
    locationGranted = true;
    // Why: gate progress is driven by OnboardingScreen setState. Notifying here
    // rebuilds AppShell’s full welcome image tree on Flutter web and can dispose
    // the EngineFlutterView (permanent white screen at the 18+ step).
  }

  void markLegalAgeConfirmed() {
    legalAgeConfirmed = true;
    legalAgeRejected = false;
    // Why: same as [markLocationGranted] — local UI owns the rebuild.
  }

  void markLegalAgeRejected() {
    legalAgeConfirmed = false;
    legalAgeRejected = true;
    // Why: same as [markLocationGranted] — local UI owns the rebuild.
  }

  void markVpnAttestedClear() {
    if (vpnLocked) return;
    vpnAttestedClear = true;
    // Why: same as [markLocationGranted] — local UI owns the rebuild.
  }

  void completeOnboarding({
    required Corridor corridor,
    required MigrationPathway pathway,
    required String readinessStage,
  }) {
    // Why: never enter the shell without the compliance access gate.
    if (!accessGateComplete) return;
    this.corridor = corridor;
    this.pathway = pathway;
    this.readinessStage = readinessStage;
    // Why: account + email OTP happen in onboarding; remaining ID is Profile-only.
    if (!profile.emailVerified) return;
    onboardingComplete = true;
    guideHydrated = true;
    paymentRegion = corridor == Corridor.uk ? 'UK' : 'NG';
    registrationStep = RegistrationChatStep.idle;
    registrationFlowStarted = false;
    profileRegistrationNudgeShown = false;
    _syncIdentityLevel();
    notifyListeners();
  }

  /// Enter the app shell for a returning signed-in account (cold start / restore).
  ///
  /// Why: access-gate + OTP already ran when the account was created; replaying
  /// onboarding when Auth still has a user is wrong. Incomplete ID stays on Profile.
  ///
  /// Always marks the access gate complete in memory — profiles that already
  /// stored `onboardingComplete: true` may predate persisted gate flags
  /// (Cynthia-class stuck accounts must NOT call this).
  void restoreCompletedOnboarding({
    Corridor? corridor,
    MigrationPathway? pathway,
    String? readinessStage,

    /// Why: password sign-in with Email OTP must set [loginOtpPending] in the
    /// same notify as [onboardingComplete]. A frame with complete && !pending
    /// paints the shell, unmounts onboarding, then remounts with startInSignIn
    /// and asks for email again (OTP state lost — hello.haldu).
    bool holdLoginOtp = false,
  }) {
    if (corridor != null) {
      this.corridor = corridor;
      paymentRegion = corridor == Corridor.uk ? 'UK' : 'NG';
    }
    if (pathway != null) this.pathway = pathway;
    if (readinessStage != null) this.readinessStage = readinessStage;
    onboardingComplete = true;
    if (holdLoginOtp) {
      loginOtpPending = true;
    }
    locationGranted = true;
    legalAgeConfirmed = true;
    legalAgeRejected = false;
    vpnAttestedClear = true;
    vpnLocked = false;
    registrationStep = RegistrationChatStep.idle;
    registrationFlowStarted = false;
    profileRegistrationNudgeShown = false;
    _syncIdentityLevel();
    notifyListeners();
  }

  /// Apply access-gate flags loaded from Firestore (incomplete resumes).
  void applyAccessGateFromProfile({
    required bool locationGranted,
    required bool legalAgeConfirmed,
    required bool vpnAttestedClear,
  }) {
    this.locationGranted = locationGranted;
    this.legalAgeConfirmed = legalAgeConfirmed;
    legalAgeRejected = false;
    this.vpnAttestedClear = vpnAttestedClear;
    if (vpnAttestedClear) vpnLocked = false;
  }

  /// Whether a loaded user doc should enter the shell.
  ///
  /// Why: verified email + pathway/readiness alone is not enough — login→register
  /// can save those before location / 18+ / VPN. Only the stored complete flag
  /// means Start exploring finished.
  static bool shouldEnterShellFromProfile({
    required bool storedOnboardingComplete,
  }) =>
      storedOnboardingComplete;

  /// Whether post-auth resume may re-enter nationality / pathway intake.
  ///
  /// Why: empty session arrays after restore timeout mean "not hydrated", not
  /// "member still owes intake". Finished accounts stay in the shell. Email
  /// OTP is session-only and must never re-open intake either.
  static bool shouldResumeGuideIntake({
    required bool onboardingComplete,
    bool loginOtpPending = false,
  }) =>
      !onboardingComplete && !loginOtpPending;

  /// Clear in-memory progress after sign-out so the next visitor sees onboarding.
  void resetForSignedOut() {
    onboardingComplete = false;
    guideHydrated = false;
    locationGranted = false;
    legalAgeConfirmed = false;
    legalAgeRejected = false;
    vpnAttestedClear = false;
    vpnLocked = false;
    pathway = null;
    readinessStage = null;
    citizenHelpFocus = null;
    citizenHelpSecondary = null;
    nationalities = [];
    travelPassports = [];
    currentResidenceCountry = null;
    destinationCountry = null;
    householdStatus = null;
    futureFamilySponsorship = null;
    locationContextNote = null;
    journeyEntryStageId = null;
    journey = null;
    identityLevel = 0;
    // Why: strikes belong to the account, reloaded from users/{uid} on sign-in.
    banStrikes = 0;
    banned = false;
    registrationStep = RegistrationChatStep.idle;
    registrationFlowStarted = false;
    profileRegistrationNudgeShown = false;
    pendingDebugOtp = null;
    pendingLoginOtpPassword = null;
    loginOtpPending = false;
    accountStatus = null;
    deletionCancelledThisSession = false;
    notifyListeners();
  }

  /// Hold the shell after password auth until [clearLoginOtpChallenge].
  ///
  /// Why: never mutate durable [onboardingComplete] for a transient Email OTP
  /// challenge — that made finished accounts look incomplete, let
  /// [AuthService.persistProfile] write `onboardingComplete: false`, and
  /// re-entered nationality intake after OTP.
  void beginLoginOtpChallenge() {
    loginOtpPending = true;
    notifyListeners();
  }

  /// Login email code matched — clear the session-only challenge flag.
  void clearLoginOtpChallenge({required bool restoreShell}) {
    loginOtpPending = false;
    pendingDebugOtp = null;
    pendingLoginOtpPassword = null;
    // Why: restoreShell keeps the historical API for AuthService callers;
    // finished accounts already keep onboardingComplete true through the
    // challenge, so this only re-asserts shell entry for incomplete ones
    // that verified during login.
    if (restoreShell && !onboardingComplete) {
      restoreCompletedOnboarding();
    } else {
      notifyListeners();
    }
  }

  void markProfileRegistrationNudgeShown() {
    profileRegistrationNudgeShown = true;
    notifyListeners();
  }

  /// Change corridor / pathway / readiness anytime.
  void updateGuide({
    Corridor? corridor,
    MigrationPathway? pathway,
    String? readinessStage,
    GuideCompanion? preferredCompanion,
  }) {
    if (corridor != null) {
      this.corridor = corridor;
      paymentRegion = corridor == Corridor.uk ? 'UK' : 'NG';
    }
    if (pathway != null) this.pathway = pathway;
    if (readinessStage != null) this.readinessStage = readinessStage;
    if (preferredCompanion != null) {
      profile.preferredCompanion = preferredCompanion;
    }
    // Why: user (or hydrate) touched guide fields — safe to persist them.
    if (corridor != null || pathway != null || readinessStage != null) {
      guideHydrated = true;
    }
    _syncIdentityLevel();
    notifyListeners();
  }

  /// Explicit onboarding profile claims (nationality, residence, household).
  void updateStructuredProfile({
    List<String>? nationalities,

    /// Replaces every travel passport; codes outside [nationalities] are dropped.
    List<String>? travelPassports,

    /// Legacy single setter — replaces [travelPassports] with this one code.
    String? travelPassportNationality,

    /// Legacy single setter — like [travelPassportNationality], and also adds
    /// the code to [nationalities] when missing.
    String? passportNationality,
    String? currentResidenceCountry,
    String? destinationCountry,
    HouseholdStatus? householdStatus,
    FutureFamilySponsorship? futureFamilySponsorship,
    String? locationContextNote,
    bool clearFutureFamilySponsorship = false,

    /// Why: null means "leave unchanged", so removing every travel passport
    /// needs an explicit clear.
    bool clearTravelPassportNationality = false,
  }) {
    if (nationalities != null) {
      this.nationalities = _normalizedCodes(nationalities);
      // Why: a passport only counts while its nationality is still held.
      this.travelPassports = this.travelPassports
          .where(this.nationalities.contains)
          .toList(growable: false);
    }
    if (clearTravelPassportNationality) {
      this.travelPassports = [];
    }
    if (travelPassports != null) {
      this.travelPassports = _normalizedCodes(
        travelPassports,
      ).where(this.nationalities.contains).toList(growable: false);
    }
    if (travelPassportNationality != null) {
      this.travelPassports = _normalizedCodes([travelPassportNationality]);
    }
    if (passportNationality != null) {
      final code = passportNationality.trim().toUpperCase();
      this.travelPassports = _normalizedCodes([code]);
      if (!this.nationalities.contains(code)) {
        this.nationalities = [...this.nationalities, code]..sort();
      }
    }
    if (currentResidenceCountry != null) {
      this.currentResidenceCountry = currentResidenceCountry
          .trim()
          .toUpperCase();
    }
    if (destinationCountry != null) {
      this.destinationCountry = destinationCountry.trim().toUpperCase();
    }
    if (householdStatus != null) this.householdStatus = householdStatus;
    if (locationContextNote != null) {
      this.locationContextNote = locationContextNote.trim();
    }
    if (clearFutureFamilySponsorship) {
      this.futureFamilySponsorship = null;
    } else if (futureFamilySponsorship != null) {
      this.futureFamilySponsorship = futureFamilySponsorship;
    }
    // Why: intake / Profile edits are intentional — unlock guide merges.
    guideHydrated = true;
    notifyListeners();
  }

  static List<String> _normalizedCodes(Iterable<String> codes) =>
      codes
          .map((c) => c.trim().toUpperCase())
          .where((c) => c.isNotEmpty)
          .toSet()
          .toList()
        ..sort();

  /// Clear pathway/readiness when the user goes back during onboarding.
  /// Why: updateGuide cannot null pathway; stale Student stuck on session caused
  /// OTP emails to keep "Student pathway" after a mistap / go-back (web session).
  void clearPathwaySelection() {
    pathway = null;
    readinessStage = null;
    citizenHelpFocus = null;
    citizenHelpSecondary = null;
    journeyEntryStageId = null;
  }

  /// Clear readiness when pathway changes and the old label no longer applies.
  void clearReadinessStage() {
    readinessStage = null;
    notifyListeners();
  }

  /// British / dual-citizen life-help priorities from onboarding.
  void updateCitizenHelpFocus({
    String? primary,
    String? secondary,
    bool clearPrimary = false,
    bool clearSecondary = false,
  }) {
    if (clearPrimary) {
      citizenHelpFocus = null;
    } else if (primary != null) {
      citizenHelpFocus = primary;
    }
    if (clearSecondary) {
      citizenHelpSecondary = null;
    } else if (secondary != null) {
      citizenHelpSecondary = secondary;
    }
    notifyListeners();
  }

  void setJourneyEntryStageId(String stageId) {
    journeyEntryStageId = stageId;
    notifyListeners();
  }

  void setIdentityLevel(int level) {
    identityLevel = level.clamp(0, 100);
    notifyListeners();
  }

  void applyProfile(UserProfile next, {bool notify = true}) {
    profile = next;
    _syncIdentityLevel();
    AppHaptics.enabled = profile.notificationVibrationEnabled;
    if (notify) notifyListeners();
  }

  void patchProfile(UserProfile Function(UserProfile current) update) {
    profile = update(profile);
    _syncIdentityLevel();
    AppHaptics.enabled = profile.notificationVibrationEnabled;
    notifyListeners();
  }

  void setProfilePhotoBytes(Uint8List? bytes) {
    profilePhotoBytes = bytes;
    notifyListeners();
  }

  void _syncIdentityLevel() {
    identityLevel = profile.computeIdentityLevel(corridor);
    if (identityLevel >= 100) {
      registrationStep = RegistrationChatStep.complete;
    }
  }

  void setRegistrationStep(RegistrationChatStep step) {
    registrationStep = step;
    notifyListeners();
  }

  void markRegistrationFlowStarted() {
    registrationFlowStarted = true;
    notifyListeners();
  }

  void setPendingDebugOtp(String? code) {
    pendingDebugOtp = code;
    notifyListeners();
  }

  void addCommunityMessage(ChatLine line) {
    communityMessages.add(line);
    notifyListeners();
  }

  /// Restore strike / ban state from `users/{uid}` (Functions-owned fields).
  void applyModerationState({required int strikes, required bool banned}) {
    banStrikes = strikes;
    this.banned = banned;
    notifyListeners();
  }

  /// Mirror a strike the server just recorded.
  ///
  /// Why: `moderateMessage` is authoritative — the app never counts strikes
  /// itself, it only reflects the result (count, ban, lower Trust Score).
  void applyStrikeResult(StrikeResult result) {
    if (!result.counted) return;
    banStrikes = result.strikeCount;
    banned = result.banned;
    flags.add(ModerationFlag(reason: result.reason, at: DateTime.now()));
    profile = profile.copyWith(
      reputation: profile.reputation.copyWith(
        strikes: result.strikeCount,
        trustScore: result.trustScore,
      ),
    );
    notifyListeners();
  }

  void applyJourneyProgress(JourneyProgress progress) {
    journey = progress;
    // Why: keep the onboarding/Settings pin aligned with Journey entry so Chat
    // and other surfaces share one default until the user changes it.
    final entry = progress.entryStageId?.trim();
    if (entry != null && entry.isNotEmpty) {
      journeyEntryStageId = entry;
    }
    notifyListeners();
  }

  void clearJourneyProgress() {
    journey = null;
    notifyListeners();
  }

  void submitFeedback(
    String menu,
    String note, {
    String kind = 'feedback',
    String category = 'general',
  }) {
    feedback.add(
      FeedbackItem(
        menu: menu,
        note: note,
        at: DateTime.now(),
        kind: kind,
        category: category,
      ),
    );
    notifyListeners();
  }

  void inviteStaff(String email) {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty || staffEmails.contains(normalized)) return;
    staffEmails.add(normalized);
    notifyListeners();
  }

  void replaceStaffEmails(List<String> emails) {
    staffEmails
      ..clear()
      ..addAll(emails);
    notifyListeners();
  }

  /// Applies bootstrap / invite visibility and Admin tab state.
  void applyAdminAccess({
    required List<String> roles,
    required bool bootstrapClaimed,
    required bool canSeeAdminSwitch,
    required bool isAdmin,
    List<String>? adminPrivileges,
  }) {
    this.roles = List<String>.from(roles);
    if (adminPrivileges != null) {
      this.adminPrivileges = List<String>.from(adminPrivileges);
    }
    adminBootstrapClaimed = bootstrapClaimed;
    this.canSeeAdminSwitch = canSeeAdminSwitch;
    this.isAdmin = isAdmin;
    notifyListeners();
  }

  void clearAdminAccess() {
    roles = [];
    adminPrivileges = [];
    adminBootstrapClaimed = false;
    canSeeAdminSwitch = true;
    isAdmin = false;
    staffEmails.clear();
    notifyListeners();
  }

  @Deprecated('Use AdminAccessClient.setAdminEnabled')
  void toggleAdmin() {
    isAdmin = !isAdmin;
    notifyListeners();
  }

  void setNotificationsEnabled(bool value) {
    profile.notificationsEnabled = value;
    notifyListeners();
  }

  void setEmailNotificationsEnabled(bool value) {
    profile.emailNotificationsEnabled = value;
    notifyListeners();
  }

  void setNotificationVibrationEnabled(bool value) {
    profile.notificationVibrationEnabled = value;
    AppHaptics.enabled = value;
    notifyListeners();
  }

  void setAiAppAgencyEnabled(bool value) {
    profile.aiAppAgencyEnabled = value;
    notifyListeners();
  }

  void setEmailLoginOtpEnabled(bool value) {
    profile.emailLoginOtpEnabled = value;
    // Why: keep method + legacy flag aligned when Settings toggles OTP.
    if (value) {
      profile.signInSecurityMethod = SignInSecurityMethod.emailOtp;
    } else if (profile.signInSecurityMethod == SignInSecurityMethod.emailOtp) {
      profile.signInSecurityMethod = SignInSecurityMethod.none;
    }
    notifyListeners();
  }

  void setSignInSecurityMethod(SignInSecurityMethod method) {
    // Why: password-only is not allowed — coerce legacy none to email OTP.
    final next =
        method.isChoosable ? method : SignInSecurityMethod.emailOtp;
    profile.signInSecurityMethod = next;
    profile.emailLoginOtpEnabled = next == SignInSecurityMethod.emailOtp;
    notifyListeners();
  }

  void setMessageNotificationSoundId(String soundId) {
    profile.messageNotificationSoundId = soundId.trim();
    notifyListeners();
  }

  void setSystemNotificationSoundId(String soundId) {
    profile.systemNotificationSoundId = soundId.trim();
    notifyListeners();
  }

  void setAlarmNotificationSoundId(String soundId) {
    profile.alarmNotificationSoundId = soundId.trim();
    notifyListeners();
  }

  /// Mark the shell coach tour done so it does not auto-start again.
  void markShellTourComplete() {
    if (profile.shellTourComplete) return;
    profile.shellTourComplete = true;
    notifyListeners();
  }
}

class ChatLine {
  ChatLine({
    required this.author,
    required this.text,
    required this.corridor,
    required this.at,
    this.fromAi = false,
    this.companion,
    this.imageUrl,
    this.localImageBytes,
    this.appActions = const [],
  });

  final String author;
  final String text;
  final Corridor corridor;
  final DateTime at;
  final bool fromAi;

  /// In-app deep links (`{target, label}`) shown under an AI line.
  final List<Map<String, String>> appActions;

  /// Which companion spoke when [fromAi] — null for user / security lines.
  final GuideCompanion? companion;

  /// Remote Storage URL for an ID image shared in chat.
  final String? imageUrl;

  /// Local preview bytes before / without upload (web + mobile).
  final Uint8List? localImageBytes;
}

class FeedbackItem {
  FeedbackItem({
    required this.menu,
    required this.note,
    required this.at,
    this.kind = 'feedback',
    this.category = 'general',
  });
  final String menu;
  final String note;
  final DateTime at;

  /// `feedback`, `email_operators`, or `listing_report`.
  final String kind;

  /// Member-selected class: general / complaint / feature / bug / praise.
  final String category;
}

class ModerationFlag {
  ModerationFlag({required this.reason, required this.at});
  final String reason;
  final DateTime at;
}
