import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/staff_id.dart';

void main() {
  test('staffBadgeIdForUid is stable and padded', () {
    expect(staffBadgeIdForUid(null), 'GG-PENDING');
    expect(staffBadgeIdForUid(''), 'GG-PENDING');
    expect(staffBadgeIdForUid('abc'), 'GG-00000ABC');
    // Why: non-alphanumerics strip out — `user_abc12345xyz` → …ABC12345XYZ.
    expect(staffBadgeIdForUid('user_abc12345xyz'), 'GG-12345XYZ');
    expect(
      staffBadgeIdForUid('user_abc12345xyz'),
      staffBadgeIdForUid('user_abc12345xyz'),
    );
  });

  test('staffQrPayload encodes uid badge and role', () {
    final payload = staffQrPayload(
      uid: 'uid12345678',
      role: 'superAdmin',
    );
    expect(payload.startsWith('gudgide:staff:v1|'), isTrue);
    expect(payload.contains('uid12345678'), isTrue);
    expect(payload.contains('superAdmin'), isTrue);
    expect(payload.contains(staffBadgeIdForUid('uid12345678')), isTrue);
  });
}
