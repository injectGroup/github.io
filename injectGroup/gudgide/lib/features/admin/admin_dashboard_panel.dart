import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/admin_security_card.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/services/admin_member_directory.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Company ops Dashboard — focus band + KPI grid + section queues.
///
/// Staff identity lives on [StaffProfileScreen] (header chip), not here.
/// Visual language stays GudGide AppSectionCard / cream–gold chrome.
class AdminDashboardPanel extends StatefulWidget {
  const AdminDashboardPanel({
    super.key,
    this.session,
    this.isSuperAdmin = false,
    this.canViewCustomerPii = false,
    this.firestore,
    this.directory,
    this.onOpenNotifications,
  });

  /// When set, shows the polished Sign-in security card.
  final SessionState? session;

  final bool isSuperAdmin;

  /// Super admin only — staff see ops-safe registration rows (App Store gate).
  final bool canViewCustomerPii;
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
    // Why: complaint deletions stay red; normal ones are orange priority. Count
    // from the open queue so a missing composite index cannot blank the dash.
    var complaintDeletions = 0;
    try {
      final deletionSnap = await _db
          .collection('accountDeletionRequests')
          .where('status', isEqualTo: 'scheduled')
          .limit(50)
          .get();
      complaintDeletions = deletionSnap.docs
          .where((d) => d.data()['hasComplaint'] == true)
          .length;
    } catch (_) {
      complaintDeletions = 0;
    }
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
      complaintDeletionsDue: complaintDeletions,
      knowledgePending: knowledge,
      partners: partners,
      pendingInvites: pendingInvites,
    );
  }

  Future<void> _refresh() async {
    setState(() => _snapshot = _loadSnapshot());
    await _snapshot;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          FutureBuilder<_CompanySnapshot>(
            future: _snapshot,
            builder: (context, snap) {
              final data = snap.data;
              if (snap.hasError) {
                return Text('Could not load company snapshot: ${snap.error}');
              }
              if (data == null) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.session != null)
                      AdminSecurityDashboardCard(session: widget.session!),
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
                              icon: GudgideIcon.personAdd,
                              label: 'Registrations',
                              value: '${data.registrations}',
                              detail:
                                  '${data.emailVerified} email verified',
                              accent: scheme.primary,
                              onTap: () => AdminFocus.requestCustomers(),
                            ),
                            _KpiCard(
                              width: tileW,
                              icon: GudgideIcon.premium,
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
                              icon: GudgideIcon.flag,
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
                              icon: GudgideIcon.shield,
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
                            icon: GudgideIcon.groups,
                            title: 'Customers',
                            detail: widget.canViewCustomerPii
                                ? '${data.registrations} members · full PII'
                                : '${data.registrations} members · ops-safe',
                            onTap: () => AdminFocus.requestCustomers(),
                          ),
                          _SectionSummaryTile(
                            icon: GudgideIcon.document,
                            title: 'Knowledge',
                            detail: data.knowledgePending == 0
                                ? 'No reviews waiting'
                                : '${data.knowledgePending} pending review',
                            onTap: () => AdminFocus.request(
                              AdminFocusTarget(
                                tab: AdminConsoleTab.knowledge,
                                module: data.knowledgePending == 0
                                    ? 'overview'
                                    : 'reviews',
                              ),
                            ),
                          ),
                          _SectionSummaryTile(
                            icon: GudgideIcon.handshake,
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
                            icon: GudgideIcon.insights,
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
                              icon: GudgideIcon.groups,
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
                            icon: GudgideIcon.feedback,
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
                            icon: GudgideIcon.supportAgent,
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
                          final canPii = widget.canViewCustomerPii;
                          return Column(
                            children: [
                              for (final m in rows)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: canPii
                                      ? ProfilePhotoAvatar(
                                          photoUrl: m.profilePhotoUrl,
                                          radius: 18,
                                        )
                                      : CircleAvatar(
                                          radius: 18,
                                          child: AppIcon(GudgideIcon.groups,
                                            size: 18,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                  title: Text(
                                    CustomerDisplay.title(
                                      canViewPersonalDetails: canPii,
                                      uid: m.uid,
                                      fullLegalName: m.fullLegalName,
                                      email: m.email,
                                    ),
                                  ),
                                  subtitle: Text(
                                    CustomerDisplay.subtitle(
                                      canViewPersonalDetails: canPii,
                                      uid: m.uid,
                                      email: m.email,
                                      planTier: m.planTier,
                                      emailVerified: m.emailVerified,
                                    ),
                                  ),
                                  trailing: const AppIcon(GudgideIcon.chevronRight,
                                  ),
                                  onTap: () => CustomerProfileScreen.open(
                                    context,
                                    uid: m.uid,
                                    canViewPersonalDetails: canPii,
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
                                          const AppIcon(GudgideIcon.chevronRight),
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
                              child: const Text('Open alerts'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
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
    required this.complaintDeletionsDue,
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
  final int complaintDeletionsDue;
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
    // Why: complaint deletions are red emergencies; normal deletions stay orange
    // priority so staff still see them without mistaking every leave for a complaint.
    final hasComplaintDeletions = snapshot.complaintDeletionsDue > 0;
    final deletionAccent = hasComplaintDeletions
        ? scheme.error
        : GudGideColors.warning;
    final deletionFill = hasComplaintDeletions
        ? scheme.errorContainer.withValues(alpha: 0.55)
        : GudGideColors.warning.withValues(alpha: 0.28);
    final title = hasDeletions
        ? (hasComplaintDeletions
            ? 'Priority: account deletions (complaint)'
            : 'Priority: account deletions')
        : snapshot.openFlags > 0
            ? 'Priority: moderation flags'
            : snapshot.openFeedback > 0
                ? 'Priority: member feedback'
                : 'Ops board is clear';
    final detail = hasDeletions
        ? hasComplaintDeletions
            ? '${snapshot.complaintDeletionsDue} complaint deletion(s) · '
                '${snapshot.deletionsDue} total in the 30-day grace window.'
            : '${snapshot.deletionsDue} member(s) in the 30-day grace window — '
                'normal deletion, contact before due.'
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
      color: hasDeletions ? deletionFill : scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: hasDeletions
              ? deletionAccent.withValues(alpha: 0.45)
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
                  color: hasDeletions ? deletionAccent : scheme.primary,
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
  final GudgideIcon icon;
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
                AppIcon(icon, size: 20, color: accent, forceSvg: true),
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

  final GudgideIcon icon;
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
        child: AppIcon(icon, color: scheme.primary, size: 20, forceSvg: true),
      ),
      title: Text(title),
      subtitle: Text(detail),
      trailing: const AppIcon(GudgideIcon.chevronRight),
      onTap: onTap,
    );
  }
}
