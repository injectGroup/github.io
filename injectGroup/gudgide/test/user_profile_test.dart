import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/user_profile.dart';

void main() {
  test('UK identity progress reaches 100 when docs complete', () {
    final profile = UserProfile(
      uid: 'u1',
      fullLegalName: 'Ada Lovelace',
      email: 'ada@example.com',
      emailVerified: true,
      phone: '+447700900123',
      phoneUk: '+447700900123',
      fullAddress: '1 Test Street, London SW1A 1AA',
      ukFullAddress: '1 Test Street, London SW1A 1AA',
      ukIdType: UkIdType.passport,
      ukIdNumber: '123456789',
      ukIdImageUrl: 'https://example.com/id.jpg',
    );
    expect(profile.computeIdentityLevel(Corridor.uk), 100);
    expect(profile.isComplete(Corridor.uk), isTrue);
  });

  test('NG identity requires NIN and passport images', () {
    final profile = UserProfile(
      uid: 'u2',
      fullLegalName: 'Chioma Okeke',
      email: 'chioma@example.com',
      emailVerified: true,
      phone: '+2348012345678',
      phoneNg: '+2348012345678',
      fullAddress: '24 Moleye Street, Yaba, Lagos',
      ngFullAddress: '24 Moleye Street, Yaba, Lagos',
      nin: '12345678901',
      ninImageUrl: 'https://example.com/nin.jpg',
      passportNumber: 'A12345678',
      passportImageUrl: 'https://example.com/pp.jpg',
    );
    expect(profile.computeIdentityLevel(Corridor.nigeria), 100);
    expect(profile.ngIdentityComplete(), isTrue);
  });

  test('email verified without contact stays at 60', () {
    final profile = UserProfile(
      uid: 'u3',
      fullLegalName: 'Test User',
      email: 't@example.com',
      emailVerified: true,
    );
    expect(profile.computeIdentityLevel(Corridor.uk), 60);
  });

  test('addressCountry round-trips through Firestore map', () {
    final profile = UserProfile(
      fullAddress: '10 Downing Street, London',
      addressCountry: AddressCountry.uk,
    );
    final map = profile.toFirestore();
    expect(map['addressCountry'], 'uk');
    final loaded = UserProfile.fromFirestore(Map<String, dynamic>.from(map));
    expect(loaded.addressCountry, AddressCountry.uk);
  });

  test('secondary residence blocks 100 until secondary docs filled', () {
    final profile = UserProfile(
      uid: 'u4',
      fullLegalName: 'Ada Lovelace',
      email: 'ada@example.com',
      emailVerified: true,
      phone: '+447700900123',
      phoneUk: '+447700900123',
      fullAddress: '1 Test Street, London SW1A 1AA',
      ukFullAddress: '1 Test Street, London SW1A 1AA',
      ukIdType: UkIdType.passport,
      ukIdNumber: '123456789',
      ukIdImageUrl: 'https://example.com/id.jpg',
      secondaryResidenceRequired: true,
    );
    expect(profile.computeIdentityLevel(Corridor.uk), 90);
    expect(profile.isComplete(Corridor.uk), isFalse);
  });

  test('legacy phone splits into UK or NG slot on load', () {
    final loaded = UserProfile.fromFirestore({
      'phone': '+2348012345678',
      'fullAddress': '24 Moleye Street, Yaba, Lagos',
      'addressCountry': 'nigeria',
    });
    expect(loaded.phoneNg, '+2348012345678');
    expect(loaded.ngFullAddress, '24 Moleye Street, Yaba, Lagos');
  });

  test('composeFullAddress joins structured parts', () {
    expect(
      UserProfile.composeFullAddress(
        houseNumber: '10',
        street: 'Downing Street',
        line2: '',
        city: 'London',
        region: '',
        postalCode: 'SW1A 2AA',
      ),
      '10 Downing Street, London, SW1A 2AA',
    );
  });
}
