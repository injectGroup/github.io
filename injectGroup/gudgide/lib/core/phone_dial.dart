import 'package:gudgide/core/constants.dart';

/// Dial-code shortcuts for diaspora contact numbers (UK + Nigeria).
enum PhoneDialCode {
  uk(code: '+44', flag: '🇬🇧', label: 'United Kingdom', iso2: 'GB'),
  nigeria(code: '+234', flag: '🇳🇬', label: 'Nigeria', iso2: 'NG');

  const PhoneDialCode({
    required this.code,
    required this.flag,
    required this.label,
    required this.iso2,
  });

  final String code;
  final String flag;
  final String label;
  final String iso2;

  String get menuLabel => '$flag  $code  $label';

  static PhoneDialCode fromCorridor(Corridor corridor) =>
      corridor == Corridor.uk ? PhoneDialCode.uk : PhoneDialCode.nigeria;

  /// Detect dial code from a stored E.164 (or loose) phone string.
  static PhoneDialCode? detect(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^\d+]'), '');
    if (digits.startsWith('+44') || digits.startsWith('0044')) {
      return PhoneDialCode.uk;
    }
    if (digits.startsWith('+234') || digits.startsWith('00234')) {
      return PhoneDialCode.nigeria;
    }
    return null;
  }

  /// National part only (no country code); strips a single leading trunk `0`.
  static String nationalNumber(String raw, PhoneDialCode dial) {
    var value = raw.trim();
    if (value.isEmpty) return '';
    value = value.replaceAll(RegExp(r'[\s\-().]'), '');
    if (value.startsWith(dial.code)) {
      value = value.substring(dial.code.length);
    } else if (value.startsWith(dial.code.replaceFirst('+', '00'))) {
      value = value.substring(dial.code.length + 1);
    } else if (value.startsWith('+')) {
      // Different country prefix — keep digits after +CC best-effort.
      final match = RegExp(r'^\+\d{1,3}').firstMatch(value);
      if (match != null) value = value.substring(match.end);
    }
    if (value.startsWith('0')) value = value.substring(1);
    return value.replaceAll(RegExp(r'\D'), '');
  }

  /// Compose E.164: `+44` / `+234` + national digits (no trunk zero).
  static String compose(PhoneDialCode dial, String national) {
    final n = nationalNumber(national, dial);
    if (n.isEmpty) return '';
    return '${dial.code}$n';
  }
}
