import 'package:gudgide/core/user_profile.dart';

/// Merge form answers into a profile: fill blanks and replace mismatches.
///
/// Why: registration, address finder, and other forms collect the same personal
/// fields; we reconcile into the stored profile instead of leaving gaps.
class ProfileMerge {
  const ProfileMerge._();

  /// Prefer [incoming] when it is non-empty and [current] is empty or different
  /// (case-insensitive trim). Empty incoming never clears an existing value.
  static String reconcileField(String current, String? incoming) {
    final next = incoming?.trim() ?? '';
    if (next.isEmpty) return current;
    if (current.trim().isEmpty) return next;
    if (current.trim().toLowerCase() != next.toLowerCase()) return next;
    return current;
  }

  static UserProfile apply(
    UserProfile current, {
    String? fullLegalName,
    String? email,
    String? phone,
    String? fullAddress,
    String? addressHouseNumber,
    String? addressStreet,
    String? addressLine2,
    String? addressCity,
    String? addressRegion,
    String? addressPostalCode,
    AddressCountry? addressCountry,
    String? ukIdNumber,
    String? nin,
    String? passportNumber,
  }) {
    final house = reconcileField(current.addressHouseNumber, addressHouseNumber);
    final street = reconcileField(current.addressStreet, addressStreet);
    final line2 = reconcileField(current.addressLine2, addressLine2);
    final city = reconcileField(current.addressCity, addressCity);
    final region = reconcileField(current.addressRegion, addressRegion);
    final postal = reconcileField(current.addressPostalCode, addressPostalCode);
    final composed = UserProfile.composeFullAddress(
      houseNumber: house,
      street: street,
      line2: line2,
      city: city,
      region: region,
      postalCode: postal,
    );
    final address = reconcileField(
      current.fullAddress,
      fullAddress?.trim().isNotEmpty == true ? fullAddress : composed,
    );

    return current.copyWith(
      fullLegalName: reconcileField(current.fullLegalName, fullLegalName),
      email: reconcileField(current.email, email),
      phone: reconcileField(current.phone, phone),
      fullAddress: address,
      addressHouseNumber: house,
      addressStreet: street,
      addressLine2: line2,
      addressCity: city,
      addressRegion: region,
      addressPostalCode: postal,
      addressCountry: addressCountry ?? current.addressCountry,
      ukIdNumber: reconcileField(current.ukIdNumber, ukIdNumber),
      nin: reconcileField(current.nin, nin),
      passportNumber: reconcileField(current.passportNumber, passportNumber),
    );
  }
}
