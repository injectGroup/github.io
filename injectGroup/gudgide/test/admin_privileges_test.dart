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
      expect(p, contains(AdminPrivilege.customerContactPii));
      expect(p, contains(AdminPrivilege.customerIdentityPii));
    });

    test('staff without stored list gets empty (default deny)', () {
      final p = effectiveAdminPrivileges(roles: ['staff']);
      expect(p, isEmpty);
    });

    test('staff with empty stored list gets empty', () {
      final p = effectiveAdminPrivileges(
        roles: ['staff'],
        storedPrivileges: const [],
      );
      expect(p, isEmpty);
    });

    test('staff with stored list is filtered to assignable', () {
      final p = effectiveAdminPrivileges(
        roles: ['staff'],
        storedPrivileges: ['safety', 'customerPii', 'not-a-real-priv'],
      );
      expect(p, contains(AdminPrivilege.safety));
      expect(p, contains(AdminPrivilege.customerContactPii));
      expect(p, contains(AdminPrivilege.customerIdentityPii));
      expect(p, isNot(contains('not-a-real-priv')));
      expect(p, isNot(contains(AdminPrivilege.dashboard)));
    });

    test('expired privilege is dropped', () {
      final p = effectiveAdminPrivileges(
        roles: ['staff'],
        storedPrivileges: ['safety', 'dashboard'],
        privilegeMetaExpiresAt: {
          'safety': DateTime.now().subtract(const Duration(hours: 1)),
        },
      );
      expect(p, ['dashboard']);
    });

    test('partner-only gets partners privilege', () {
      expect(
        effectiveAdminPrivileges(roles: ['partner']),
        [AdminPrivilege.partners],
      );
    });
  });

  group('adminTabsForRoles + privileges', () {
    test('staff with no privileges sees no tabs', () {
      expect(adminTabsForRoles(['staff']), isEmpty);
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

  group('customer contact vs identity PII', () {
    test('staff with contact grant can view contact only', () {
      expect(
        customerCanViewContactDetails(
          ['staff'],
          privileges: [AdminPrivilege.customerContactPii],
        ),
        isTrue,
      );
      expect(
        customerCanViewIdentityDetails(
          ['staff'],
          privileges: [AdminPrivilege.customerContactPii],
        ),
        isFalse,
      );
    });

    test('staff without grant cannot view PII', () {
      expect(
        customerCanViewPersonalDetails(
          ['staff'],
          privileges: const [],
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

    final ok = await access.setStaffRoles(
      superS,
      userId: 'only',
      roles: const ['staff'],
    );
    expect(ok.ok, isTrue);
    expect(store.rolesByUid['only'], ['staff']);

    store.rolesByUid['boss'] = ['superAdmin'];
    store.rolesByUid.remove('only');
    store.rolesByUid['last'] = ['staff', 'superAdmin'];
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
