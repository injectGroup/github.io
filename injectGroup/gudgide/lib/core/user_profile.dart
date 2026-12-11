import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/sign_in_security_method.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/reputation_scoring.dart';

/// Government ID type collected for UK corridor users.
enum UkIdType { drivingLicence, passport }

/// Server-stamped history for one protected profile field (see
/// `ProfileChangePolicy` and the `users/{uid}` rules in `firestore.rules`).
class FieldMeta {
  const FieldMeta({this.confirmedAt, this.changeCount = 0});

  /// When the user last confirmed / saved this field (server time).
  final DateTime? confirmedAt;

  /// How many confirmed changes have been recorded.
  final int changeCount;

  static FieldMeta? fromRaw(dynamic raw) {
    if (raw is! Map) return null;
    final at = raw['confirmedAt'];
    final DateTime? confirmedAt = at is Timestamp
        ? at.toDate()
        : at is DateTime
        ? at
        : at is int
        ? DateTime.fromMillisecondsSinceEpoch(at)
        : null;
    final count = raw['changeCount'];
    return FieldMeta(
      confirmedAt: confirmedAt,
      changeCount: count is num ? count.toInt() : 0,
    );
  }
}

/// Keys of protected profile fields. They equal the Firestore field names so
/// rules can pair `fieldMeta.<key>` with the field it guards.
abstract final class ProfileField {
  static const fullLegalName = 'fullLegalName';
  static const email = 'email';
  static const phoneUk = 'phoneUk';
  static const phoneNg = 'phoneNg';
  static const addressUk = 'ukFullAddress';
  static const addressNg = 'ngFullAddress';
  static const nin = 'nin';
  static const ninSlip = 'ninImageUrl';
  static const passportNumber = 'passportNumber';
  static const passportImage = 'passportImageUrl';
  static const ukIdNumber = 'ukIdNumber';
  static const ukIdImage = 'ukIdImageUrl';
}

/// Paid plan tier for Plus / advisor billing.
enum PlanTier { free, plus }

/// Effective tier for the UI. Plus holds for an open-ended grant (no expiry) or
/// a prepaid pass still before `planExpiresAt`. Mirrors `effectiveTier()` in
/// functions/lib/aiQuota.js, so the Plan screen never shows Plus after the
/// server has stopped granting it.
PlanTier planTierFor({
  required String? storedTier,
  required Object? planExpiresAt,
  required DateTime now,
}) {
  if (storedTier != 'plus') return PlanTier.free;
  final DateTime? expiresAt = planExpiresAt is Timestamp
      ? planExpiresAt.toDate()
      : planExpiresAt is DateTime
      ? planExpiresAt
      : null;
  if (expiresAt == null) return PlanTier.plus;
  return expiresAt.isAfter(now) ? PlanTier.plus : PlanTier.free;
}

/// Which country the user's contact address is in (independent of corridor).
enum AddressCountry { uk, nigeria }

/// Customer profile — registration + corridor identity (persisted to Firestore).
class UserProfile {
  UserProfile({
    this.uid,
    this.fullLegalName = '',
    this.email = '',
    this.profilePhotoUrl = '',
    this.phone = '',
    this.phoneUk = '',
    this.phoneNg = '',
    this.fullAddress = '',
    this.ukFullAddress = '',
    this.ngFullAddress = '',
    this.addressHouseNumber = '',
    this.addressStreet = '',
    this.addressLine2 = '',
    this.addressCity = '',
    this.addressRegion = '',
    this.addressPostalCode = '',
    this.addressLat,
    this.addressLng,
    this.addressCountry,
    List<String>? savedListingIds,
    this.emailVerified = false,
    this.ukIdType,
    this.ukIdNumber = '',
    this.ukIdImageUrl = '',
    this.nin = '',
    this.ninImageUrl = '',
    this.passportNumber = '',
    this.passportImageUrl = '',
    this.preferredCompanion = GuideCompanion.general,
    this.planTier = PlanTier.free,
    this.notificationsEnabled = true,
    this.emailNotificationsEnabled = true,
    this.notificationVibrationEnabled = true,
    this.aiAppAgencyEnabled = true,
    this.emailLoginOtpEnabled = false,
    this.signInSecurityMethod = SignInSecurityMethod.none,
    this.messageNotificationSoundId = 'tide',
    this.systemNotificationSoundId = 'haze',
    this.alarmNotificationSoundId = 'beacon',
    this.staffJobTitle = '',
    this.staffDepartment = '',
    this.staffDepartmentId = '',
    this.staffTeam = '',
    this.staffTeamId = '',

    /// When true, the post-onboarding shell spotlight tour was finished or skipped.
    this.shellTourComplete = false,

    /// When true, the non-primary corridor’s identity docs are also required
    /// (user relocated / lives in the second country).
    this.secondaryResidenceRequired = false,
    ReputationSnapshot? reputation,
    List<String>? pinnedBadgeIds,
    List<String>? reputationBadgeIds,
    this.profileAccent = 'standard',
    this.mentorshipListingActive = false,
    this.mentorshipTitle = '',
    this.mentorshipRateLabel = '',
    this.mentorshipBlurb = '',
    Map<String, FieldMeta>? fieldMeta,
  }) : fieldMeta = fieldMeta ?? const {},
       reputation = reputation ?? const ReputationSnapshot(),
       pinnedBadgeIds = pinnedBadgeIds ?? [],
       reputationBadgeIds = reputationBadgeIds ?? [],
       savedListingIds = savedListingIds ?? [];

  String? uid;
  String fullLegalName;
  String email;
  String profilePhotoUrl;

  /// Legacy / primary contact phone (kept in sync with corridor phone).
  String phone;

  /// Country-specific mobiles (travel confirmation). UK + NG for now.
  String phoneUk;
  String phoneNg;

  /// Legacy / primary composed address.
  String fullAddress;
  String ukFullAddress;
  String ngFullAddress;

  /// Structured parts for the address last edited.
  String addressHouseNumber;
  String addressStreet;
  String addressLine2;
  String addressCity;
  String addressRegion;
  String addressPostalCode;

  /// WGS84 from UK postcode geocode (Discover Near Me anchor).
  double? addressLat;
  double? addressLng;

  /// Saved Discover listing ids (favorites).
  List<String> savedListingIds;

  /// UK vs Nigeria for the address finder (may differ from migration corridor).
  AddressCountry? addressCountry;
  bool emailVerified;

  UkIdType? ukIdType;
  String ukIdNumber;
  String ukIdImageUrl;

  String nin;
  String ninImageUrl;
  String passportNumber;
  String passportImageUrl;

  GuideCompanion preferredCompanion;

  /// Read-only on the client: written by Functions only (firestore.rules), so
  /// it is deliberately absent from [toFirestore].
  PlanTier planTier;

  /// In-app inbox writes and Workspace reminders.
  bool notificationsEnabled;

  /// Notification email only. Security mail (sign-in codes, password reset,
  /// email change) is transactional and ignores this switch.
  bool emailNotificationsEnabled;

  /// OS notification vibration + in-app haptics (passport flip, hold, delete).
  bool notificationVibrationEnabled;

  /// Built-in tone id for chat message alerts (`tide` / `haze` / `ember`).
  String messageNotificationSoundId;

  /// Built-in tone id for Journey / Workspace / inbox system alerts.
  String systemNotificationSoundId;

  /// Built-in tone id for Workspace calendar reminder alarms (default `beacon`).
  String alarmNotificationSoundId;

  /// When true (default), every member AI persona may act across in-app
  /// capabilities (Workspace, Profile fields, deep links). Off = advise +
  /// deep-link only — no profile/Workspace mutations. Independent of AI consent.
  bool aiAppAgencyEnabled;

  /// When true, password sign-in also requires a 6-digit email confirmation
  /// code (Settings → Sign-in and security). Derived from
  /// [signInSecurityMethod] == emailOtp for new writes; kept for older clients.
  /// Registration OTP stays mandatory either way. Transactional — ignores
  /// [emailNotificationsEnabled].
  bool emailLoginOtpEnabled;

  /// Active either/or extra sign-in step (Email OTP or authenticator).
  SignInSecurityMethod signInSecurityMethod;

  /// True when returning password sign-in should email a login code.
  ///
  /// Unset / legacy `none` resolves to Email OTP (required extra step).
  bool get wantsLoginEmailOtp =>
      resolveSignInSecurityMethod(
        stored: signInSecurityMethod.name,
        emailLoginOtpEnabled: emailLoginOtpEnabled,
      ) ==
      SignInSecurityMethod.emailOtp;

  /// Employment title shown on the Staff ID card (Admin profile).
  String staffJobTitle;

  /// Employment department label on the Staff ID card (Admin profile).
  String staffDepartment;

  /// Canonical [GudGideOrg] department id (empty when unset / legacy free-text).
  String staffDepartmentId;

  /// Squad / team label within the department.
  String staffTeam;

  /// Canonical team id under [staffDepartmentId].
  String staffTeamId;

  /// Spotlight coach tour finished or skipped (persisted).
  bool shellTourComplete;
  bool secondaryResidenceRequired;

  /// Public-safe community trust snapshot (Functions increment points).
  ReputationSnapshot reputation;

  /// Up to 3 badge ids pinned on the Player Card shelf.
  List<String> pinnedBadgeIds;

  /// Axis B reputation badge ids earned (separate from Journey string badges).
  List<String> reputationBadgeIds;

  /// Silver unlock: `standard` | `goldWash` | `sage`.
  String profileAccent;

  /// Sovereign unlock: paid mentorship interest listing (10% platform cut later).
  bool mentorshipListingActive;
  String mentorshipTitle;
  String mentorshipRateLabel;
  String mentorshipBlurb;

  /// Per-field confirm history for change-once / lock / cooldown rules.
  /// Written only through `AuthService.persistProfile(stampFields: ...)` —
  /// never by [toFirestore], so a stale local copy cannot overwrite server stamps.
  final Map<String, FieldMeta> fieldMeta;

  FieldMeta metaFor(String field) => fieldMeta[field] ?? const FieldMeta();

  bool get hasAccountBasics =>
      fullLegalName.trim().isNotEmpty &&
      email.trim().isNotEmpty &&
      emailVerified;

  String phoneForCountry(AddressCountry country) =>
      country == AddressCountry.uk ? phoneUk : phoneNg;

  String addressForCountry(AddressCountry country) =>
      country == AddressCountry.uk ? ukFullAddress : ngFullAddress;

  String phoneForCorridor(Corridor corridor) => phoneForCountry(
    corridor == Corridor.uk ? AddressCountry.uk : AddressCountry.nigeria,
  );

  String addressForCorridor(Corridor corridor) => addressForCountry(
    corridor == Corridor.uk ? AddressCountry.uk : AddressCountry.nigeria,
  );

  /// Prefer country-specific phones; fall back to legacy [phone].
  String resolvedPhoneUk() {
    if (phoneUk.trim().isNotEmpty) return phoneUk;
    if (PhoneDialCode.detect(phone) == PhoneDialCode.uk) return phone;
    return phoneUk;
  }

  String resolvedPhoneNg() {
    if (phoneNg.trim().isNotEmpty) return phoneNg;
    if (PhoneDialCode.detect(phone) == PhoneDialCode.nigeria) return phone;
    return phoneNg;
  }

  String resolvedUkAddress() => ukFullAddress.trim().isNotEmpty
      ? ukFullAddress
      : (addressCountry == AddressCountry.uk ? fullAddress : '');

  String resolvedNgAddress() => ngFullAddress.trim().isNotEmpty
      ? ngFullAddress
      : (addressCountry == AddressCountry.nigeria ? fullAddress : '');

  bool contactCompleteFor(Corridor corridor) {
    return phoneForCorridor(corridor).trim().isNotEmpty &&
        addressForCorridor(corridor).trim().isNotEmpty;
  }

  bool get hasContact =>
      phone.trim().isNotEmpty && fullAddress.trim().isNotEmpty;

  bool get hasStructuredAddress =>
      addressHouseNumber.trim().isNotEmpty ||
      addressStreet.trim().isNotEmpty ||
      addressCity.trim().isNotEmpty ||
      addressPostalCode.trim().isNotEmpty;

  /// Build a single-line address from structured parts.
  static String composeFullAddress({
    required String houseNumber,
    required String street,
    required String line2,
    required String city,
    required String region,
    required String postalCode,
  }) {
    final line1 = [
      houseNumber.trim(),
      street.trim(),
    ].where((s) => s.isNotEmpty).join(' ');
    return [
      line1,
      line2.trim(),
      city.trim(),
      region.trim(),
      postalCode.trim(),
    ].where((s) => s.isNotEmpty).join(', ');
  }

  String composedAddressFromParts() => composeFullAddress(
    houseNumber: addressHouseNumber,
    street: addressStreet,
    line2: addressLine2,
    city: addressCity,
    region: addressRegion,
    postalCode: addressPostalCode,
  );

  Corridor secondaryCorridor(Corridor primary) =>
      primary == Corridor.uk ? Corridor.nigeria : Corridor.uk;

  bool ukIdentityDocsOnly() {
    final hasId =
        ukIdNumber.trim().isNotEmpty && ukIdImageUrl.trim().isNotEmpty;
    return ukIdType != null && hasId;
  }

  /// Nigeria identity is one document: a NIN or a passport, each with its photo.
  /// Why: a customer who holds only one of them must not be blocked, and the
  /// form does not ask for both.
  bool ngIdentityDocsOnly() {
    final hasNin = nin.trim().isNotEmpty && ninImageUrl.trim().isNotEmpty;
    final hasPassport =
        passportNumber.trim().isNotEmpty && passportImageUrl.trim().isNotEmpty;
    return hasNin || hasPassport;
  }

  bool ukIdentityComplete() =>
      ukIdentityDocsOnly() &&
      resolvedPhoneUk().trim().isNotEmpty &&
      resolvedUkAddress().trim().isNotEmpty;

  bool ngIdentityComplete() =>
      ngIdentityDocsOnly() &&
      resolvedPhoneNg().trim().isNotEmpty &&
      resolvedNgAddress().trim().isNotEmpty;

  bool identityDocsComplete(Corridor corridor) =>
      corridor == Corridor.uk ? ukIdentityComplete() : ngIdentityComplete();

  bool primaryIdentityComplete(Corridor primary) =>
      identityDocsComplete(primary);

  bool secondaryIdentityComplete(Corridor primary) {
    final secondary = secondaryCorridor(primary);
    return secondary == Corridor.uk
        ? ukIdentityDocsOnly()
        : ngIdentityDocsOnly();
  }

  /// Account-ready threshold: name, verified email, corridor phone + address.
  /// Unlocks Private AI and solo surfaces without government ID.
  static const accountReadyIdentityLevel = 80;

  /// Community-ready threshold: account-ready plus corridor government ID.
  /// Required for peer Lounge / Journey chat.
  static const communityReadyIdentityLevel = 100;

  /// 0–100 progress used to gate Private AI (80) and community chat (100).
  ///
  /// Primary corridor identity is always required for 100. Secondary docs are
  /// only required when [secondaryResidenceRequired] is true.
  int computeIdentityLevel(Corridor corridor) {
    var level = 0;
    if (fullLegalName.trim().isNotEmpty) level = 20;
    if (email.trim().isNotEmpty && uid != null) level = 40;
    if (emailVerified) level = 60;
    if (contactCompleteFor(corridor) || hasContact) level = 80;
    if (!primaryIdentityComplete(corridor)) return level;
    if (secondaryResidenceRequired && !secondaryIdentityComplete(corridor)) {
      return 90;
    }
    return 100;
  }

  /// Light profile complete enough for Private AI (no passport / NIN / UK ID).
  bool isAccountReady(Corridor corridor) =>
      computeIdentityLevel(corridor) >= accountReadyIdentityLevel;

  bool isComplete(Corridor corridor) =>
      computeIdentityLevel(corridor) >= communityReadyIdentityLevel;

  /// Gaps that still block account-ready (Private AI) — never government ID.
  List<String> missingAccountItems(Corridor corridor) {
    final missing = <String>[];
    if (fullLegalName.trim().isEmpty) missing.add('your full legal name');
    if (!emailVerified) missing.add('email verification');

    final isUk = corridor == Corridor.uk;
    final label = isUk ? 'UK' : 'Nigeria';
    final phone = isUk ? resolvedPhoneUk() : resolvedPhoneNg();
    final address = isUk ? resolvedUkAddress() : resolvedNgAddress();
    if (phone.trim().isEmpty) missing.add('$label phone');
    if (address.trim().isEmpty) missing.add('$label address');
    return missing;
  }

  /// Plain-English list of what still blocks 100% for [corridor] (the primary
  /// country). Empty when [isComplete].
  ///
  /// Why: the score only counts the primary country, so a member who filled in
  /// the other country sees no progress and needs to be told what is missing.
  /// Mirrors the checks in [computeIdentityLevel] — keep them in step.
  List<String> missingIdentityItems(Corridor corridor) {
    final missing = missingAccountItems(corridor);
    final isUk = corridor == Corridor.uk;
    if (!(isUk ? ukIdentityDocsOnly() : ngIdentityDocsOnly())) {
      missing.add(
        isUk
            ? 'UK ID type, number and photo'
            : 'Nigeria NIN or passport number with its photo',
      );
    }

    if (secondaryResidenceRequired &&
        missingAccountItems(corridor).isEmpty &&
        primaryIdentityComplete(corridor)) {
      final secondary = secondaryCorridor(corridor);
      if (!secondaryIdentityComplete(corridor)) {
        missing.add(
          secondary == Corridor.uk
              ? 'UK ID type, number and photo (secondary country)'
              : 'Nigeria NIN or passport number with its photo '
                  '(secondary country)',
        );
      }
    }
    return missing;
  }

  static String? _gapSentenceFor(List<String> missing, Corridor corridor) {
    if (missing.isEmpty) return null;
    final country = corridor == Corridor.uk ? 'United Kingdom' : 'Nigeria';
    final list = missing.length == 1
        ? missing.first
        : '${missing.sublist(0, missing.length - 1).join(', ')} and '
            '${missing.last}';
    return 'Your primary country is $country, so these still need finishing: '
        '$list.';
  }

  /// Account-ready gaps for Private AI prompts (no ID docs).
  String? accountGapSentence(Corridor corridor) =>
      _gapSentenceFor(missingAccountItems(corridor), corridor);

  /// One sentence for banners and chat: what to finish, naming the primary
  /// country. Null when nothing is missing.
  String? identityGapSentence(Corridor corridor) =>
      _gapSentenceFor(missingIdentityItems(corridor), corridor);

  Map<String, Object?> toFirestore() => {
    'fullLegalName': fullLegalName,
    // Why: `email` is owned by Firebase Auth and written by register /
    // syncEmailFromAuth with a stamp — a plain profile save must not touch it.
    'profilePhotoUrl': profilePhotoUrl,
    'phone': phone,
    'phoneUk': phoneUk,
    'phoneNg': phoneNg,
    'fullAddress': fullAddress,
    'ukFullAddress': ukFullAddress,
    'ngFullAddress': ngFullAddress,
    'addressHouseNumber': addressHouseNumber,
    'addressStreet': addressStreet,
    'addressLine2': addressLine2,
    'addressCity': addressCity,
    'addressRegion': addressRegion,
    'addressPostalCode': addressPostalCode,
    if (addressLat != null) 'addressLat': addressLat,
    if (addressLng != null) 'addressLng': addressLng,
    'savedListingIds': savedListingIds,
    'addressCountry': addressCountry?.name,
    'emailVerified': emailVerified,
    'ukIdType': ukIdType?.name,
    'ukIdNumber': ukIdNumber,
    'ukIdImageUrl': ukIdImageUrl,
    'nin': nin,
    'ninImageUrl': ninImageUrl,
    'passportNumber': passportNumber,
    'passportImageUrl': passportImageUrl,
    'preferredCompanion': preferredCompanion.name,
    'notificationsEnabled': notificationsEnabled,
    'emailNotificationsEnabled': emailNotificationsEnabled,
    'notificationVibrationEnabled': notificationVibrationEnabled,
    'messageNotificationSoundId': messageNotificationSoundId,
    'systemNotificationSoundId': systemNotificationSoundId,
    'alarmNotificationSoundId': alarmNotificationSoundId,
    'aiAppAgencyEnabled': aiAppAgencyEnabled,
    'emailLoginOtpEnabled': emailLoginOtpEnabled,
    'signInSecurityMethod': signInSecurityMethod.firestoreValue,
    'staffJobTitle': staffJobTitle,
    'staffDepartment': staffDepartment,
    'staffDepartmentId': staffDepartmentId,
    'staffTeam': staffTeam,
    'staffTeamId': staffTeamId,
    'shellTourComplete': shellTourComplete,
    'secondaryResidenceRequired': secondaryResidenceRequired,
    // Why: clients persist pins; reputation.points must stay Functions-owned
    // (rules block client writes to `reputation` — see firestore.rules).
    // Why: Badges of honour are the full public collection (not a 3-pin shelf).
    'pinnedBadgeIds': pinnedBadgeIds.take(24).toList(),
    'reputationBadgeIds': reputationBadgeIds,
    'profileAccent': profileAccent,
    'mentorshipListingActive': mentorshipListingActive,
    'mentorshipTitle': mentorshipTitle,
    'mentorshipRateLabel': mentorshipRateLabel,
    'mentorshipBlurb': mentorshipBlurb,
  };

  factory UserProfile.fromFirestore(Map<String, dynamic> data, {String? uid}) {
    final companionName = data['preferredCompanion'] as String?;
    final planName = data['planTier'] as String?;
    final ukTypeName = data['ukIdType'] as String?;
    final addressCountryName = data['addressCountry'] as String?;
    final legacyPhone = (data['phone'] as String?) ?? '';
    var phoneUk = (data['phoneUk'] as String?) ?? '';
    var phoneNg = (data['phoneNg'] as String?) ?? '';
    // Why: older profiles only had one phone — split by dial code once.
    if (phoneUk.isEmpty && phoneNg.isEmpty && legacyPhone.isNotEmpty) {
      final dial = PhoneDialCode.detect(legacyPhone);
      if (dial == PhoneDialCode.uk) {
        phoneUk = legacyPhone;
      } else if (dial == PhoneDialCode.nigeria) {
        phoneNg = legacyPhone;
      }
    }
    final legacyAddress = (data['fullAddress'] as String?) ?? '';
    var ukFullAddress = (data['ukFullAddress'] as String?) ?? '';
    var ngFullAddress = (data['ngFullAddress'] as String?) ?? '';
    if (ukFullAddress.isEmpty &&
        ngFullAddress.isEmpty &&
        legacyAddress.isNotEmpty) {
      if (addressCountryName == 'nigeria') {
        ngFullAddress = legacyAddress;
      } else {
        ukFullAddress = legacyAddress;
      }
    }
    return UserProfile(
      uid: uid ?? data['uid'] as String?,
      fullLegalName: (data['fullLegalName'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      profilePhotoUrl: (data['profilePhotoUrl'] as String?) ?? '',
      phone: legacyPhone,
      phoneUk: phoneUk,
      phoneNg: phoneNg,
      fullAddress: legacyAddress,
      ukFullAddress: ukFullAddress,
      ngFullAddress: ngFullAddress,
      addressHouseNumber: (data['addressHouseNumber'] as String?) ?? '',
      addressStreet: (data['addressStreet'] as String?) ?? '',
      addressLine2: (data['addressLine2'] as String?) ?? '',
      addressCity: (data['addressCity'] as String?) ?? '',
      addressRegion: (data['addressRegion'] as String?) ?? '',
      addressPostalCode: (data['addressPostalCode'] as String?) ?? '',
      addressLat: (data['addressLat'] as num?)?.toDouble(),
      addressLng: (data['addressLng'] as num?)?.toDouble(),
      savedListingIds: _stringList(data['savedListingIds']),
      addressCountry: addressCountryName == 'nigeria'
          ? AddressCountry.nigeria
          : addressCountryName == 'uk'
          ? AddressCountry.uk
          : null,
      emailVerified: data['emailVerified'] == true,
      ukIdType: ukTypeName == 'drivingLicence'
          ? UkIdType.drivingLicence
          : ukTypeName == 'passport'
          ? UkIdType.passport
          : null,
      ukIdNumber: (data['ukIdNumber'] as String?) ?? '',
      ukIdImageUrl: (data['ukIdImageUrl'] as String?) ?? '',
      nin: (data['nin'] as String?) ?? '',
      ninImageUrl: (data['ninImageUrl'] as String?) ?? '',
      passportNumber: (data['passportNumber'] as String?) ?? '',
      passportImageUrl: (data['passportImageUrl'] as String?) ?? '',
      preferredCompanion: companionName == 'agency'
          ? GuideCompanion.agency
          : GuideCompanion.general,
      planTier: FeatureFlags.plusForAllUntilPayments
          ? PlanTier.plus
          : planTierFor(
              storedTier: planName,
              planExpiresAt: data['planExpiresAt'],
              now: DateTime.now(),
            ),
      notificationsEnabled: data['notificationsEnabled'] != false,
      // Why: profiles saved before this field existed keep getting email.
      emailNotificationsEnabled: data['emailNotificationsEnabled'] != false,
      // Why: older profiles keep phone vibration + haptics on by default.
      notificationVibrationEnabled:
          data['notificationVibrationEnabled'] != false,
      // Why: missing field means full app agency stays on (product default).
      aiAppAgencyEnabled: data['aiAppAgencyEnabled'] != false,
      // Why: missing field = opt-out so existing members are not surprised.
      emailLoginOtpEnabled: data['emailLoginOtpEnabled'] == true,
      signInSecurityMethod: resolveSignInSecurityMethod(
        stored: data['signInSecurityMethod'] as String?,
        emailLoginOtpEnabled: data['emailLoginOtpEnabled'] == true,
        mfaEnrolledMarker: data['mfaEnrolledAt'] != null,
      ),
      messageNotificationSoundId:
          (data['messageNotificationSoundId'] as String?)?.trim().isNotEmpty ==
                  true
              ? (data['messageNotificationSoundId'] as String).trim()
              : 'tide',
      systemNotificationSoundId:
          (data['systemNotificationSoundId'] as String?)?.trim().isNotEmpty ==
                  true
              ? (data['systemNotificationSoundId'] as String).trim()
              : 'haze',
      alarmNotificationSoundId:
          (data['alarmNotificationSoundId'] as String?)?.trim().isNotEmpty ==
                  true
              ? (data['alarmNotificationSoundId'] as String).trim()
              : 'beacon',
      staffJobTitle: (data['staffJobTitle'] as String?) ?? '',
      staffDepartment: (data['staffDepartment'] as String?) ?? '',
      staffDepartmentId: (data['staffDepartmentId'] as String?) ?? '',
      staffTeam: (data['staffTeam'] as String?) ?? '',
      staffTeamId: (data['staffTeamId'] as String?) ?? '',
      shellTourComplete: data['shellTourComplete'] == true,
      secondaryResidenceRequired: data['secondaryResidenceRequired'] == true,
      reputation: ReputationSnapshot.fromFirestore(
        data['reputation'] is Map
            ? Map<String, dynamic>.from(data['reputation'] as Map)
            : null,
      ),
      pinnedBadgeIds: _stringList(data['pinnedBadgeIds']),
      reputationBadgeIds: _stringList(data['reputationBadgeIds']),
      profileAccent: (data['profileAccent'] as String?) ?? 'standard',
      mentorshipListingActive: data['mentorshipListingActive'] == true,
      mentorshipTitle: (data['mentorshipTitle'] as String?) ?? '',
      mentorshipRateLabel: (data['mentorshipRateLabel'] as String?) ?? '',
      mentorshipBlurb: (data['mentorshipBlurb'] as String?) ?? '',
      fieldMeta: _fieldMetaFrom(data['fieldMeta']),
    );
  }

  static Map<String, FieldMeta> _fieldMetaFrom(dynamic raw) {
    if (raw is! Map) return const {};
    final out = <String, FieldMeta>{};
    raw.forEach((key, value) {
      final meta = FieldMeta.fromRaw(value);
      if (meta != null) out['$key'] = meta;
    });
    return out;
  }

  static List<String> _stringList(dynamic raw) {
    if (raw is! List) return [];
    return raw.map((e) => '$e').where((s) => s.isNotEmpty).toList();
  }

  UserProfile copyWith({
    String? uid,
    String? fullLegalName,
    String? email,
    String? profilePhotoUrl,
    String? phone,
    String? phoneUk,
    String? phoneNg,
    String? fullAddress,
    String? ukFullAddress,
    String? ngFullAddress,
    String? addressHouseNumber,
    String? addressStreet,
    String? addressLine2,
    String? addressCity,
    String? addressRegion,
    String? addressPostalCode,
    double? addressLat,
    double? addressLng,
    List<String>? savedListingIds,
    AddressCountry? addressCountry,
    bool clearAddressCoords = false,
    bool? emailVerified,
    UkIdType? ukIdType,
    String? ukIdNumber,
    String? ukIdImageUrl,
    String? nin,
    String? ninImageUrl,
    String? passportNumber,
    String? passportImageUrl,
    GuideCompanion? preferredCompanion,
    PlanTier? planTier,
    bool? notificationsEnabled,
    bool? emailNotificationsEnabled,
    bool? notificationVibrationEnabled,
    bool? aiAppAgencyEnabled,
    bool? emailLoginOtpEnabled,
    SignInSecurityMethod? signInSecurityMethod,
    String? messageNotificationSoundId,
    String? systemNotificationSoundId,
    String? alarmNotificationSoundId,
    String? staffJobTitle,
    String? staffDepartment,
    String? staffDepartmentId,
    String? staffTeam,
    String? staffTeamId,
    bool? shellTourComplete,
    bool? secondaryResidenceRequired,
    ReputationSnapshot? reputation,
    List<String>? pinnedBadgeIds,
    List<String>? reputationBadgeIds,
    String? profileAccent,
    bool? mentorshipListingActive,
    String? mentorshipTitle,
    String? mentorshipRateLabel,
    String? mentorshipBlurb,
    Map<String, FieldMeta>? fieldMeta,
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      fullLegalName: fullLegalName ?? this.fullLegalName,
      email: email ?? this.email,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      phone: phone ?? this.phone,
      phoneUk: phoneUk ?? this.phoneUk,
      phoneNg: phoneNg ?? this.phoneNg,
      fullAddress: fullAddress ?? this.fullAddress,
      ukFullAddress: ukFullAddress ?? this.ukFullAddress,
      ngFullAddress: ngFullAddress ?? this.ngFullAddress,
      addressHouseNumber: addressHouseNumber ?? this.addressHouseNumber,
      addressStreet: addressStreet ?? this.addressStreet,
      addressLine2: addressLine2 ?? this.addressLine2,
      addressCity: addressCity ?? this.addressCity,
      addressRegion: addressRegion ?? this.addressRegion,
      addressPostalCode: addressPostalCode ?? this.addressPostalCode,
      addressLat: clearAddressCoords ? null : (addressLat ?? this.addressLat),
      addressLng: clearAddressCoords ? null : (addressLng ?? this.addressLng),
      savedListingIds: savedListingIds ?? this.savedListingIds,
      addressCountry: addressCountry ?? this.addressCountry,
      emailVerified: emailVerified ?? this.emailVerified,
      ukIdType: ukIdType ?? this.ukIdType,
      ukIdNumber: ukIdNumber ?? this.ukIdNumber,
      ukIdImageUrl: ukIdImageUrl ?? this.ukIdImageUrl,
      nin: nin ?? this.nin,
      ninImageUrl: ninImageUrl ?? this.ninImageUrl,
      passportNumber: passportNumber ?? this.passportNumber,
      passportImageUrl: passportImageUrl ?? this.passportImageUrl,
      preferredCompanion: preferredCompanion ?? this.preferredCompanion,
      planTier: planTier ?? this.planTier,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      emailNotificationsEnabled:
          emailNotificationsEnabled ?? this.emailNotificationsEnabled,
      notificationVibrationEnabled: notificationVibrationEnabled ??
          this.notificationVibrationEnabled,
      aiAppAgencyEnabled: aiAppAgencyEnabled ?? this.aiAppAgencyEnabled,
      emailLoginOtpEnabled: emailLoginOtpEnabled ?? this.emailLoginOtpEnabled,
      signInSecurityMethod:
          signInSecurityMethod ?? this.signInSecurityMethod,
      messageNotificationSoundId:
          messageNotificationSoundId ?? this.messageNotificationSoundId,
      systemNotificationSoundId:
          systemNotificationSoundId ?? this.systemNotificationSoundId,
      alarmNotificationSoundId:
          alarmNotificationSoundId ?? this.alarmNotificationSoundId,
      staffJobTitle: staffJobTitle ?? this.staffJobTitle,
      staffDepartment: staffDepartment ?? this.staffDepartment,
      staffDepartmentId: staffDepartmentId ?? this.staffDepartmentId,
      staffTeam: staffTeam ?? this.staffTeam,
      staffTeamId: staffTeamId ?? this.staffTeamId,
      shellTourComplete: shellTourComplete ?? this.shellTourComplete,
      secondaryResidenceRequired:
          secondaryResidenceRequired ?? this.secondaryResidenceRequired,
      reputation: reputation ?? this.reputation,
      pinnedBadgeIds: pinnedBadgeIds ?? this.pinnedBadgeIds,
      reputationBadgeIds: reputationBadgeIds ?? this.reputationBadgeIds,
      profileAccent: profileAccent ?? this.profileAccent,
      mentorshipListingActive:
          mentorshipListingActive ?? this.mentorshipListingActive,
      mentorshipTitle: mentorshipTitle ?? this.mentorshipTitle,
      mentorshipRateLabel: mentorshipRateLabel ?? this.mentorshipRateLabel,
      mentorshipBlurb: mentorshipBlurb ?? this.mentorshipBlurb,
      fieldMeta: fieldMeta ?? this.fieldMeta,
    );
  }
}

/// Legacy registration step markers (account now created in onboarding;
/// remaining identity is completed on Profile).
enum RegistrationChatStep {
  idle,
  legalName,
  email,
  password,
  awaitOtp,
  phone,
  address,
  ukIdType,
  ukIdNumber,
  ukIdImage,
  ngNin,
  ngNinImage,
  ngPassport,
  ngPassportImage,
  complete,
}
