import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/deletion_survey.dart';
import 'package:gudgide/core/user_profile.dart';

void main() {
  test('call survey sends the reason, trimmed detail and typed number', () {
    const survey = DeletionSurvey(
      reason: DeletionReason.tooExpensive,
      detail: '  Out of budget  ',
      contactPreference: DeletionContactPreference.phone,
      phone: '+447700900123',
    );
    expect(survey.toCallablePayload(), {
      'reasonCode': 'too_expensive',
      'reasonDetail': 'Out of budget',
      'contactPreference': 'phone',
      'phone': '+447700900123',
    });
  });

  test('email survey never sends a phone, and omits empty detail', () {
    const survey = DeletionSurvey(
      reason: DeletionReason.privacy,
      contactPreference: DeletionContactPreference.email,
      phone: '+447700900123',
    );
    expect(survey.toCallablePayload(), {
      'reasonCode': 'privacy',
      'contactPreference': 'email',
    });
  });

  test('reason codes match the callable contract', () {
    // Keep in step with DELETION_REASONS in functions/lib/deletionSurvey.js.
    expect(
      DeletionReason.values.map((r) => r.code),
      [
        'got_what_i_needed',
        'not_useful',
        'hard_to_use',
        'too_expensive',
        'privacy',
        'poor_support',
        'other',
      ],
    );
  });

  test('phoneOnFile prefers the member corridor, then any number', () {
    final profile = UserProfile().copyWith(
      phoneUk: '+447700900123',
      phoneNg: '+2348031234567',
    );
    expect(phoneOnFile(profile, Corridor.uk), '+447700900123');
    expect(phoneOnFile(profile, Corridor.nigeria), '+2348031234567');

    final legacy = UserProfile().copyWith(phone: '+2348031234567');
    expect(phoneOnFile(legacy, Corridor.uk), '+2348031234567');
    expect(phoneOnFile(UserProfile(), Corridor.uk), '');
  });

  test('phoneTail shows at most the last three digits', () {
    expect(phoneTail('+44 7700 900123'), '123');
    expect(phoneTail('12'), '12');
    expect(phoneTail(''), '');
  });
}
