import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/services/admin_notification_service.dart';

/// Pending deep-link into a specific Admin tab + module (like ChatFocus).
class AdminFocusTarget {
  const AdminFocusTarget({
    required this.tab,
    this.module,
    this.openNotifications = false,
    this.customerUid,
    this.openPrivateAi = false,
  });

  final AdminConsoleTab tab;

  /// Optional module id within the tab (e.g. `flags`, `feedback`, `customers`).
  final String? module;

  /// When true, push the Admin Alerts screen (Profile bell pattern) — not a module.
  final bool openNotifications;

  /// When set with module `customers`, open that customer profile after focus.
  final String? customerUid;

  /// When true with [customerUid], also open that member's Private AI thread.
  final bool openPrivateAi;
}

/// Exact Admin queue row to open after the tab/module lands.
enum AdminItemKind {
  knowledgeDoc,
  flag,
  escalation,
  report,
  feedback,
}

@immutable
class AdminItemFocusTarget {
  const AdminItemFocusTarget({required this.kind, required this.id});

  final AdminItemKind kind;
  final String id;
}

/// Shell-wide exact-item focus (parallel to [AdminFocus] tab/module).
abstract final class AdminItemFocus {
  static final ValueNotifier<AdminItemFocusTarget?> pending =
      ValueNotifier<AdminItemFocusTarget?>(null);

  static void request(AdminItemFocusTarget target) {
    final id = target.id.trim();
    if (id.isEmpty) return;
    pending.value = AdminItemFocusTarget(kind: target.kind, id: id);
  }

  /// Take when kind matches; leave unrelated pending for another panel.
  static AdminItemFocusTarget? takeIf(AdminItemKind kind) {
    final next = pending.value;
    if (next == null || next.kind != kind) return null;
    pending.value = null;
    return next;
  }

  static void clear() {
    pending.value = null;
  }
}

/// Holds a pending item id until a panel stream can open the detail sheet.
class AdminItemOpenGate {
  String? pendingId;
  bool _opening = false;

  void accept(AdminItemKind kind) {
    final target = AdminItemFocus.takeIf(kind);
    if (target != null) pendingId = target.id;
  }

  /// Opens once when [items] contains [pendingId].
  ///
  /// Why: keep [pendingId] while [items] is still empty (first StreamBuilder
  /// frame before Firestore) so alert taps are not discarded as "missing".
  void tryOpen<T>({
    required List<T> items,
    required String Function(T item) idOf,
    required Future<void> Function(T item) open,
    required bool Function() mounted,
    void Function()? onMissing,
  }) {
    final id = pendingId?.trim();
    if (id == null || id.isEmpty || _opening) return;
    if (items.isEmpty) return;
    T? match;
    for (final item in items) {
      if (idOf(item) == id) {
        match = item;
        break;
      }
    }
    pendingId = null;
    if (match == null) {
      onMissing?.call();
      return;
    }
    final found = match;
    _opening = true;
    // Why: open after this build so StreamBuilder is not mid-rebuild.
    SchedulerBinding.instance.addPostFrameCallback((_) async {
      if (!mounted()) {
        _opening = false;
        return;
      }
      try {
        await open(found);
      } finally {
        _opening = false;
      }
    });
  }
}

/// Shell-wide pending Admin focus request.
abstract final class AdminFocus {
  static final ValueNotifier<AdminFocusTarget?> pending =
      ValueNotifier<AdminFocusTarget?>(null);

  /// Parse `admin.<tab>[.<module>]` deep links.
  ///
  /// Customers: `admin.dashboard.customers`, `admin.dashboard.customers.<uid>`,
  /// shorthand `admin.customer.<uid>`, or Private AI
  /// `admin.customer.<uid>.privateAi`.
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
    // Why: shorthand from queues / PAI replies — Customers + profile (+ PAI).
    if (parts[1] == 'customer' && parts.length >= 3) {
      final openPrivateAi =
          parts.length >= 4 && parts.last.toLowerCase() == 'privateai';
      final uid = (openPrivateAi
              ? parts.sublist(2, parts.length - 1)
              : parts.sublist(2))
          .join('.')
          .trim();
      if (uid.isEmpty) return null;
      return AdminFocusTarget(
        tab: AdminConsoleTab.dashboard,
        module: 'customers',
        customerUid: uid,
        openPrivateAi: openPrivateAi,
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
      final openPrivateAi =
          parts.length >= 5 && parts.last.toLowerCase() == 'privateai';
      final uidRaw = parts.length >= 4
          ? (openPrivateAi
                ? parts.sublist(3, parts.length - 1)
                : parts.sublist(3))
              .join('.')
              .trim()
          : '';
      return AdminFocusTarget(
        tab: tab,
        module: 'customers',
        customerUid: uidRaw.isEmpty ? null : uidRaw,
        openPrivateAi: openPrivateAi,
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

  /// Resolve catalog deep link + optional exact ids from an Admin alert row.
  ///
  /// Why: Alerts store `documentId` / `sourceId` for dedupe; open must use them
  /// so staff land on the review/flag/case — not only the module list.
  static void requestFromNotice(AdminActivityNotice notice) {
    requestFromFields(
      deepLink: notice.deepLink,
      documentId: notice.documentId,
      sourceId: notice.sourceId,
    );
  }

  /// Same as [requestFromNotice] without requiring the model type.
  static void requestFromFields({
    required String deepLink,
    String? documentId,
    String? sourceId,
  }) {
    final base = parseDeepLink(deepLink);
    if (base == null) return;

    final item = resolveItemFocus(
      deepLink: deepLink,
      module: base.module,
      documentId: documentId,
      sourceId: sourceId,
    );
    if (item != null) {
      AdminItemFocus.request(item);
    }
    request(base);
  }

  /// Map stored alert ids → [AdminItemFocusTarget] (pure; testable).
  static AdminItemFocusTarget? resolveItemFocus({
    required String deepLink,
    String? module,
    String? documentId,
    String? sourceId,
  }) {
    final doc = documentId?.trim() ?? '';
    final src = sourceId?.trim() ?? '';
    final mod = module?.trim() ?? '';
    final link = deepLink.trim();

    if (doc.isNotEmpty &&
        (mod == 'reviews' || link.contains('knowledge.reviews'))) {
      return AdminItemFocusTarget(kind: AdminItemKind.knowledgeDoc, id: doc);
    }
    if (src.startsWith('flag_')) {
      final id = src.substring('flag_'.length).trim();
      if (id.isNotEmpty) {
        return AdminItemFocusTarget(kind: AdminItemKind.flag, id: id);
      }
    }
    if (src.startsWith('esc_')) {
      final id = src.substring('esc_'.length).trim();
      if (id.isNotEmpty) {
        return AdminItemFocusTarget(kind: AdminItemKind.escalation, id: id);
      }
    }
    if (src.startsWith('report_')) {
      final id = src.substring('report_'.length).trim();
      if (id.isNotEmpty) {
        return AdminItemFocusTarget(kind: AdminItemKind.report, id: id);
      }
    }
    if (src.startsWith('feedback_')) {
      final id = src.substring('feedback_'.length).trim();
      if (id.isNotEmpty) {
        return AdminItemFocusTarget(kind: AdminItemKind.feedback, id: id);
      }
    }
    // Why: Knowledge writers may set documentId without a reviews module id.
    if (doc.isNotEmpty && link.contains('knowledge')) {
      return AdminItemFocusTarget(kind: AdminItemKind.knowledgeDoc, id: doc);
    }
    return null;
  }
}
