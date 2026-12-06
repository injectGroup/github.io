import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/services/admin_access_service.dart';

void main() {
  test('staff with no privileges sees no Admin tabs (default deny)', () {
    expect(adminTabsForRoles(['staff']), isEmpty);
  });

  test('staff with packs sees matching tabs', () {
    expect(
      adminTabsForRoles(
        ['staff'],
        privileges: const [
          'dashboard',
          'safety',
          'knowledge',
          'partners',
          'insights',
          'team',
        ],
      ),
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

  test('partner-only roles get Partners tab only', () {
    expect(
      adminTabsForRoles(['partner']),
      [AdminConsoleTab.partners],
    );
  });

  test('superAdmin includes Team', () {
    expect(adminTabsForRoles(['superAdmin']), contains(AdminConsoleTab.team));
  });

  test('AdminFocus parses deep links into tab + module', () {
    final flags = AdminFocus.parseDeepLink('admin.safety.flags');
    expect(flags?.tab, AdminConsoleTab.safety);
    expect(flags?.module, 'flags');

    final dash = AdminFocus.parseDeepLink('admin.dashboard.feedback');
    expect(dash?.tab, AdminConsoleTab.dashboard);
    expect(dash?.module, 'feedback');

    final alerts = AdminFocus.parseDeepLink('admin.notifications');
    expect(alerts?.tab, AdminConsoleTab.dashboard);
    expect(alerts?.module, isNull);
    expect(alerts?.openNotifications, isTrue);

    final customers = AdminFocus.parseDeepLink('admin.dashboard.customers');
    expect(customers?.module, 'customers');
    expect(customers?.customerUid, isNull);

    final customer = AdminFocus.parseDeepLink('admin.customer.uid123');
    expect(customer?.module, 'customers');
    expect(customer?.customerUid, 'uid123');
    expect(customer?.openPrivateAi, isFalse);

    final pai = AdminFocus.parseDeepLink('admin.customer.uid123.privateAi');
    expect(pai?.module, 'customers');
    expect(pai?.customerUid, 'uid123');
    expect(pai?.openPrivateAi, isTrue);
  });

  test('FakeAdminAccess revokeInvite removes email', () async {
    final store = InMemoryAdminStore();
    store.reset();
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
    );
    store.superAdminUid = 'boss';
    store.rolesByUid['boss'] = ['superAdmin'];

    final invite = await access.inviteStaff(
      superS,
      email: 'staff@gudgide.com',
      departmentId: 'customer_success',
      teamId: 'cs_feedback',
    );
    expect(invite.ok, isTrue);

    final revoke = await access.revokeInvite(
      superS,
      email: 'staff@gudgide.com',
    );
    expect(revoke.ok, isTrue);
    expect(superS.staffEmails.contains('staff@gudgide.com'), isFalse);
  });
}
