import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/admin_access_service.dart';

void main() {
  group('effectiveAdminPrivileges', () {
    test('super admin gets full assignable set', () {
      final p = effectiveAdminPrivileges(roles: ['superAdmin']);
      expect(p, containsAll(AdminPrivilege.assignable));
      expect(p, contains(AdminPrivilege.customerPii));
    });

    test('staff without stored list gets defaults without customerPii', () {
      final p = effectiveAdminPrivileges(roles: ['staff']);
      expect(p, contains(AdminPrivilege.customers));
      expect(p, contains(AdminPrivilege.safety));
      expect(p, isNot(contains(AdminPrivilege.customerPii)));
    });

    test('staff with stored list is filtered to assignable', () {
      final p = effectiveAdminPrivileges(
        roles: ['staff'],
        storedPrivileges: ['safety', 'customerPii', 'not-a-real-priv'],
      );
      expect(p, containsAll(['safety', 'customerPii']));
      expect(p, isNot(contains('not-a-real-priv')));
      expect(p, isNot(contains(AdminPrivilege.dashboard)));
    });

    test('partner-only gets partners privilege', () {
      expect(
        effectiveAdminPrivileges(roles: ['partner']),
        [AdminPrivilege.partners],
      );
    });
  });

  group('adminTabsForRoles + privileges', () {
    test('staff defaults still see full console tabs', () {
      expect(
        adminTabsForRoles(['staff']),
        [
          AdminConsoleTab.dashboard,
          AdminConsoleTab.safety,
          AdminConsoleTab.knowledge,
          AdminConsoleTab.partners,
          AdminConsoleTab.insights,
          AdminConsoleTab.team,
        ],
      );
    });

    test('staff with only safety sees Safety tab only', () {
      expect(
        adminTabsForRoles(['staff'], privileges: ['safety']),
        [AdminConsoleTab.safety],
      );
    });

    test('staff with customers only sees Dashboard tab', () {
      expect(
        adminTabsForRoles(['staff'], privileges: ['customers']),
        [AdminConsoleTab.dashboard],
      );
    });
  });

  group('customerCanViewPersonalDetails + privilege', () {
    test('staff with customerPii grant can view PII', () {
      expect(
        customerCanViewPersonalDetails(
          ['staff'],
          privileges: [AdminPrivilege.customerPii],
        ),
        isTrue,
      );
    });

    test('staff without grant cannot view PII', () {
      expect(
        customerCanViewPersonalDetails(
          ['staff'],
          privileges: AdminPrivilege.staffDefaults,
        ),
        isFalse,
      );
    });
  });

  test('FakeAdminAccess setStaffPrivileges updates store', () async {
    final store = InMemoryAdminStore();
    store.reset();
    store.rolesByUid['boss'] = ['superAdmin'];
    store.rolesByUid['helper'] = ['staff'];
    store.emailsByUid['helper'] = 'helper@gudgide.com';
    final access = FakeAdminAccess(store: store);
    final superS = SessionState();
    superS.applyProfile(
      UserProfile(uid: 'boss', email: 'boss@gudgide.com', emailVerified: true),
    );
    superS.applyAdminAccess(
      roles: const ['superAdmin'],
      bootstrapClaimed: true,
      canSeeAdminSwitch: true,
      isAdmin: true,
      adminPrivileges: effectiveAdminPrivileges(roles: ['superAdmin']),
    );

    final result = await access.setStaffPrivileges(
      superS,
      userId: 'helper',
      privileges: const ['safety', 'feedback'],
    );
    expect(result.ok, isTrue);
    expect(store.privilegesByUid['helper'], ['feedback', 'safety']);
  });

  test('FakeAdminAccess setStaffRoles can promote to superAdmin', () async {
    final store = InMemoryAdminStore();
    store.reset();
    store.rolesByUid['boss'] = ['superAdmin'];
    store.rolesByUid['helper'] = ['staff'];
    final access = FakeAdminAccess(store: store);
    final superS = SessionState();
    superS.applyProfile(
      UserProfile(uid: 'boss', email: 'boss@gudgide.com', emailVerified: true),
    );
    superS.applyAdminAccess(
      roles: const ['superAdmin'],
      bootstrapClaimed: true,
      canSeeAdminSwitch: true,
      isAdmin: true,
      adminPrivileges: effectiveAdminPrivileges(roles: ['superAdmin']),
    );

    final result = await access.setStaffRoles(
      superS,
      userId: 'helper',
      roles: const ['staff', 'superAdmin'],
    );
    expect(result.ok, isTrue);
    expect(store.rolesByUid['helper'], ['staff', 'superAdmin']);
  });

  test('FakeAdminAccess setStaffRoles blocks demoting last super admin',
      () async {
    final store = InMemoryAdminStore();
    store.reset();
    store.rolesByUid['boss'] = ['superAdmin'];
    store.rolesByUid['only'] = ['staff', 'superAdmin'];
    final access = FakeAdminAccess(store: store);
    final superS = SessionState();
    superS.applyProfile(
      UserProfile(uid: 'boss', email: 'boss@gudgide.com', emailVerified: true),
    );
    superS.applyAdminAccess(
      roles: const ['superAdmin'],
      bootstrapClaimed: true,
      canSeeAdminSwitch: true,
      isAdmin: true,
      adminPrivileges: effectiveAdminPrivileges(roles: ['superAdmin']),
    );

    // Why: boss is also super — demoting "only" is fine when another remains.
    final ok = await access.setStaffRoles(
      superS,
      userId: 'only',
      roles: const ['staff'],
    );
    expect(ok.ok, isTrue);
    expect(store.rolesByUid['only'], ['staff']);

    // Last remaining super besides self cannot demote self via this API anyway;
    // demoting the only other when boss is the sole remaining is already done.
    store.rolesByUid['boss'] = ['superAdmin'];
    store.rolesByUid.remove('only');
    store.rolesByUid['last'] = ['staff', 'superAdmin'];
    // Simulate only one other super with no boss in store as super for target
    // last — boss demotes last while boss remains → ok.
    final demote = await access.setStaffRoles(
      superS,
      userId: 'last',
      roles: const ['staff'],
    );
    expect(demote.ok, isTrue);

    store.rolesByUid.remove('boss');
    store.rolesByUid['lonely'] = ['staff', 'superAdmin'];
    final blocked = await access.setStaffRoles(
      superS,
      userId: 'lonely',
      roles: const ['staff'],
    );
    expect(blocked.ok, isFalse);
  });
}
