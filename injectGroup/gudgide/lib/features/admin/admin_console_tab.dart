import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';

/// Admin console sections (bottom nav destinations).
enum AdminConsoleTab {
  dashboard,
  safety,
  knowledge,
  partners,
  insights,
  team,
}

/// Role + privilege → visible Admin console tabs.
///
/// Partner-only sees Partners. Super admin sees all. Staff tabs follow
/// [adminPrivileges] (defaults when unset — see [effectiveAdminPrivileges]).
List<AdminConsoleTab> adminTabsForRoles(
  Iterable<String> roles, {
  List<String>? privileges,
}) {
  final set = roles.toSet();
  final isSuper = set.contains('superAdmin');
  final isStaff = isSuper || set.contains('staff');
  final isPartnerOnly = !isStaff && set.contains('partner');
  if (isPartnerOnly) return const [AdminConsoleTab.partners];

  final priv = effectiveAdminPrivileges(
    roles: roles,
    storedPrivileges: privileges,
  );
  bool p(String id) => hasAdminPrivilege(priv, id);

  final tabs = <AdminConsoleTab>[];
  if (isSuper ||
      p(AdminPrivilege.dashboard) ||
      p(AdminPrivilege.customers) ||
      p(AdminPrivilege.deletions) ||
      p(AdminPrivilege.feedback)) {
    tabs.add(AdminConsoleTab.dashboard);
  }
  if (isSuper || p(AdminPrivilege.safety)) {
    tabs.add(AdminConsoleTab.safety);
  }
  if (isSuper || p(AdminPrivilege.knowledge)) {
    tabs.add(AdminConsoleTab.knowledge);
  }
  if (isSuper || p(AdminPrivilege.partners)) {
    tabs.add(AdminConsoleTab.partners);
  }
  if (isSuper || p(AdminPrivilege.insights)) {
    tabs.add(AdminConsoleTab.insights);
  }
  if (isSuper || p(AdminPrivilege.team)) {
    tabs.add(AdminConsoleTab.team);
  }
  return tabs;
}

String adminTabLabel(AdminConsoleTab tab) => switch (tab) {
      AdminConsoleTab.dashboard => 'Dashboard',
      AdminConsoleTab.safety => 'Safety',
      AdminConsoleTab.knowledge => 'Knowledge',
      AdminConsoleTab.partners => 'Partners',
      AdminConsoleTab.insights => 'Insights',
      AdminConsoleTab.team => 'Team',
    };

GudgideIcon adminTabIcon(AdminConsoleTab tab) => switch (tab) {
      AdminConsoleTab.dashboard => GudgideIcon.home,
      AdminConsoleTab.safety => GudgideIcon.shield,
      AdminConsoleTab.knowledge => GudgideIcon.document,
      AdminConsoleTab.partners => GudgideIcon.handshake,
      AdminConsoleTab.insights => GudgideIcon.insights,
      AdminConsoleTab.team => GudgideIcon.groups,
    };

String adminTabBlurb(AdminConsoleTab tab) => switch (tab) {
      AdminConsoleTab.dashboard =>
        'Home stats for every section, customers, feedback, and deletions',
      AdminConsoleTab.safety => 'Flags, reports, and HITL queues',
      AdminConsoleTab.knowledge =>
        'Tutorials, training, Guide, reviews, and library',
      AdminConsoleTab.partners => 'Partner pipeline and activation',
      AdminConsoleTab.insights =>
        'Keywords, journey, Journey R&D, and relocation signals',
      AdminConsoleTab.team => 'Invites, privileges, and staff accounts',
    };

String adminTabDeepLink(AdminConsoleTab tab) => switch (tab) {
      AdminConsoleTab.dashboard => 'admin.dashboard',
      AdminConsoleTab.safety => 'admin.safety',
      AdminConsoleTab.knowledge => 'admin.knowledge.overview',
      AdminConsoleTab.partners => 'admin.partners',
      AdminConsoleTab.insights => 'admin.insights',
      AdminConsoleTab.team => 'admin.team',
    };

GudgideIcon adminPrivilegeIcon(String id) => switch (id) {
      AdminPrivilege.dashboard => GudgideIcon.home,
      AdminPrivilege.customers => GudgideIcon.user,
      AdminPrivilege.customerContactPii => GudgideIcon.lock,
      AdminPrivilege.customerIdentityPii => GudgideIcon.lock,
      AdminPrivilege.customerPii => GudgideIcon.lock,
      AdminPrivilege.deletions => GudgideIcon.delete,
      AdminPrivilege.feedback => GudgideIcon.feedback,
      AdminPrivilege.safety => GudgideIcon.shield,
      AdminPrivilege.knowledge => GudgideIcon.document,
      AdminPrivilege.partners => GudgideIcon.handshake,
      AdminPrivilege.insights => GudgideIcon.insights,
      AdminPrivilege.team => GudgideIcon.groups,
      _ => GudgideIcon.shield,
    };

String? adminPrivilegeDeepLink(String id) => switch (id) {
      AdminPrivilege.dashboard => 'admin.dashboard',
      AdminPrivilege.customers ||
      AdminPrivilege.customerContactPii ||
      AdminPrivilege.customerIdentityPii ||
      AdminPrivilege.customerPii =>
        'admin.dashboard.customers',
      AdminPrivilege.deletions => 'admin.dashboard.deletions',
      AdminPrivilege.feedback => 'admin.dashboard.feedback',
      AdminPrivilege.safety => 'admin.safety',
      AdminPrivilege.knowledge => 'admin.knowledge.overview',
      AdminPrivilege.partners => 'admin.partners',
      AdminPrivilege.insights => 'admin.insights',
      AdminPrivilege.team => 'admin.team',
      _ => null,
    };
