import 'package:flutter/material.dart';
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
      AdminConsoleTab.dashboard => GudgideIcons.home,
      AdminConsoleTab.safety => GudgideIcons.shield,
      AdminConsoleTab.knowledge => GudgideIcons.document,
      AdminConsoleTab.partners => GudgideIcons.handshake,
      AdminConsoleTab.insights => GudgideIcons.insights,
      AdminConsoleTab.team => GudgideIcons.groups,
    };
