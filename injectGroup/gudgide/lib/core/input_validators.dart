import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/user_profile.dart';

/// Outcome of checking one input value.
enum FieldCheckStatus { neutral, ok, error }

/// Result of an input check — `neutral` means "nothing to say yet" (empty
/// optional field), so the UI shows neither an error nor a success mark.
class FieldCheck {
  const FieldCheck._(this.status, this.message);

  const FieldCheck.neutral() : this._(FieldCheckStatus.neutral, null);
  const FieldCheck.ok([String? message]) : this._(FieldCheckStatus.ok, message);
  const FieldCheck.error(String message)
      : this._(FieldCheckStatus.error, message);

  final FieldCheckStatus status;
  final String? message;

  bool get isOk => status == FieldCheckStatus.ok;
  bool get isError => status == FieldCheckStatus.error;
}

/// Pure format checks shared by every editor so "what was typed is what we
/// asked for" is decided in one place (and unit-tested).
abstract final class InputValidators {
  static const int passwordMinLength = 8;
  static const int passwordMaxLength = 128;

  static const int ninLength = 11;
  static const int ngPassportLength = 9;
  static const int ukDrivingLicenceLength = 16;
  static const int ukPassportLength = 9;
  static const int phoneNationalLength = 10;

  static final RegExp _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final RegExp _personName =
      RegExp(r"^\p{L}[\p{L}\p{M}'’.\- ]*$", unicode: true);
  static final RegExp _ukPostcode =
      RegExp(r'^[A-Z]{1,2}\d[A-Z\d]?\s?\d[A-Z]{2}$', caseSensitive: false);
  static final RegExp _ngPostal = RegExp(r'^\d{6}$');
  static final RegExp _ngPassport = RegExp(r'^[A-Z]\d{8}$');
  static final RegExp _ukPassport = RegExp(r'^\d{9}$');
  // Why: DVLA format — 5 surname chars (9-padded), 6 date digits, 2 initials,
  // an arbitrary digit, 2 check letters. See https://www.gov.uk/driving-licence
  static final RegExp _ukLicence =
      RegExp(r'^[A-Z9]{5}\d{6}[A-Z9]{2}\d[A-Z]{2}$');
  static final RegExp _houseNumber = RegExp(r'^[A-Za-z0-9][A-Za-z0-9\-/ ]{0,9}$');
  static final RegExp _addressText =
      RegExp(r"^[\p{L}\p{N}][\p{L}\p{M}\p{N}'’.,\-/& ]*$", unicode: true);
  static final RegExp _placeName =
      RegExp(r"^\p{L}[\p{L}\p{M}'’.\- ]*$", unicode: true);

  static String normalizeEmail(String raw) => raw.trim().toLowerCase();

  static bool looksLikeEmail(String raw) {
    final value = raw.trim();
    return value.length <= 254 && _email.hasMatch(value);
  }

  static FieldCheck email(String raw, {bool required = true}) {
    final value = raw.trim();
    if (value.isEmpty) {
      return required
          ? const FieldCheck.error('Enter your email address')
          : const FieldCheck.neutral();
    }
    if (!looksLikeEmail(value)) {
      return const FieldCheck.error(
        'Enter a valid email, like name@example.com',
      );
    }
    return const FieldCheck.ok('Email looks good');
  }

  /// Rules for a NEW password (sign-up and change-password).
  static FieldCheck newPassword(
    String raw, {
    String? email,
    String? currentPassword,
  }) {
    if (raw.isEmpty) return const FieldCheck.error('Enter a password');
    if (raw.length < passwordMinLength) {
      return const FieldCheck.error(
        'Use at least $passwordMinLength characters',
      );
    }
    if (raw.length > passwordMaxLength) {
      return const FieldCheck.error('Password is too long');
    }
    if (!RegExp(r'[A-Za-z]').hasMatch(raw) || !RegExp(r'\d').hasMatch(raw)) {
      return const FieldCheck.error('Include at least one letter and one number');
    }
    final mail = email?.trim().toLowerCase() ?? '';
    if (mail.isNotEmpty && raw.toLowerCase() == mail) {
      return const FieldCheck.error('Password cannot be your email');
    }
    if (currentPassword != null &&
        currentPassword.isNotEmpty &&
        raw == currentPassword) {
      return const FieldCheck.error(
        'New password must be different from the current one',
      );
    }
    return const FieldCheck.ok('Strong enough');
  }

  static FieldCheck currentPassword(String raw) => raw.isEmpty
      ? const FieldCheck.error('Enter your current password')
      : const FieldCheck.ok();

  static FieldCheck confirmPassword(String raw, String original) {
    if (raw.isEmpty) return const FieldCheck.error('Re-enter the new password');
    if (raw != original) return const FieldCheck.error('Passwords do not match');
    return const FieldCheck.ok('Passwords match');
  }

  /// One name part (first or last name).
  static FieldCheck personName(String raw, {String label = 'Name'}) {
    final value = raw.trim();
    if (value.isEmpty) return FieldCheck.error('Enter your ${label.toLowerCase()}');
    if (value.length < 2) {
      return FieldCheck.error('$label must be at least 2 characters');
    }
    if (value.length > 40) return FieldCheck.error('$label is too long');
    if (!_personName.hasMatch(value)) {
      return FieldCheck.error('$label can only contain letters, - and \'');
    }
    return const FieldCheck.ok();
  }

  /// Full legal name — at least two name parts, letters only.
  static FieldCheck fullLegalName(String raw) {
    final value = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (value.isEmpty) return const FieldCheck.error('Enter your full legal name');
    if (value.length > 80) return const FieldCheck.error('Name is too long');
    if (!_personName.hasMatch(value)) {
      return const FieldCheck.error(
        'Use letters only (hyphens and apostrophes are fine)',
      );
    }
    if (!value.contains(' ')) {
      return const FieldCheck.error('Enter your first and last name');
    }
    return const FieldCheck.ok('Name looks good');
  }

  /// National mobile digits (no country code, no trunk 0).
  static FieldCheck phoneNational(String raw, PhoneDialCode dial) {
    if (raw.isEmpty) return const FieldCheck.error('Enter your phone number');
    if (RegExp(r'\D').hasMatch(raw)) {
      return const FieldCheck.error('Phone numbers can only contain digits');
    }
    if (raw.startsWith('0')) {
      return const FieldCheck.error('Leave out the leading 0');
    }
    if (raw.length != phoneNationalLength) {
      return FieldCheck.error(
        'Enter all $phoneNationalLength digits (${raw.length} so far)',
      );
    }
    final okPrefix = dial == PhoneDialCode.uk
        ? raw.startsWith('7')
        : RegExp(r'^[789]').hasMatch(raw);
    if (!okPrefix) {
      return FieldCheck.error(
        dial == PhoneDialCode.uk
            ? 'UK mobile numbers start with 7'
            : 'Nigerian mobile numbers start with 7, 8 or 9',
      );
    }
    return const FieldCheck.ok('Phone number looks good');
  }

  static FieldCheck nin(String raw) {
    if (raw.isEmpty) return const FieldCheck.error('Enter your NIN');
    if (RegExp(r'\D').hasMatch(raw)) {
      return const FieldCheck.error('NIN can only contain digits');
    }
    if (raw.length != ninLength) {
      return FieldCheck.error(
        'NIN is $ninLength digits (${raw.length} so far)',
      );
    }
    return const FieldCheck.ok('NIN format looks good');
  }

  static FieldCheck ngPassport(String raw) {
    final value = raw.toUpperCase();
    if (value.isEmpty) return const FieldCheck.error('Enter your passport number');
    if (value.length != ngPassportLength) {
      return FieldCheck.error(
        'Passport number is $ngPassportLength characters (${value.length} so far)',
      );
    }
    if (!_ngPassport.hasMatch(value)) {
      return const FieldCheck.error(
        'Nigerian passports are one letter followed by 8 digits',
      );
    }
    return const FieldCheck.ok('Passport number looks good');
  }

  static int ukIdLengthFor(UkIdType? type) =>
      type == UkIdType.passport ? ukPassportLength : ukDrivingLicenceLength;

  static FieldCheck ukIdNumber(String raw, UkIdType? type) {
    final value = raw.toUpperCase();
    if (type == null) return const FieldCheck.error('Choose your ID type first');
    final label = type == UkIdType.passport ? 'passport' : 'driving licence';
    if (value.isEmpty) return FieldCheck.error('Enter your $label number');
    final expected = ukIdLengthFor(type);
    if (value.length != expected) {
      return FieldCheck.error(
        'UK $label numbers are $expected characters (${value.length} so far)',
      );
    }
    final matches = type == UkIdType.passport
        ? _ukPassport.hasMatch(value)
        : _ukLicence.hasMatch(value);
    if (!matches) {
      return FieldCheck.error(
        type == UkIdType.passport
            ? 'UK passport numbers are 9 digits'
            : 'That does not match the UK driving licence format',
      );
    }
    return FieldCheck.ok('${label[0].toUpperCase()}${label.substring(1)} number looks good');
  }

  static FieldCheck postalCode(String raw, AddressCountry country) {
    final value = raw.trim();
    if (country == AddressCountry.uk) {
      if (value.isEmpty) return const FieldCheck.error('Enter your postcode');
      return _ukPostcode.hasMatch(value)
          ? const FieldCheck.ok()
          : const FieldCheck.error('Enter a valid UK postcode, like SW1A 1AA');
    }
    // Why: many Nigerian addresses have no postal code — optional, but if
    // given it must be the 6-digit NIPOST format.
    if (value.isEmpty) return const FieldCheck.neutral();
    return _ngPostal.hasMatch(value)
        ? const FieldCheck.ok()
        : const FieldCheck.error('Nigerian postal codes are 6 digits');
  }

  static FieldCheck houseNumber(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return const FieldCheck.neutral();
    return _houseNumber.hasMatch(value)
        ? const FieldCheck.ok()
        : const FieldCheck.error('Use letters, digits, - or / (max 10)');
  }

  static FieldCheck street(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return const FieldCheck.error('Enter your street');
    if (value.length > 80) return const FieldCheck.error('Street is too long');
    return _addressText.hasMatch(value)
        ? const FieldCheck.ok()
        : const FieldCheck.error('Remove unsupported symbols from the street');
  }

  static FieldCheck addressLine2(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return const FieldCheck.neutral();
    if (value.length > 80) return const FieldCheck.error('Line is too long');
    return _addressText.hasMatch(value)
        ? const FieldCheck.ok()
        : const FieldCheck.error('Remove unsupported symbols');
  }

  static FieldCheck city(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return const FieldCheck.error('Enter your town or city');
    if (value.length > 60) return const FieldCheck.error('Name is too long');
    return _placeName.hasMatch(value)
        ? const FieldCheck.ok()
        : const FieldCheck.error('Use letters only for the town or city');
  }

  /// State / county — required for Nigeria, optional for the UK.
  static FieldCheck region(String raw, AddressCountry country) {
    final value = raw.trim();
    if (value.isEmpty) {
      return country == AddressCountry.nigeria
          ? const FieldCheck.error('Enter your state')
          : const FieldCheck.neutral();
    }
    if (value.length > 60) return const FieldCheck.error('Name is too long');
    return _placeName.hasMatch(value)
        ? const FieldCheck.ok()
        : const FieldCheck.error('Use letters only');
  }

  static FieldCheck registrationCode(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return const FieldCheck.error('Enter the 6-digit code');
    if (digits.length != 6) {
      return FieldCheck.error('The code is 6 digits (${digits.length} so far)');
    }
    return const FieldCheck.ok();
  }

  /// Free text with a length cap (feedback, notes, titles).
  static FieldCheck text(
    String raw, {
    required String label,
    bool required = true,
    int maxLength = 500,
    int minLength = 1,
  }) {
    final value = raw.trim();
    if (value.isEmpty) {
      return required
          ? FieldCheck.error('Enter ${label.toLowerCase()}')
          : const FieldCheck.neutral();
    }
    if (value.length < minLength) {
      return FieldCheck.error('$label must be at least $minLength characters');
    }
    if (value.length > maxLength) {
      return FieldCheck.error('$label is limited to $maxLength characters');
    }
    return const FieldCheck.ok();
  }
}
