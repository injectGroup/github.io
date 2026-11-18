import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/user_profile.dart';

void main() {
  group('email', () {
    test('accepts a normal address', () {
      expect(InputValidators.email('Ada@Example.com').isOk, isTrue);
    });
    test('rejects missing domain and blanks', () {
      expect(InputValidators.email('ada@').isError, isTrue);
      expect(InputValidators.email('').isError, isTrue);
      expect(InputValidators.email('', required: false).isOk, isFalse);
      expect(InputValidators.email('', required: false).isError, isFalse);
    });
  });

  group('newPassword', () {
    test('requires length, a letter and a digit', () {
      expect(InputValidators.newPassword('short1').isError, isTrue);
      expect(InputValidators.newPassword('allletters').isError, isTrue);
      expect(InputValidators.newPassword('12345678').isError, isTrue);
      expect(InputValidators.newPassword('goodpass1').isOk, isTrue);
    });
    test('rejects the email and the current password', () {
      expect(
        InputValidators.newPassword('ada@example.com',
            email: 'ada@example.com').isError,
        isTrue,
      );
      expect(
        InputValidators.newPassword('goodpass1', currentPassword: 'goodpass1')
            .isError,
        isTrue,
      );
    });
    test('confirmPassword must match', () {
      expect(InputValidators.confirmPassword('a', 'b').isError, isTrue);
      expect(InputValidators.confirmPassword('b', 'b').isOk, isTrue);
    });
  });

  group('names', () {
    test('full legal name needs two letter-only parts', () {
      expect(InputValidators.fullLegalName('Ada').isError, isTrue);
      expect(InputValidators.fullLegalName('Ada 123').isError, isTrue);
      expect(InputValidators.fullLegalName("Ada O'Neil-Smith").isOk, isTrue);
      expect(InputValidators.fullLegalName('Chidi Nwankwọ').isOk, isTrue);
    });
    test('person name rejects digits', () {
      expect(InputValidators.personName('Ada1').isError, isTrue);
      expect(InputValidators.personName('Ada').isOk, isTrue);
    });
  });

  group('phone', () {
    test('UK mobiles start with 7 and are 10 digits', () {
      expect(InputValidators.phoneNational('7123456789', PhoneDialCode.uk).isOk,
          isTrue);
      expect(InputValidators.phoneNational('2123456789', PhoneDialCode.uk).isError,
          isTrue);
    });
    test('Nigeria mobiles start with 7, 8 or 9', () {
      expect(
        InputValidators.phoneNational('8031234567', PhoneDialCode.nigeria).isOk,
        isTrue,
      );
      expect(
        InputValidators.phoneNational('1031234567', PhoneDialCode.nigeria)
            .isError,
        isTrue,
      );
    });
    test('rejects letters, short numbers and a leading zero', () {
      expect(InputValidators.phoneNational('80312a4567', PhoneDialCode.nigeria)
          .isError, isTrue);
      expect(InputValidators.phoneNational('803', PhoneDialCode.nigeria).isError,
          isTrue);
      expect(InputValidators.phoneNational('0803123456', PhoneDialCode.nigeria)
          .isError, isTrue);
    });
  });

  group('identity numbers', () {
    test('NIN is exactly 11 digits', () {
      expect(InputValidators.nin('12345678901').isOk, isTrue);
      expect(InputValidators.nin('1234567890').isError, isTrue);
      expect(InputValidators.nin('1234567890A').isError, isTrue);
    });
    test('Nigerian passport is a letter plus 8 digits', () {
      expect(InputValidators.ngPassport('A12345678').isOk, isTrue);
      expect(InputValidators.ngPassport('123456789').isError, isTrue);
      expect(InputValidators.ngPassport('A1234').isError, isTrue);
    });
    test('UK ID depends on the chosen type', () {
      expect(InputValidators.ukIdNumber('123456789', UkIdType.passport).isOk,
          isTrue);
      expect(InputValidators.ukIdNumber('MORGA657054SM9IJ', UkIdType.drivingLicence)
          .isOk, isTrue);
      expect(InputValidators.ukIdNumber('MORGA657054', UkIdType.drivingLicence)
          .isError, isTrue);
      expect(InputValidators.ukIdNumber('123456789', null).isError, isTrue);
      expect(InputValidators.ukIdLengthFor(UkIdType.passport), 9);
      expect(InputValidators.ukIdLengthFor(UkIdType.drivingLicence), 16);
    });
  });

  group('address', () {
    test('UK postcode required and shaped', () {
      expect(InputValidators.postalCode('SW1A 1AA', AddressCountry.uk).isOk,
          isTrue);
      expect(InputValidators.postalCode('12345', AddressCountry.uk).isError,
          isTrue);
      expect(InputValidators.postalCode('', AddressCountry.uk).isError, isTrue);
    });
    test('Nigeria postal optional but 6 digits when given', () {
      expect(InputValidators.postalCode('', AddressCountry.nigeria).isError,
          isFalse);
      expect(InputValidators.postalCode('100001', AddressCountry.nigeria).isOk,
          isTrue);
      expect(InputValidators.postalCode('1000', AddressCountry.nigeria).isError,
          isTrue);
    });
    test('city rejects digits; street requires text', () {
      expect(InputValidators.city('Lagos').isOk, isTrue);
      expect(InputValidators.city('L4gos').isError, isTrue);
      expect(InputValidators.street('').isError, isTrue);
      expect(InputValidators.street('12 Allen Avenue').isOk, isTrue);
    });
    test('state required for Nigeria only', () {
      expect(InputValidators.region('', AddressCountry.nigeria).isError, isTrue);
      expect(InputValidators.region('', AddressCountry.uk).isError, isFalse);
    });
  });

  test('registrationCode needs 6 digits', () {
    expect(InputValidators.registrationCode('123 456').isOk, isTrue);
    expect(InputValidators.registrationCode('12345').isError, isTrue);
  });
}
