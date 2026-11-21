import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';

void main() {
  test('adminTabDeepLink and blurb cover every console tab', () {
    for (final tab in AdminConsoleTab.values) {
      expect(adminTabDeepLink(tab), startsWith('admin.'));
      expect(adminTabBlurb(tab), isNotEmpty);
      expect(adminTabLabel(tab), isNotEmpty);
    }
  });

  test('adminPrivilegeDeepLink maps assignable privileges', () {
    for (final id in AdminPrivilege.assignable) {
      expect(adminPrivilegeDeepLink(id), isNotNull);
      expect(adminPrivilegeIcon(id), isNotNull);
    }
  });
}
