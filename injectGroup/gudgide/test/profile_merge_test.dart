import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/profile_merge.dart';
import 'package:gudgide/core/user_profile.dart';

void main() {
  test('fills empty profile fields from form values', () {
    final merged = ProfileMerge.apply(
      UserProfile(fullLegalName: 'Ada'),
      phone: '+447700900123',
      addressHouseNumber: '10',
      addressStreet: 'Downing Street',
      addressCity: 'London',
      addressPostalCode: 'SW1A 2AA',
    );
    expect(merged.fullLegalName, 'Ada');
    expect(merged.phone, '+447700900123');
    expect(merged.addressHouseNumber, '10');
    expect(merged.fullAddress, '10 Downing Street, London, SW1A 2AA');
  });

  test('replaces mismatched non-empty values', () {
    final merged = ProfileMerge.apply(
      UserProfile(phone: '+447700900000'),
      phone: '+447700900123',
    );
    expect(merged.phone, '+447700900123');
  });

  test('empty incoming does not clear existing', () {
    final merged = ProfileMerge.apply(
      UserProfile(phone: '+447700900123'),
      phone: '',
    );
    expect(merged.phone, '+447700900123');
  });
}
