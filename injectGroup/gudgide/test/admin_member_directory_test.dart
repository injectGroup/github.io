import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/admin_member_directory.dart';

void main() {
  group('AdminMemberIdentity', () {
    test('prefers email as registration id', () {
      const m = AdminMemberIdentity(
        uid: 'abc123',
        email: 'ada@gudgide.com',
        fullLegalName: 'Ada Lovelace',
      );
      expect(m.registrationId, 'ada@gudgide.com');
      expect(m.displayName, 'Ada Lovelace');
      expect(m.listLine, 'Ada Lovelace · ada@gudgide.com');
    });

    test('falls back to name when email missing', () {
      const m = AdminMemberIdentity(
        uid: 'abc123',
        email: '',
        fullLegalName: 'Ada Lovelace',
      );
      expect(m.registrationId, 'Ada Lovelace');
      expect(m.listLine, 'Ada Lovelace');
    });

    test('never surfaces raw uid as the label', () {
      const m = AdminMemberIdentity(
        uid: 'machine-uid-should-not-print',
        email: '',
        fullLegalName: '',
      );
      expect(m.registrationId, 'Unknown member');
      expect(m.listLine, isNot(contains('machine-uid')));
    });
  });
}
