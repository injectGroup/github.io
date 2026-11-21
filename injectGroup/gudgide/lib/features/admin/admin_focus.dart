import 'package:flutter/foundation.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';

/// Pending deep-link into a specific Admin tab + module (like ChatFocus).
class AdminFocusTarget {
  const AdminFocusTarget({
    required this.tab,
    this.module,
    this.openNotifications = false,
  });

  final AdminConsoleTab tab;

  /// Optional module id within the tab (e.g. `flags`, `feedback`, `keywords`).
  final String? module;

  /// When true, push the Admin Alerts screen (Profile bell pattern) — not a module.
  final bool openNotifications;
}

/// Shell-wide pending Admin focus request.
abstract final class AdminFocus {
  static final ValueNotifier<AdminFocusTarget?> pending =
      ValueNotifier<AdminFocusTarget?>(null);

  /// Parse `admin.<tab>[.<module>]` deep links.
  static AdminFocusTarget? parseDeepLink(String? link) {
    final raw = link?.trim() ?? '';
    if (!raw.startsWith('admin.')) return null;
    final parts = raw.split('.');
    if (parts.length < 2) return null;
    // Why: admin.notifications opens the pushed Alerts screen, not a Dashboard chip.
    if (parts[1] == 'notifications') {
      return const AdminFocusTarget(
        tab: AdminConsoleTab.dashboard,
        openNotifications: true,
      );
    }
    final tab = switch (parts[1]) {
      'dashboard' || 'overview' => AdminConsoleTab.dashboard,
      'safety' => AdminConsoleTab.safety,
      'knowledge' => AdminConsoleTab.knowledge,
      'partners' => AdminConsoleTab.partners,
      'insights' => AdminConsoleTab.insights,
      'team' => AdminConsoleTab.team,
      _ => null,
    };
    if (tab == null) return null;
    final module = parts.length >= 3 ? parts.sublist(2).join('.') : null;
    return AdminFocusTarget(tab: tab, module: module);
  }

  static void request(AdminFocusTarget target) {
    pending.value = target;
  }

  static void requestDeepLink(String link) {
    final target = parseDeepLink(link);
    if (target != null) request(target);
  }
}
