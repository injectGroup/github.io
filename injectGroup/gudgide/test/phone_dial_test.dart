import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/phone_dial.dart';

void main() {
  group('PhoneDialCode', () {
    test('detects UK and Nigeria prefixes', () {
      expect(PhoneDialCode.detect('+447700900123'), PhoneDialCode.uk);
      expect(PhoneDialCode.detect('+2348012345678'), PhoneDialCode.nigeria);
      expect(PhoneDialCode.detect('07000900123'), isNull);
    });

    test('fromCorridor matches migration corridor', () {
      expect(
        PhoneDialCode.fromCorridor(Corridor.uk),
        PhoneDialCode.uk,
      );
      expect(
        PhoneDialCode.fromCorridor(Corridor.nigeria),
        PhoneDialCode.nigeria,
      );
    });

    test('strips trunk zero and composes E.164', () {
      expect(
        PhoneDialCode.compose(PhoneDialCode.uk, '07700 900123'),
        '+447700900123',
      );
      expect(
        PhoneDialCode.compose(PhoneDialCode.nigeria, '0801 234 5678'),
        '+2348012345678',
      );
    });

    test('nationalNumber strips stored country code', () {
      expect(
        PhoneDialCode.nationalNumber('+447700900123', PhoneDialCode.uk),
        '7700900123',
      );
      expect(
        PhoneDialCode.nationalNumber('+2348012345678', PhoneDialCode.nigeria),
        '8012345678',
      );
    });
  });
}
