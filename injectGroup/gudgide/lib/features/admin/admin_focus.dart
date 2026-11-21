import 'package:flutter/foundation.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';

/// Pending deep-link into a specific Admin tab + module (like ChatFocus).
class AdminFocusTarget {
  const AdminFocusTarget({
    required this.tab,
    this.module,
    this.openNotifications = false,
    this.customerUid,
  });

  final AdminConsoleTab tab;

  /// Optional module id within the tab (e.g. `flags`, `feedback`, `customers`).
  final String? module;

  /// When true, push the Admin Alerts screen (Profile bell pattern) — not a module.
  final bool openNotifications;

  /// When set with module `customers`, open that customer profile after focus.
  final String? customerUid;
}

/// Shell-wide pending Admin focus request.
abstract final class AdminFocus {
  static final ValueNotifier<AdminFocusTarget?> pending =
      ValueNotifier<AdminFocusTarget?>(null);

  /// Parse `admin.<tab>[.<module>]` deep links.
  ///
  /// Customers: `admin.dashboard.customers`, `admin.dashboard.customers.<uid>`,
  /// or shorthand `admin.customer.<uid>`.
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
    // Why: shorthand from queues / activity — land on Customers + profile.
    if (parts[1] == 'customer' && parts.length >= 3) {
      final uid = parts.sublist(2).join('.').trim();
      if (uid.isEmpty) return null;
      return AdminFocusTarget(
        tab: AdminConsoleTab.dashboard,
        module: 'customers',
        customerUid: uid,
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
    if (parts.length >= 3 && parts[2] == 'customers') {
      final uid = parts.length >= 4 ? parts.sublist(3).join('.').trim() : '';
      return AdminFocusTarget(
        tab: tab,
        module: 'customers',
        customerUid: uid.isEmpty ? null : uid,
      );
    }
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

  /// Open Customers directory (optionally a specific profile).
  static void requestCustomers({String? uid}) {
    request(
      AdminFocusTarget(
        tab: AdminConsoleTab.dashboard,
        module: 'customers',
        customerUid: uid?.trim().isEmpty == true ? null : uid?.trim(),
      ),
    );
  }
}
