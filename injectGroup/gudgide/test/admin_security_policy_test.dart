import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/admin_security_policy.dart';

void main() {
  group('AdminSecurityPolicy', () {
    test('super admin is single-device; staff allows two', () {
      expect(
        AdminSecurityPolicy.maxActiveDevices(isSuperAdmin: true),
        1,
      );
      expect(
        AdminSecurityPolicy.maxActiveDevices(isSuperAdmin: false),
        2,
      );
    });

    test('staff needs approval when already at cap; super admin does not', () {
      expect(
        AdminSecurityPolicy.needsTrustedDeviceApproval(
          isSuperAdmin: false,
          activeTrustedDevices: 2,
        ),
        isTrue,
      );
      expect(
        AdminSecurityPolicy.needsTrustedDeviceApproval(
          isSuperAdmin: true,
          activeTrustedDevices: 1,
        ),
        isFalse,
      );
    });

    test('super admin revokes oldest on overflow', () {
      expect(
        AdminSecurityPolicy.revokeOldestOnOverflow(isSuperAdmin: true),
        isTrue,
      );
      expect(
        AdminSecurityPolicy.revokeOldestOnOverflow(isSuperAdmin: false),
        isFalse,
      );
    });
  });
}
