import 'package:flutter/material.dart';

/// Admin console sections (bottom nav destinations).
enum AdminConsoleTab {
  dashboard,
  safety,
  knowledge,
  partners,
  insights,
  team,
}

/// Role → visible Admin console tabs (partner sees Partners only).
List<AdminConsoleTab> adminTabsForRoles(Iterable<String> roles) {
  final set = roles.toSet();
  final isSuper = set.contains('superAdmin');
  final isStaff = isSuper || set.contains('staff');
  final isPartnerOnly = !isStaff && set.contains('partner');
  if (isPartnerOnly) return const [AdminConsoleTab.partners];
  return [
    AdminConsoleTab.dashboard,
    AdminConsoleTab.safety,
    AdminConsoleTab.knowledge,
    AdminConsoleTab.partners,
    AdminConsoleTab.insights,
    if (isSuper || isStaff) AdminConsoleTab.team,
  ];
}

String adminTabLabel(AdminConsoleTab tab) => switch (tab) {
      AdminConsoleTab.dashboard => 'Dashboard',
      AdminConsoleTab.safety => 'Safety',
      AdminConsoleTab.knowledge => 'Knowledge',
      AdminConsoleTab.partners => 'Partners',
      AdminConsoleTab.insights => 'Insights',
      AdminConsoleTab.team => 'Team',
    };

IconData adminTabIcon(AdminConsoleTab tab) => switch (tab) {
      AdminConsoleTab.dashboard => Icons.dashboard_outlined,
      AdminConsoleTab.safety => Icons.shield_outlined,
      AdminConsoleTab.knowledge => Icons.menu_book_outlined,
      AdminConsoleTab.partners => Icons.handshake_outlined,
      AdminConsoleTab.insights => Icons.insights_outlined,
      AdminConsoleTab.team => Icons.groups_outlined,
    };
