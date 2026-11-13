import 'package:gudgide/core/constants.dart';
import 'package:gudgide/services/companion_router.dart';

/// Government ID type collected for UK corridor users.
enum UkIdType { drivingLicence, passport }

/// Paid plan tier for Plus / advisor billing.
enum PlanTier { free, plus }

/// Which country the user's contact address is in (independent of corridor).
enum AddressCountry { uk, nigeria }

/// Customer profile — registration + corridor identity (persisted to Firestore).
class UserProfile {
  UserProfile({
    this.uid,
    this.fullLegalName = '',
    this.email = '',
    this.phone = '',
    this.fullAddress = '',
    this.addressCountry,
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
  });

  String? uid;
  String fullLegalName;
  String email;
  String phone;
  String fullAddress;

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
  PlanTier planTier;
  bool notificationsEnabled;

  bool get hasAccountBasics =>
      fullLegalName.trim().isNotEmpty &&
      email.trim().isNotEmpty &&
      emailVerified;

  bool get hasContact =>
      phone.trim().isNotEmpty && fullAddress.trim().isNotEmpty;

  bool ukIdentityComplete() {
    final hasId = ukIdNumber.trim().isNotEmpty && ukIdImageUrl.trim().isNotEmpty;
    return ukIdType != null && hasId && hasContact;
  }

  bool ngIdentityComplete() {
    return nin.trim().isNotEmpty &&
        ninImageUrl.trim().isNotEmpty &&
        passportNumber.trim().isNotEmpty &&
        passportImageUrl.trim().isNotEmpty &&
        hasContact;
  }

  bool identityDocsComplete(Corridor corridor) =>
      corridor == Corridor.uk ? ukIdentityComplete() : ngIdentityComplete();

  /// 0–100 progress used to gate community chat and menus.
  int computeIdentityLevel(Corridor corridor) {
    var level = 0;
    if (fullLegalName.trim().isNotEmpty) level = 20;
    if (email.trim().isNotEmpty && uid != null) level = 40;
    if (emailVerified) level = 60;
    if (hasContact) level = 80;
    if (identityDocsComplete(corridor)) level = 100;
    return level;
  }

  bool isComplete(Corridor corridor) => computeIdentityLevel(corridor) >= 100;

  Map<String, Object?> toFirestore() => {
        'fullLegalName': fullLegalName,
        'email': email,
        'phone': phone,
        'fullAddress': fullAddress,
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
        'planTier': planTier.name,
        'notificationsEnabled': notificationsEnabled,
      };

  factory UserProfile.fromFirestore(Map<String, dynamic> data, {String? uid}) {
    final companionName = data['preferredCompanion'] as String?;
    final planName = data['planTier'] as String?;
    final ukTypeName = data['ukIdType'] as String?;
    final addressCountryName = data['addressCountry'] as String?;
    return UserProfile(
      uid: uid ?? data['uid'] as String?,
      fullLegalName: (data['fullLegalName'] as String?) ?? '',
      email: (data['email'] as String?) ?? '',
      phone: (data['phone'] as String?) ?? '',
      fullAddress: (data['fullAddress'] as String?) ?? '',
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
      planTier: planName == 'plus' ? PlanTier.plus : PlanTier.free,
      notificationsEnabled: data['notificationsEnabled'] != false,
    );
  }

  UserProfile copyWith({
    String? uid,
    String? fullLegalName,
    String? email,
    String? phone,
    String? fullAddress,
    AddressCountry? addressCountry,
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
  }) {
    return UserProfile(
      uid: uid ?? this.uid,
      fullLegalName: fullLegalName ?? this.fullLegalName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      fullAddress: fullAddress ?? this.fullAddress,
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
