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

  UserProfile ngProfile({
    String nin = '',
    String ninImageUrl = '',
    String passportNumber = '',
    String passportImageUrl = '',
  }) {
    return UserProfile(
      uid: 'u2',
      fullLegalName: 'Chioma Okeke',
      email: 'chioma@example.com',
      emailVerified: true,
      phone: '+2348012345678',
      phoneNg: '+2348012345678',
      fullAddress: '24 Moleye Street, Yaba, Lagos',
      ngFullAddress: '24 Moleye Street, Yaba, Lagos',
      nin: nin,
      ninImageUrl: ninImageUrl,
      passportNumber: passportNumber,
      passportImageUrl: passportImageUrl,
    );
  }

  test('NG identity completes with a NIN and its image', () {
    final profile = ngProfile(
      nin: '12345678901',
      ninImageUrl: 'https://example.com/nin.jpg',
    );
    expect(profile.computeIdentityLevel(Corridor.nigeria), 100);
    expect(profile.ngIdentityComplete(), isTrue);
  });

  test('NG identity completes with a passport and its image', () {
    final profile = ngProfile(
      passportNumber: 'A12345678',
      passportImageUrl: 'https://example.com/pp.jpg',
    );
    expect(profile.computeIdentityLevel(Corridor.nigeria), 100);
    expect(profile.ngIdentityComplete(), isTrue);
  });

  test('NG identity completes when both documents are given', () {
    final profile = ngProfile(
      nin: '12345678901',
      ninImageUrl: 'https://example.com/nin.jpg',
      passportNumber: 'A12345678',
      passportImageUrl: 'https://example.com/pp.jpg',
    );
    expect(profile.ngIdentityComplete(), isTrue);
  });

  test('NG identity needs a photo for the document given', () {
    final numberWithoutPhoto = ngProfile(
      nin: '12345678901',
      passportNumber: 'A12345678',
    );
    expect(numberWithoutPhoto.ngIdentityComplete(), isFalse);
    expect(
      numberWithoutPhoto.computeIdentityLevel(Corridor.nigeria),
      lessThan(100),
    );
  });

  test('email verified without contact stays at 60', () {
    final profile = UserProfile(
      uid: 'u3',
      fullLegalName: 'Test User',
      email: 't@example.com',
      emailVerified: true,
    );
    expect(profile.computeIdentityLevel(Corridor.uk), 60);
    expect(profile.isAccountReady(Corridor.uk), isFalse);
  });

  test('contact without government ID is account-ready at 80', () {
    final profile = UserProfile(
      uid: 'u-account',
      fullLegalName: 'Ada Lovelace',
      email: 'ada@example.com',
      emailVerified: true,
      phoneUk: '+447700900123',
      ukFullAddress: '1 Test Street, London SW1A 1AA',
    );
    expect(profile.computeIdentityLevel(Corridor.uk), 80);
    expect(profile.isAccountReady(Corridor.uk), isTrue);
    expect(profile.isComplete(Corridor.uk), isFalse);
    expect(profile.missingAccountItems(Corridor.uk), isEmpty);
    expect(
      profile.missingIdentityItems(Corridor.uk),
      ['UK ID type, number and photo'],
    );
    expect(profile.accountGapSentence(Corridor.uk), isNull);
    expect(
      profile.identityGapSentence(Corridor.uk),
      contains('UK ID type, number and photo'),
    );
  });

  test('Nigeria details do not count when UK is the primary country', () {
    final profile = ngProfile(
      nin: '12345678901',
      ninImageUrl: 'https://example.com/nin.jpg',
    );
    expect(profile.computeIdentityLevel(Corridor.uk), 80);
    expect(
      profile.missingIdentityItems(Corridor.uk),
      ['UK phone', 'UK address', 'UK ID type, number and photo'],
    );
    expect(
      profile.identityGapSentence(Corridor.uk),
      'Your primary country is United Kingdom, so these still need finishing: '
      'UK phone, UK address and UK ID type, number and photo.',
    );
  });

  test('missing items name email verification and the NG document', () {
    final profile = UserProfile(
      uid: 'u5',
      fullLegalName: 'Test User',
      email: 't@example.com',
    );
    expect(profile.missingIdentityItems(Corridor.nigeria), [
      'email verification',
      'Nigeria phone',
      'Nigeria address',
      'Nigeria NIN or passport number with its photo',
    ]);
  });

  test('complete identity has no missing items or gap sentence', () {
    final profile = ngProfile(
      nin: '12345678901',
      ninImageUrl: 'https://example.com/nin.jpg',
    );
    expect(profile.missingIdentityItems(Corridor.nigeria), isEmpty);
    expect(profile.identityGapSentence(Corridor.nigeria), isNull);
  });

  test('secondary residence adds the other country document as missing', () {
    final profile = ngProfile(
      nin: '12345678901',
      ninImageUrl: 'https://example.com/nin.jpg',
    )..secondaryResidenceRequired = true;
    expect(profile.missingIdentityItems(Corridor.nigeria), [
      'UK ID type, number and photo (secondary country)',
    ]);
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

  group('AI app agency preference', () {
    test('defaults on when field is missing', () {
      final loaded = UserProfile.fromFirestore({});
      expect(loaded.aiAppAgencyEnabled, isTrue);
    });

    test('stores and loads off', () {
      final profile = UserProfile(aiAppAgencyEnabled: false);
      final map = profile.toFirestore();
      expect(map['aiAppAgencyEnabled'], isFalse);
      final loaded = UserProfile.fromFirestore(Map<String, dynamic>.from(map));
      expect(loaded.aiAppAgencyEnabled, isFalse);
    });
  });

  group('notification preferences', () {
    test('in-app and email default on for profiles saved before the split', () {
      final loaded = UserProfile.fromFirestore({'notificationsEnabled': true});
      expect(loaded.notificationsEnabled, isTrue);
      expect(loaded.emailNotificationsEnabled, isTrue);
    });

    test('each switch is stored and loaded independently', () {
      final profile = UserProfile(
        notificationsEnabled: false,
        emailNotificationsEnabled: true,
      );
      final map = profile.toFirestore();
      expect(map['notificationsEnabled'], isFalse);
      expect(map['emailNotificationsEnabled'], isTrue);

      final loaded = UserProfile.fromFirestore(
        Map<String, dynamic>.from(map)..['emailNotificationsEnabled'] = false,
      );
      expect(loaded.notificationsEnabled, isFalse);
      expect(loaded.emailNotificationsEnabled, isFalse);
    });

    test('copyWith changes only the email switch', () {
      final next = UserProfile().copyWith(emailNotificationsEnabled: false);
      expect(next.emailNotificationsEnabled, isFalse);
      expect(next.notificationsEnabled, isTrue);
    });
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
