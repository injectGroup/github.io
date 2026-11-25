/// Role-scoped customer CRM visibility for Admin (App Store / privacy gate).
///
/// Why: Contact PII (email/name/phone) and identity PII (docs/address/photo)
/// are separate privileges. Ops-safe fields need only `customers`.
library;

import 'package:gudgide/core/admin_privileges.dart';

/// Super admin or [AdminPrivilege.customerContactPii].
bool customerCanViewContactDetails(
  Iterable<String> roles, {
  Iterable<String> privileges = const [],
}) {
  final roleSet = roles.map((r) => r.trim()).toSet();
  if (roleSet.contains('superAdmin')) return true;
  return hasAdminPrivilege(privileges, AdminPrivilege.customerContactPii);
}

/// Super admin or [AdminPrivilege.customerIdentityPii].
bool customerCanViewIdentityDetails(
  Iterable<String> roles, {
  Iterable<String> privileges = const [],
}) {
  final roleSet = roles.map((r) => r.trim()).toSet();
  if (roleSet.contains('superAdmin')) return true;
  return hasAdminPrivilege(privileges, AdminPrivilege.customerIdentityPii);
}

/// Any personal registration field (contact or identity).
bool customerCanViewPersonalDetails(
  Iterable<String> roles, {
  Iterable<String> privileges = const [],
}) {
  return customerCanViewContactDetails(roles, privileges: privileges) ||
      customerCanViewIdentityDetails(roles, privileges: privileges);
}

/// Stable opaque staff-facing member code (never the raw Firebase uid).
String customerOpaqueCode(String uid) {
  final id = uid.trim();
  if (id.isEmpty) return 'M-????';
  final h = id.hashCode.abs().toRadixString(36).toUpperCase().padLeft(4, '0');
  return 'M-${h.substring(0, 4)}';
}

/// Contact-layer personal fields.
abstract final class CustomerContactField {
  static const fullLegalName = 'fullLegalName';
  static const email = 'email';
  static const phone = 'phone';
  static const phoneUk = 'phoneUk';
  static const phoneNg = 'phoneNg';

  static const Set<String> all = {
    fullLegalName,
    email,
    phone,
    phoneUk,
    phoneNg,
  };
}

/// Identity-document / address / photo layer.
abstract final class CustomerIdentityField {
  static const profilePhotoUrl = 'profilePhotoUrl';
  static const fullAddress = 'fullAddress';
  static const ukFullAddress = 'ukFullAddress';
  static const ngFullAddress = 'ngFullAddress';
  static const addressParts = 'addressParts';
  static const nin = 'nin';
  static const ninImageUrl = 'ninImageUrl';
  static const passportNumber = 'passportNumber';
  static const passportImageUrl = 'passportImageUrl';
  static const ukIdNumber = 'ukIdNumber';
  static const ukIdImageUrl = 'ukIdImageUrl';
  static const ukIdType = 'ukIdType';
  static const dateOfBirth = 'dateOfBirth';

  static const Set<String> all = {
    profilePhotoUrl,
    fullAddress,
    ukFullAddress,
    ngFullAddress,
    addressParts,
    nin,
    ninImageUrl,
    passportNumber,
    passportImageUrl,
    ukIdNumber,
    ukIdImageUrl,
    ukIdType,
    dateOfBirth,
  };
}

/// All personal / registration PII fields (union of contact + identity).
abstract final class CustomerPersonalField {
  static const fullLegalName = CustomerContactField.fullLegalName;
  static const email = CustomerContactField.email;
  static const profilePhotoUrl = CustomerIdentityField.profilePhotoUrl;
  static const phone = CustomerContactField.phone;
  static const phoneUk = CustomerContactField.phoneUk;
  static const phoneNg = CustomerContactField.phoneNg;
  static const fullAddress = CustomerIdentityField.fullAddress;
  static const ukFullAddress = CustomerIdentityField.ukFullAddress;
  static const ngFullAddress = CustomerIdentityField.ngFullAddress;
  static const addressParts = CustomerIdentityField.addressParts;
  static const nin = CustomerIdentityField.nin;
  static const ninImageUrl = CustomerIdentityField.ninImageUrl;
  static const passportNumber = CustomerIdentityField.passportNumber;
  static const passportImageUrl = CustomerIdentityField.passportImageUrl;
  static const ukIdNumber = CustomerIdentityField.ukIdNumber;
  static const ukIdImageUrl = CustomerIdentityField.ukIdImageUrl;
  static const ukIdType = CustomerIdentityField.ukIdType;

  static final Set<String> all = {
    ...CustomerContactField.all,
    ...CustomerIdentityField.all,
  };
}

/// Ops-safe fields staff may see on directory + customer profile.
abstract final class CustomerOpsField {
  static const planTier = 'planTier';
  static const emailVerified = 'emailVerified';
  static const corridor = 'corridor';
  static const pathway = 'pathway';
  static const readinessStage = 'readinessStage';
  static const identityLevel = 'identityLevel';
  static const banned = 'banned';
  static const banStrikes = 'banStrikes';
  static const accountStatus = 'accountStatus';
  static const createdAt = 'createdAt';
  static const journeyActiveStage = 'journeyActiveStage';
  static const openFlags = 'openFlags';
  static const openEscalations = 'openEscalations';
  static const openFeedback = 'openFeedback';
  static const reputationPoints = 'reputationPoints';
  static const opaqueCode = 'opaqueCode';
}

/// Privilege-aware one-line briefing from a denormalised ticket `user` map.
///
/// Why: escalations and feedback store contact fields for ops email; staff
/// without contact PII must only see ops-safe corridor / plan / identity lines.
abstract final class CustomerTicketSummary {
  static String fromUserMap(
    Map<String, dynamic>? user, {
    required bool canViewPersonalDetails,
    String uid = '',
  }) {
    if (user == null || user.isEmpty) {
      return uid.trim().isEmpty ? '' : 'Member';
    }
    final memberUid = '${user['uid'] ?? uid}'.trim();
    final corridor = '${user['corridor'] ?? ''}'.trim();
    final pathway = '${user['pathway'] ?? ''}'.trim();
    final readiness = '${user['readinessStage'] ?? ''}'.trim();
    final plan = '${user['planTier'] ?? 'free'}'.trim().toLowerCase() == 'plus'
        ? 'Plus'
        : 'Free';
    final identityRaw = user['identityLevel'];
    final identity = identityRaw is num
        ? 'identity ${identityRaw.round()}%'
        : null;

    if (canViewPersonalDetails) {
      final name = '${user['fullLegalName'] ?? ''}'.trim();
      final email = '${user['email'] ?? ''}'.trim();
      final phone = '${user['phone'] ?? user['phoneUk'] ?? user['phoneNg'] ?? ''}'
          .trim();
      return [
        if (name.isNotEmpty) name,
        if (email.isNotEmpty) email,
        if (phone.isNotEmpty) phone,
        if (corridor.isNotEmpty) 'corridor $corridor',
        if (pathway.isNotEmpty) 'pathway $pathway',
        if (readiness.isNotEmpty) readiness,
        ?identity,
        plan,
      ].join(' · ');
    }

    // Why: ticket briefings for ops staff lead with plan/corridor — not M-codes.
    return [
      plan,
      if (corridor.isNotEmpty) corridor.toUpperCase(),
      if (pathway.isNotEmpty) pathway,
      if (readiness.isNotEmpty) readiness,
      ?identity,
      if (memberUid.isEmpty && corridor.isEmpty && pathway.isEmpty) 'Member',
    ].join(' · ');
  }
}

/// Presentation helpers for list / subtitle lines.
abstract final class CustomerDisplay {
  /// Human plan label for cards (Plus / Free).
  static String planLabel(String planTier) =>
      planTier.trim().toLowerCase() == 'plus' ? 'Plus' : 'Free';

  /// Human corridor label (uppercased) or em dash when unknown.
  static String corridorLabel(String corridor) {
    final c = corridor.trim();
    return c.isEmpty ? '—' : c.toUpperCase();
  }

  /// Ops-safe member title — never a Firebase uid or opaque M-code.
  ///
  /// Why: humans scan plan/corridor; opaque codes are for search / deep links.
  static String opsTitle({
    String planTier = 'free',
    String corridor = '',
    String pathway = '',
  }) {
    final plan = planLabel(planTier);
    final corr = corridor.trim().isEmpty ? null : corridor.trim().toUpperCase();
    final path = pathway.trim().isEmpty ? null : pathway.trim();
    return [plan, ?corr, ?path].join(' · ');
  }

  /// Title for directory rows and AppBar.
  ///
  /// Why: contact name/email only when privileged. Ops titles use plan/corridor
  /// — never a Firebase uid or opaque M-code.
  static String title({
    required bool canViewPersonalDetails,
    required String uid,
    String fullLegalName = '',
    String email = '',
    String planTier = 'free',
    String corridor = '',
    String pathway = '',
  }) {
    if (canViewPersonalDetails) {
      final n = fullLegalName.trim();
      if (n.isNotEmpty) return n;
      final e = email.trim();
      if (e.isNotEmpty) return e;
      return 'Member';
    }
    // uid kept in signature for call-site stability; humans never see it here.
    return opsTitle(
      planTier: planTier,
      corridor: corridor,
      pathway: pathway,
    );
  }

  /// Subtitle without leaking PII or machine ids to staff.
  static String subtitle({
    required bool canViewPersonalDetails,
    required String uid,
    String email = '',
    String planTier = 'free',
    String corridor = '',
    bool emailVerified = false,
  }) {
    final plan = planLabel(planTier);
    final corridorPart = corridor.trim().isEmpty
        ? null
        : corridor.trim().toUpperCase();
    if (canViewPersonalDetails) {
      final parts = <String>[
        if (email.trim().isNotEmpty) email.trim(),
        emailVerified ? 'verified' : 'unverified',
        plan,
        ?corridorPart,
      ];
      return parts.join(' · ');
    }
    // Why: opaque codes stay out of the subtitle — plan/corridor are enough.
    final parts = <String>[
      plan,
      ?corridorPart,
      emailVerified ? 'email verified' : 'email unverified',
    ];
    return parts.join(' · ');
  }

  static bool mayShow(
    String field, {
    required bool canViewContact,
    required bool canViewIdentity,
  }) {
    if (CustomerContactField.all.contains(field)) return canViewContact;
    if (CustomerIdentityField.all.contains(field)) return canViewIdentity;
    return true;
  }

  /// Backward-compatible helper when only a combined flag is available.
  static bool mayShowLegacy(
    String field, {
    required bool canViewPersonalDetails,
  }) {
    if (CustomerPersonalField.all.contains(field)) {
      return canViewPersonalDetails;
    }
    return true;
  }
}
