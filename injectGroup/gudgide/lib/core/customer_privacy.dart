/// Role-scoped customer CRM visibility for Admin (App Store / privacy gate).
///
/// Why: Super admin needs full registration detail for support overrides.
/// Regular staff must operate on product stats only — no email, phone, address,
/// government IDs, legal name, or profile photo — so App Store review and
/// day-to-day CS do not expose member PII in the staff console.
library;

import 'package:gudgide/core/admin_privileges.dart';

/// Whether the signed-in Admin may view personal registration fields.
///
/// Super admin always can. Staff need the [AdminPrivilege.customerPii] grant.
bool customerCanViewPersonalDetails(
  Iterable<String> roles, {
  Iterable<String> privileges = const [],
}) {
  final roleSet = roles.map((r) => r.trim()).toSet();
  if (roleSet.contains('superAdmin')) return true;
  return hasAdminPrivilege(privileges, AdminPrivilege.customerPii);
}

/// Stable opaque staff-facing member code (never the raw Firebase uid).
String customerOpaqueCode(String uid) {
  final id = uid.trim();
  if (id.isEmpty) return 'M-????';
  final h = id.hashCode.abs().toRadixString(36).toUpperCase().padLeft(4, '0');
  return 'M-${h.substring(0, 4)}';
}

/// Fields that are personal / registration PII (super-admin only in CRM UI).
abstract final class CustomerPersonalField {
  static const fullLegalName = 'fullLegalName';
  static const email = 'email';
  static const profilePhotoUrl = 'profilePhotoUrl';
  static const phone = 'phone';
  static const phoneUk = 'phoneUk';
  static const phoneNg = 'phoneNg';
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

  static const Set<String> all = {
    fullLegalName,
    email,
    profilePhotoUrl,
    phone,
    phoneUk,
    phoneNg,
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

/// Presentation helpers for list / subtitle lines.
abstract final class CustomerDisplay {
  /// Title for directory rows and AppBar.
  static String title({
    required bool canViewPersonalDetails,
    required String uid,
    String fullLegalName = '',
    String email = '',
  }) {
    if (canViewPersonalDetails) {
      final n = fullLegalName.trim();
      if (n.isNotEmpty) return n;
      final e = email.trim();
      if (e.isNotEmpty) return e;
    }
    return 'Customer ${customerOpaqueCode(uid)}';
  }

  /// Subtitle without leaking PII to staff.
  static String subtitle({
    required bool canViewPersonalDetails,
    required String uid,
    String email = '',
    String planTier = 'free',
    String corridor = '',
    bool emailVerified = false,
  }) {
    final plan = planTier.trim().toLowerCase() == 'plus' ? 'Plus' : 'Free';
    final corridorLabel = corridor.trim().isEmpty
        ? null
        : corridor.trim().toUpperCase();
    if (canViewPersonalDetails) {
      final parts = <String>[
        if (email.trim().isNotEmpty) email.trim(),
        emailVerified ? 'verified' : 'unverified',
        plan,
        ?corridorLabel,
      ];
      return parts.join(' · ');
    }
    final parts = <String>[
      customerOpaqueCode(uid),
      plan,
      ?corridorLabel,
      emailVerified ? 'email verified' : 'email unverified',
    ];
    return parts.join(' · ');
  }

  static bool mayShow(String field, {required bool canViewPersonalDetails}) {
    if (CustomerPersonalField.all.contains(field)) {
      return canViewPersonalDetails;
    }
    return true;
  }
}
