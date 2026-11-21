import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/user_profile.dart';

/// Why a member is leaving. [code] values mirror `DELETION_REASONS` in
/// functions/lib/deletionSurvey.js — the callable rejects unknown codes.
enum DeletionReason {
  gotWhatINeeded('got_what_i_needed', 'I got what I needed'),
  notUseful('not_useful', 'It was not useful for me'),
  hardToUse('hard_to_use', 'It was hard to use'),
  tooExpensive('too_expensive', 'It costs too much'),
  privacy('privacy', 'I am worried about my privacy'),
  poorSupport('poor_support', 'I had a poor support experience'),
  other('other', 'Something else');

  const DeletionReason(this.code, this.label);

  final String code;
  final String label;
}

/// How the gudgide team follows up before the account is erased.
enum DeletionContactPreference { phone, email }

/// Exit survey + follow-up choice sent with the deletion request.
class DeletionSurvey {
  const DeletionSurvey({
    required this.reason,
    required this.contactPreference,
    this.detail = '',
    this.phone = '',
    this.hasComplaint = false,
  });

  final DeletionReason reason;
  final DeletionContactPreference contactPreference;
  final String detail;

  /// E.164 number to call. Empty when the profile number should be used, or
  /// when the member chose email.
  final String phone;

  /// When true, Admin treats this as a red priority complaint deletion.
  final bool hasComplaint;

  Map<String, dynamic> toCallablePayload() => {
        'reasonCode': reason.code,
        if (detail.trim().isNotEmpty) 'reasonDetail': detail.trim(),
        'contactPreference': contactPreference.name,
        'hasComplaint': hasComplaint,
        if (contactPreference == DeletionContactPreference.phone &&
            phone.isNotEmpty)
          'phone': phone,
      };
}

/// The number we would call from the profile, preferring the member's corridor.
String phoneOnFile(UserProfile profile, Corridor corridor) {
  final corridorFirst = corridor == Corridor.uk
      ? [profile.resolvedPhoneUk(), profile.resolvedPhoneNg()]
      : [profile.resolvedPhoneNg(), profile.resolvedPhoneUk()];
  for (final candidate in [...corridorFirst, profile.phone]) {
    if (candidate.trim().isNotEmpty) return candidate.trim();
  }
  return '';
}

/// Last three digits, so the screen can say which number we hold without
/// printing it in full.
String phoneTail(String phone) {
  final digits = phone.replaceAll(RegExp(r'\D'), '');
  return digits.length <= 3 ? digits : digits.substring(digits.length - 3);
}
