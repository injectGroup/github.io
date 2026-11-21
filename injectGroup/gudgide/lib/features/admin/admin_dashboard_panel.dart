import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/deletion_requests_panel.dart';
import 'package:gudgide/services/admin_member_directory.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Company ops Dashboard — ownership header + cross-section KPI summary.
///
/// Layout inspiration (structure only): greeting + focus + KPI grid + queues.
/// Visual language stays GudGide AppSectionCard / cream–gold chrome.
class AdminDashboardPanel extends StatefulWidget {
  const AdminDashboardPanel({
    super.key,
    required this.session,
    this.isSuperAdmin = false,
    this.firestore,
    this.directory,
    this.onOpenNotifications,
  });

  final SessionState session;
  final bool isSuperAdmin;
  final FirebaseFirestore? firestore;
  final AdminMemberDirectory? directory;
  final VoidCallback? onOpenNotifications;

  @override
  State<AdminDashboardPanel> createState() => _AdminDashboardPanelState();
}

class _AdminDashboardPanelState extends State<AdminDashboardPanel> {
  late final FirebaseFirestore _db =
      widget.firestore ?? FirebaseFirestore.instance;
  late final AdminMemberDirectory _directory =
      widget.directory ?? AdminMemberDirectory(firestore: _db);
  late Future<_CompanySnapshot> _snapshot;

  @override
  void initState() {
    super.initState();
    _snapshot = _loadSnapshot();
  }

  Future<_CompanySnapshot> _loadSnapshot() async {
    Future<int> count(Query<Map<String, dynamic>> q) async {
      try {
        final agg = await q.count().get();
        return agg.count ?? 0;
      } catch (_) {
        // Why: missing composite indexes or rules should not blank the whole dash.
        final snap = await q.limit(50).get();
        return snap.docs.length;
      }
    }

    final users = await _directory.countUsers();
    final plus = await _directory.countUsers(planTier: 'plus');
    final verified = await _directory.countUsers(emailVerified: true);

    final openFlags = await count(
      _db.collection('moderationFlags').where('status', isEqualTo: 'open'),
    );
    final openReports = await count(
      _db
          .collection('escalations')
          .where('kind', isEqualTo: 'member_report')
          .where('status', isEqualTo: 'open'),
    );
    final openHitl = await count(
      _db.collection('escalations').where('status', isEqualTo: 'open'),
    );
    final openFeedback = await count(
      _db.collection('feedback').where('status', isEqualTo: 'open'),
    );
    final deletions = await count(
      _db
          .collection('accountDeletionRequests')
          .where('status', isEqualTo: 'scheduled'),
    );
    final knowledge = await count(
      _db
          .collection('ragCorpus')
          .where('reviewState', isEqualTo: 'pending'),
    );
    final partners = await count(_db.collection('partners'));
    int pendingInvites = 0;
    try {
      final inviteSnap =
          await _db.collection('adminInvites').limit(50).get();
      pendingInvites = inviteSnap.docs
          .where((d) => d.data()['acceptedAt'] == null)
          .length;
    } catch (_) {
      pendingInvites = 0;
    }

    // Targets = actionable work still on the board (ops clearance goal).
    final openTargets =
        openFlags + openReports + openFeedback + deletions + knowledge;

    return _CompanySnapshot(
      registrations: users,
      emailVerified: verified,
      plusSubscriptions: plus,
      freeSubscriptions: (users - plus).clamp(0, users),
      openTargets: openTargets,
      openFlags: openFlags,
      openReports: openReports,
      openHitl: openHitl,
      openFeedback: openFeedback,
      deletionsDue: deletions,
      knowledgePending: knowledge,
      partners: partners,
      pendingInvites: pendingInvites,
    );
  }

  Future<void> _refresh() async {
    setState(() => _snapshot = _loadSnapshot());
    await _snapshot;
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String get _firstName {
    final full = widget.session.profile.fullLegalName.trim();
    if (full.isEmpty) {
      final email = widget.session.profile.email.trim();
      if (email.contains('@')) return email.split('@').first;
      return 'Admin';
    }
    return full.split(RegExp(r'\s+')).first;
  }

  String get _roleLabel {
    if (widget.isSuperAdmin) return 'Super admin';
    if (widget.session.roles.contains('staff')) return 'Staff';
    if (widget.session.roles.contains('partner')) return 'Partner';
    return 'Admin';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final email = widget.session.profile.email.trim();

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_greeting, $_firstName',
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        [
                          _roleLabel,
                          if (email.isNotEmpty) email,
                        ].join(' · '),
                        style: GudGideChromeText.description(context),
                      ),
                    ],
                  ),
                ),
                ProfilePhotoAvatar(
                  photoUrl: widget.session.profile.profilePhotoUrl,
                  photoBytes: widget.session.profilePhotoBytes,
                  radius: 28,
                ),
              ],
            ),
          ),
          FutureBuilder<_CompanySnapshot>(
            future: _snapshot,
            builder: (context, snap) {
              final data = snap.data;
              if (snap.hasError) {
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Could not load company snapshot: ${snap.error}'),
                );
              }
              if (data == null) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _PriorityFocusCard(snapshot: data),
                    const SizedBox(height: 12),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final wide = constraints.maxWidth >= 720;
                        final tileW = wide
                            ? (constraints.maxWidth - 36) / 4
                            : (constraints.maxWidth - 12) / 2;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            _KpiCard(
                              width: tileW,
                              icon: Icons.person_add_alt_1_outlined,
                              label: 'Registrations',
                              value: '${data.registrations}',
                              detail:
                                  '${data.emailVerified} email verified',
                              accent: scheme.primary,
                              onTap: () {},
                            ),
                            _KpiCard(
                              width: tileW,
                              icon: Icons.workspace_premium_outlined,
                              label: 'Subscriptions',
                              value: '${data.plusSubscriptions}',
                              detail:
                                  'Plus · ${data.freeSubscriptions} Free',
                              accent: GudGideColors.goldBright,
                              onTap: () => AdminFocus.request(
                                const AdminFocusTarget(
                                  tab: AdminConsoleTab.dashboard,
                                  module: 'ops',
                                ),
                              ),
                            ),
                            _KpiCard(
                              width: tileW,
                              icon: Icons.flag_circle_outlined,
                              label: 'Open targets',
                              value: '${data.openTargets}',
                              detail: 'Flags, reports, reviews, deletions',
                              accent: scheme.tertiary,
                              onTap: () => AdminFocus.request(
                                const AdminFocusTarget(
                                  tab: AdminConsoleTab.safety,
                                  module: 'flags',
                                ),
                              ),
                            ),
                            _KpiCard(
                              width: tileW,
                              icon: Icons.shield_outlined,
                              label: 'Safety queue',
                              value:
                                  '${data.openFlags + data.openReports}',
                              detail:
                                  '${data.openFlags} flags · ${data.openReports} reports',
                              accent: scheme.error,
                              onTap: () => AdminFocus.request(
                                const AdminFocusTarget(
                                  tab: AdminConsoleTab.safety,
                                  module: 'flags',
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    AppSectionCard(
                      title: 'Across the console',
                      child: Column(
                        children: [
                          _SectionSummaryTile(
                            icon: Icons.menu_book_outlined,
                            title: 'Knowledge',
                            detail: data.knowledgePending == 0
                                ? 'No reviews waiting'
                                : '${data.knowledgePending} pending review',
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.knowledge,
                                module: 'reviews',
                              ),
                            ),
                          ),
                          _SectionSummaryTile(
                            icon: Icons.handshake_outlined,
                            title: 'Partners',
                            detail: '${data.partners} in CRM',
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.partners,
                                module: 'crm',
                              ),
                            ),
                          ),
                          _SectionSummaryTile(
                            icon: Icons.insights_outlined,
                            title: 'Insights',
                            detail: 'Keywords · journey · relocation',
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.insights,
                                module: 'keywords',
                              ),
                            ),
                          ),
                          if (widget.isSuperAdmin)
                            _SectionSummaryTile(
                              icon: Icons.groups_outlined,
                              title: 'Team',
                              detail: data.pendingInvites == 0
                                  ? 'No pending invites'
                                  : '${data.pendingInvites} invite(s) pending',
                              onTap: () => AdminFocus.request(
                                const AdminFocusTarget(
                                  tab: AdminConsoleTab.team,
                                  module: 'invites',
                                ),
                              ),
                            ),
                          _SectionSummaryTile(
                            icon: Icons.feedback_outlined,
                            title: 'Feedback',
                            detail: data.openFeedback == 0
                                ? 'Inbox clear'
                                : '${data.openFeedback} open',
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.dashboard,
                                module: 'feedback',
                              ),
                            ),
                          ),
                          _SectionSummaryTile(
                            icon: Icons.support_agent_outlined,
                            title: 'HITL escalations',
                            detail: data.openHitl == 0
                                ? 'No open cases'
                                : '${data.openHitl} open',
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.safety,
                                module: 'escalations',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppSectionCard(
                      title: 'Recent registrations',
                      child: StreamBuilder<List<AdminMemberIdentity>>(
                        stream: _directory.watchRecentRegistrations(limit: 6),
                        builder: (context, regSnap) {
                          if (regSnap.hasError) {
                            return Text(
                              'Could not load registrations: ${regSnap.error}',
                            );
                          }
                          if (!regSnap.hasData) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          final rows = regSnap.data!;
                          if (rows.isEmpty) {
                            return const Text('No members yet');
                          }
                          return Column(
                            children: [
                              for (final m in rows)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: ProfilePhotoAvatar(
                                    photoUrl: m.profilePhotoUrl,
                                    radius: 18,
                                  ),
                                  title: Text(m.displayName),
                                  subtitle: Text(
                                    [
                                      m.email.isEmpty
                                          ? 'No email on file'
                                          : m.email,
                                      m.emailVerified
                                          ? 'verified'
                                          : 'unverified',
                                      m.planTier == 'plus' ? 'Plus' : 'Free',
                                    ].join(' · '),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ),
                    AppSectionCard(
                      title: 'Recent admin activity',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          StreamBuilder<List<AdminActivityNotice>>(
                            stream:
                                AdminNotificationService().watchInbox(limit: 5),
                            builder: (context, actSnap) {
                              if (actSnap.hasError) {
                                return Text(
                                  'Could not load activity: ${actSnap.error}',
                                );
                              }
                              if (!actSnap.hasData) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 12),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                );
                              }
                              final items = actSnap.data!;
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
                                      trailing:
                                          const Icon(Icons.chevron_right),
                                      onTap: () => AdminFocus.requestDeepLink(
                                        n.deepLink,
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: widget.onOpenNotifications,
                              child: const Text('Open notification center'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const DeletionRequestsPanel(),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CompanySnapshot {
  const _CompanySnapshot({
    required this.registrations,
    required this.emailVerified,
    required this.plusSubscriptions,
    required this.freeSubscriptions,
    required this.openTargets,
    required this.openFlags,
    required this.openReports,
    required this.openHitl,
    required this.openFeedback,
    required this.deletionsDue,
    required this.knowledgePending,
    required this.partners,
    required this.pendingInvites,
  });

  final int registrations;
  final int emailVerified;
  final int plusSubscriptions;
  final int freeSubscriptions;
  final int openTargets;
  final int openFlags;
  final int openReports;
  final int openHitl;
  final int openFeedback;
  final int deletionsDue;
  final int knowledgePending;
  final int partners;
  final int pendingInvites;
}

class _PriorityFocusCard extends StatelessWidget {
  const _PriorityFocusCard({required this.snapshot});

  final _CompanySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasDeletions = snapshot.deletionsDue > 0;
    final title = hasDeletions
        ? 'Priority: account deletions'
        : snapshot.openFlags > 0
            ? 'Priority: moderation flags'
            : snapshot.openFeedback > 0
                ? 'Priority: member feedback'
                : 'Ops board is clear';
    final detail = hasDeletions
        ? '${snapshot.deletionsDue} member(s) in the 30-day grace window — contact before due.'
        : snapshot.openFlags > 0
            ? '${snapshot.openFlags} open flag(s) need a staff decision.'
            : snapshot.openFeedback > 0
                ? '${snapshot.openFeedback} feedback item(s) waiting.'
                : 'No urgent queues. Check section summaries below.';
    final progress = snapshot.openTargets == 0
        ? 1.0
        : (1.0 -
                (snapshot.openTargets /
                    (snapshot.openTargets + snapshot.registrations.clamp(1, 999))
                        .clamp(1, 999)))
            .clamp(0.05, 1.0);

    return Material(
      color: hasDeletions
          ? scheme.errorContainer.withValues(alpha: 0.55)
          : scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: hasDeletions
              ? scheme.error.withValues(alpha: 0.35)
              : scheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => AdminFocus.request(
          AdminFocusTarget(
            tab: hasDeletions
                ? AdminConsoleTab.dashboard
                : AdminConsoleTab.safety,
            module: hasDeletions ? 'deletions' : 'flags',
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'TODAY’S FOCUS',
                style: GudGideChromeText.sectionTitle(context),
              ),
              const SizedBox(height: 6),
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(detail, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  backgroundColor:
                      scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  color: hasDeletions ? scheme.error : scheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${snapshot.openTargets} open target(s) across Admin',
                style: GudGideChromeText.description(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.accent,
    required this.onTap,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: width,
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 20, color: accent),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(detail, style: GudGideChromeText.description(context)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionSummaryTile extends StatelessWidget {
  const _SectionSummaryTile({
    required this.icon,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: scheme.primary.withValues(alpha: 0.12),
        child: Icon(icon, color: scheme.primary, size: 20),
      ),
      title: Text(title),
      subtitle: Text(detail),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}
