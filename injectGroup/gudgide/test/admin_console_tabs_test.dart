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

  test('AdminFocus.resolveItemFocus maps documentId and sourceId', () {
    final knowledge = AdminFocus.resolveItemFocus(
      deepLink: 'admin.knowledge.reviews',
      module: 'reviews',
      documentId: 'govuk-skilled-worker',
    );
    expect(knowledge?.kind, AdminItemKind.knowledgeDoc);
    expect(knowledge?.id, 'govuk-skilled-worker');

    final flag = AdminFocus.resolveItemFocus(
      deepLink: 'admin.safety.flags',
      module: 'flags',
      sourceId: 'flag_abc123',
    );
    expect(flag?.kind, AdminItemKind.flag);
    expect(flag?.id, 'abc123');

    final esc = AdminFocus.resolveItemFocus(
      deepLink: 'admin.safety.escalations',
      module: 'escalations',
      sourceId: 'esc_case9',
    );
    expect(esc?.kind, AdminItemKind.escalation);
    expect(esc?.id, 'case9');

    final report = AdminFocus.resolveItemFocus(
      deepLink: 'admin.safety.reports',
      module: 'reports',
      sourceId: 'report_r1',
    );
    expect(report?.kind, AdminItemKind.report);
    expect(report?.id, 'r1');

    final feedback = AdminFocus.resolveItemFocus(
      deepLink: 'admin.dashboard.feedback',
      module: 'feedback',
      sourceId: 'feedback_f1',
    );
    expect(feedback?.kind, AdminItemKind.feedback);
    expect(feedback?.id, 'f1');

    expect(
      AdminFocus.resolveItemFocus(
        deepLink: 'admin.dashboard',
        module: 'overview',
      ),
      isNull,
    );
  });

  test('AdminFocus.requestFromFields queues item then module', () {
    AdminItemFocus.clear();
    AdminFocus.pending.value = null;

    AdminFocus.requestFromFields(
      deepLink: 'admin.safety.flags',
      sourceId: 'flag_xyz',
    );
    expect(AdminItemFocus.pending.value?.kind, AdminItemKind.flag);
    expect(AdminItemFocus.pending.value?.id, 'xyz');
    expect(AdminFocus.pending.value?.tab, AdminConsoleTab.safety);
    expect(AdminFocus.pending.value?.module, 'flags');

    AdminItemFocus.clear();
    AdminFocus.pending.value = null;
  });

  test('AdminItemOpenGate keeps pending while queue is still empty', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final gate = AdminItemOpenGate();
    AdminItemFocus.clear();
    AdminItemFocus.request(
      const AdminItemFocusTarget(kind: AdminItemKind.feedback, id: 'f1'),
    );
    gate.accept(AdminItemKind.feedback);
    expect(gate.pendingId, 'f1');

    var opened = false;
    gate.tryOpen<String>(
      items: const [],
      idOf: (e) => e,
      open: (_) async {
        opened = true;
      },
      mounted: () => true,
    );
    expect(gate.pendingId, 'f1');
    expect(opened, isFalse);

    gate.tryOpen<String>(
      items: const ['f1', 'f2'],
      idOf: (e) => e,
      open: (_) async {
        opened = true;
      },
      mounted: () => true,
    );
    expect(gate.pendingId, isNull);
    // Why: open is scheduled post-frame; pending is cleared once matched.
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
