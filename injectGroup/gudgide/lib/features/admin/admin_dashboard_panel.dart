import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/deletion_requests_panel.dart';
import 'package:gudgide/features/admin/ops_tools_panel.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Admin Dashboard — KPI strip, priority band, shortcuts, recent activity.
class AdminDashboardPanel extends StatelessWidget {
  const AdminDashboardPanel({
    super.key,
    required this.session,
    this.isSuperAdmin = false,
    this.firestore,
    this.onOpenNotifications,
  });

  final SessionState session;
  final bool isSuperAdmin;
  final FirebaseFirestore? firestore;
  final VoidCallback? onOpenNotifications;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  Stream<int> _countWhere(String collection, String field, String value) {
    return _db
        .collection(collection)
        .where(field, isEqualTo: value)
        .limit(50)
        .snapshots()
        .map((s) => s.docs.length);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        AppSectionIntro(
          title: 'Dashboard',
          child: Text(
            isSuperAdmin
                ? 'Live ops snapshot for the super admin console.'
                : 'Live ops snapshot for staff — tap a KPI or shortcut to jump in.',
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 640;
            final tileW = wide
                ? (constraints.maxWidth - 36) / 4
                : (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _KpiStreamTile(
                  width: tileW,
                  label: 'Open flags',
                  stream: _countWhere('moderationFlags', 'status', 'open'),
                  accent: theme.colorScheme.error,
                  onTap: () => AdminFocus.request(
                    const AdminFocusTarget(
                      tab: AdminConsoleTab.safety,
                      module: 'flags',
                    ),
                  ),
                ),
                _KpiStreamTile(
                  width: tileW,
                  label: 'Member reports',
                  stream: _db
                      .collection('escalations')
                      .where('kind', isEqualTo: 'member_report')
                      .where('status', isEqualTo: 'open')
                      .limit(50)
                      .snapshots()
                      .map((s) => s.docs.length),
                  accent: theme.colorScheme.tertiary,
                  onTap: () => AdminFocus.request(
                    const AdminFocusTarget(
                      tab: AdminConsoleTab.safety,
                      module: 'reports',
                    ),
                  ),
                ),
                _KpiStreamTile(
                  width: tileW,
                  label: 'Open feedback',
                  stream: _countWhere('feedback', 'status', 'open'),
                  accent: GudGideColors.info,
                  onTap: () => AdminFocus.request(
                    const AdminFocusTarget(
                      tab: AdminConsoleTab.dashboard,
                      module: 'feedback',
                    ),
                  ),
                ),
                _KpiStreamTile(
                  width: tileW,
                  label: 'Deletions due',
                  stream: _countWhere(
                    'accountDeletionRequests',
                    'status',
                    'scheduled',
                  ),
                  accent: theme.colorScheme.secondary,
                  onTap: () => AdminFocus.request(
                    const AdminFocusTarget(
                      tab: AdminConsoleTab.dashboard,
                      module: 'deletions',
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        const DeletionRequestsPanel(),
        const SizedBox(height: 8),
        AppSectionCard(
          title: 'Jump to work',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in _shortcuts(isSuperAdmin))
                ActionChip(
                  avatar: Icon(item.icon, size: 18),
                  label: Text(item.label),
                  onPressed: () => AdminFocus.request(
                    AdminFocusTarget(tab: item.tab, module: item.module),
                  ),
                ),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Recent admin activity',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StreamBuilder<List<AdminActivityNotice>>(
                stream: AdminNotificationService().watchInbox(limit: 6),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Text('Could not load activity: ${snap.error}');
                  }
                  if (!snap.hasData) {
                    return const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  final items = snap.data!;
                  if (items.isEmpty) {
                    return Text(
                      'No admin notifications yet',
                      style: theme.textTheme.bodyMedium,
                    );
                  }
                  return Column(
                    children: [
                      for (final n in items)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                          title: Text(n.title),
                          subtitle: Text(
                            n.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              AdminFocus.requestDeepLink(n.deepLink),
                        ),
                    ],
                  );
                },
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: onOpenNotifications,
                  child: const Text('Open notification center'),
                ),
              ),
            ],
          ),
        ),
        if (isSuperAdmin) const OpsToolsPanel(),
      ],
    );
  }

  List<_DashShortcut> _shortcuts(bool isSuper) => [
        const _DashShortcut(
          label: 'Flags',
          icon: Icons.flag_outlined,
          tab: AdminConsoleTab.safety,
          module: 'flags',
        ),
        const _DashShortcut(
          label: 'Reports',
          icon: Icons.report_outlined,
          tab: AdminConsoleTab.safety,
          module: 'reports',
        ),
        const _DashShortcut(
          label: 'HITL',
          icon: Icons.support_agent_outlined,
          tab: AdminConsoleTab.safety,
          module: 'escalations',
        ),
        const _DashShortcut(
          label: 'Knowledge review',
          icon: Icons.rate_review_outlined,
          tab: AdminConsoleTab.knowledge,
          module: 'reviews',
        ),
        const _DashShortcut(
          label: 'Partners',
          icon: Icons.handshake_outlined,
          tab: AdminConsoleTab.partners,
        ),
        const _DashShortcut(
          label: 'Keywords',
          icon: Icons.tag_outlined,
          tab: AdminConsoleTab.insights,
          module: 'keywords',
        ),
        if (isSuper)
          const _DashShortcut(
            label: 'Team',
            icon: Icons.groups_outlined,
            tab: AdminConsoleTab.team,
            module: 'invites',
          ),
      ];
}

class _DashShortcut {
  const _DashShortcut({
    required this.label,
    required this.icon,
    required this.tab,
    this.module,
  });

  final String label;
  final IconData icon;
  final AdminConsoleTab tab;
  final String? module;
}

class _KpiStreamTile extends StatelessWidget {
  const _KpiStreamTile({
    required this.width,
    required this.label,
    required this.stream,
    required this.accent,
    required this.onTap,
  });

  final double width;
  final String label;
  final Stream<int> stream;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: width,
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.45)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 3, color: accent),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: StreamBuilder<int>(
                  stream: stream,
                  builder: (context, snap) {
                    final value = snap.data;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          value == null ? '—' : '$value',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          style: GudGideChromeText.description(context),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
