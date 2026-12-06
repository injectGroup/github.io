import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/adaptive/adaptive.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/admin_security_card.dart';
import 'package:gudgide/features/admin/customer_profile_screen.dart';
import 'package:gudgide/services/admin_member_directory.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';

/// Company ops Home — every Admin section’s key stats on one dashboard.
///
/// Layout mirrors the productivity dashboard reference (focus band, queue
/// pills, bento KPI tiles, section breakdowns) while staying on GudGide
/// AppSectionCard / cream–gold chrome. Staff identity lives on
/// [StaffProfileScreen] (header chip), not here.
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

    Future<int> collectionApprox(String name) async {
      try {
        final agg = await _db.collection(name).count().get();
        return agg.count ?? 0;
      } catch (_) {
        final snap = await _db.collection(name).limit(50).get();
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
    final openRights = await count(
      _db
          .collection('accountRightsRequests')
          .where('status', isEqualTo: 'open'),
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
    final partners = await collectionApprox('partners');
    final keywordClusters = await collectionApprox('problemClusters');
    final journeyInsights = await collectionApprox('journeyInsights');
    // Why: relocation profiles live on user docs; approximate via directory cap.
    int relocationProfiles = 0;
    try {
      final relocSnap = await _db
          .collection('users')
          .orderBy('relocationProfile.updatedAt', descending: true)
          .limit(50)
          .get();
      relocationProfiles = relocSnap.docs.length;
    } catch (_) {
      relocationProfiles = 0;
    }
    int pendingInvites = 0;
    int staffAccounts = 0;
    try {
      final inviteSnap =
          await _db.collection('adminInvites').limit(50).get();
      pendingInvites = inviteSnap.docs
          .where((d) => d.data()['acceptedAt'] == null)
          .length;
    } catch (_) {
      pendingInvites = 0;
    }
    try {
      final staffSnap = await _db
          .collection('users')
          .where('roles', arrayContainsAny: ['staff', 'superAdmin'])
          .limit(50)
          .get();
      staffAccounts = staffSnap.docs.length;
    } catch (_) {
      staffAccounts = 0;
    }

    final safetyOpen = openFlags + openReports + openHitl + openRights;
    // Targets = actionable work still on the board (ops clearance goal).
    final openTargets = openFlags +
        openReports +
        openFeedback +
        deletions +
        knowledge +
        openRights;

    return _CompanySnapshot(
      registrations: users,
      emailVerified: verified,
      plusSubscriptions: plus,
      freeSubscriptions: (users - plus).clamp(0, users),
      openTargets: openTargets,
      openFlags: openFlags,
      openReports: openReports,
      openHitl: openHitl,
      openRights: openRights,
      openFeedback: openFeedback,
      deletionsDue: deletions,
      complaintDeletionsDue: complaintDeletions,
      knowledgePending: knowledge,
      partners: partners,
      keywordClusters: keywordClusters,
      journeyInsights: journeyInsights,
      relocationProfiles: relocationProfiles,
      pendingInvites: pendingInvites,
      staffAccounts: staffAccounts,
      safetyOpen: safetyOpen,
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
                  _QueueStatusRow(snapshot: data),
                  const SizedBox(height: 16),
                  Text(
                    'Console at a glance',
                    style: GudGideChromeText.sectionTitle(context),
                  ),
                  const SizedBox(height: 8),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >=
                          AdaptiveBreakpoints.expandedMinWidth;
                      final gap = 12.0;
                      final tileW = wide
                          ? (constraints.maxWidth - gap * 3) / 4
                          : (constraints.maxWidth - gap) / 2;
                      return Wrap(
                        spacing: gap,
                        runSpacing: gap,
                        children: [
                          _KpiCard(
                            width: tileW,
                            icon: GudgideIcon.personAdd,
                            label: 'Members',
                            value: '${data.registrations}',
                            detail: '${data.emailVerified} verified',
                            accent: scheme.primary,
                            wash: scheme.primary.withValues(alpha: 0.08),
                            onTap: () => AdminFocus.requestCustomers(),
                          ),
                          _KpiCard(
                            width: tileW,
                            icon: GudgideIcon.shield,
                            label: 'Safety',
                            value: '${data.safetyOpen}',
                            detail:
                                '${data.openFlags} flags · ${data.openReports} reports',
                            accent: scheme.error,
                            wash: scheme.errorContainer.withValues(alpha: 0.45),
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.safety,
                                module: 'flags',
                              ),
                            ),
                          ),
                          _KpiCard(
                            width: tileW,
                            icon: GudgideIcon.document,
                            label: 'Knowledge',
                            value: '${data.knowledgePending}',
                            detail: data.knowledgePending == 0
                                ? 'Reviews clear'
                                : 'pending corpus review',
                            accent: GudGideColors.info,
                            wash: GudGideColors.info.withValues(alpha: 0.1),
                            onTap: () => AdminFocus.request(
                              AdminFocusTarget(
                                tab: AdminConsoleTab.knowledge,
                                module: data.knowledgePending == 0
                                    ? 'overview'
                                    : 'reviews',
                              ),
                            ),
                          ),
                          _KpiCard(
                            width: tileW,
                            icon: GudgideIcon.handshake,
                            label: 'Partners',
                            value: '${data.partners}',
                            detail: 'in CRM',
                            accent: GudGideColors.success,
                            wash: GudGideColors.success.withValues(alpha: 0.12),
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.partners,
                                module: 'crm',
                              ),
                            ),
                          ),
                          _KpiCard(
                            width: tileW,
                            icon: GudgideIcon.personOff,
                            label: 'Deletions',
                            value: '${data.deletionsDue}',
                            detail: data.complaintDeletionsDue > 0
                                ? '${data.complaintDeletionsDue} complaint'
                                : 'scheduled grace',
                            accent: data.complaintDeletionsDue > 0
                                ? scheme.error
                                : GudGideColors.warning,
                            wash: data.complaintDeletionsDue > 0
                                ? scheme.errorContainer.withValues(alpha: 0.5)
                                : GudGideColors.warning.withValues(alpha: 0.22),
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.dashboard,
                                module: 'deletions',
                              ),
                            ),
                          ),
                          _KpiCard(
                            width: tileW,
                            icon: GudgideIcon.feedback,
                            label: 'Feedback',
                            value: '${data.openFeedback}',
                            detail: data.openFeedback == 0
                                ? 'Inbox clear'
                                : 'open items',
                            accent: GudGideColors.goldBright,
                            wash: GudGideColors.goldBright
                                .withValues(alpha: 0.12),
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.dashboard,
                                module: 'feedback',
                              ),
                            ),
                          ),
                          _KpiCard(
                            width: tileW,
                            icon: GudgideIcon.insights,
                            label: 'Insights',
                            value: '${data.keywordClusters}',
                            detail:
                                '${data.journeyInsights} journey · ${data.relocationProfiles} reloc',
                            accent: scheme.tertiary,
                            wash: scheme.tertiary.withValues(alpha: 0.1),
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.insights,
                                module: 'keywords',
                              ),
                            ),
                          ),
                          if (widget.isSuperAdmin)
                            _KpiCard(
                              width: tileW,
                              icon: GudgideIcon.groups,
                              label: 'Team',
                              value: '${data.staffAccounts}',
                              detail: data.pendingInvites == 0
                                  ? 'No pending invites'
                                  : '${data.pendingInvites} invite(s)',
                              accent: scheme.secondary,
                              wash: scheme.secondary.withValues(alpha: 0.1),
                              onTap: () => AdminFocus.request(
                                const AdminFocusTarget(
                                  tab: AdminConsoleTab.team,
                                  module: 'invites',
                                ),
                              ),
                            )
                          else
                            _KpiCard(
                              width: tileW,
                              icon: GudgideIcon.premium,
                              label: 'Plus',
                              value: '${data.plusSubscriptions}',
                              detail: '${data.freeSubscriptions} Free',
                              accent: GudGideColors.goldBright,
                              wash: GudGideColors.accentGoldWash,
                              onTap: () => AdminFocus.request(
                                const AdminFocusTarget(
                                  tab: AdminConsoleTab.dashboard,
                                  module: 'ops',
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  AppSectionCard(
                    title: 'Dashboard queues',
                    child: Column(
                      children: [
                        _StatRow(
                          icon: GudgideIcon.groups,
                          title: 'Customers',
                          value: '${data.registrations}',
                          detail: widget.canViewCustomerPii
                              ? '${data.plusSubscriptions} Plus · full PII'
                              : '${data.plusSubscriptions} Plus · ops-safe',
                          onTap: () => AdminFocus.requestCustomers(),
                        ),
                        _StatRow(
                          icon: GudgideIcon.personOff,
                          title: 'Account deletions',
                          value: '${data.deletionsDue}',
                          detail: data.complaintDeletionsDue > 0
                              ? '${data.complaintDeletionsDue} with complaint'
                              : '30-day grace window',
                          accent: data.complaintDeletionsDue > 0
                              ? scheme.error
                              : GudGideColors.warning,
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.dashboard,
                              module: 'deletions',
                            ),
                          ),
                        ),
                        _StatRow(
                          icon: GudgideIcon.feedback,
                          title: 'Feedback inbox',
                          value: '${data.openFeedback}',
                          detail: data.openFeedback == 0
                              ? 'Clear'
                              : 'Awaiting review',
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.dashboard,
                              module: 'feedback',
                            ),
                          ),
                        ),
                        if (widget.isSuperAdmin)
                          _StatRow(
                            icon: GudgideIcon.premium,
                            title: 'Subscriptions',
                            value: '${data.plusSubscriptions}',
                            detail: '${data.freeSubscriptions} Free plan',
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.dashboard,
                                module: 'ops',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  AppSectionCard(
                    title: 'Safety',
                    child: Column(
                      children: [
                        _StatRow(
                          icon: GudgideIcon.flag,
                          title: 'Moderation flags',
                          value: '${data.openFlags}',
                          detail: 'Open contact / solicitation flags',
                          accent: data.openFlags > 0 ? scheme.error : null,
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.safety,
                              module: 'flags',
                            ),
                          ),
                        ),
                        _StatRow(
                          icon: GudgideIcon.feedback,
                          title: 'Member reports',
                          value: '${data.openReports}',
                          detail: 'Member-filed cases',
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.safety,
                              module: 'reports',
                            ),
                          ),
                        ),
                        _StatRow(
                          icon: GudgideIcon.supportAgent,
                          title: 'HITL escalations',
                          value: '${data.openHitl}',
                          detail: data.openHitl == 0
                              ? 'No open cases'
                              : 'Human review from Guide',
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.safety,
                              module: 'escalations',
                            ),
                          ),
                        ),
                        _StatRow(
                          icon: GudgideIcon.lock,
                          title: 'Rights desk',
                          value: '${data.openRights}',
                          detail: 'Open subject-access / rights requests',
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.safety,
                              module: 'rights',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppSectionCard(
                    title: 'Knowledge',
                    child: Column(
                      children: [
                        _StatRow(
                          icon: GudgideIcon.document,
                          title: 'Corpus reviews',
                          value: '${data.knowledgePending}',
                          detail: data.knowledgePending == 0
                              ? 'No Tier 1 changes waiting'
                              : 'Approve or leave for now',
                          onTap: () => AdminFocus.request(
                            AdminFocusTarget(
                              tab: AdminConsoleTab.knowledge,
                              module: data.knowledgePending == 0
                                  ? 'overview'
                                  : 'reviews',
                            ),
                          ),
                        ),
                        _StatRow(
                          icon: GudgideIcon.verified,
                          title: 'Training & library',
                          value: '→',
                          detail: 'Tutorials, Guide, topics, ISO inventory',
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.knowledge,
                              module: 'overview',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppSectionCard(
                    title: 'Partners',
                    child: _StatRow(
                      icon: GudgideIcon.handshake,
                      title: 'Partner CRM',
                      value: '${data.partners}',
                      detail: 'Active / pipeline partners',
                      onTap: () => AdminFocus.request(
                        const AdminFocusTarget(
                          tab: AdminConsoleTab.partners,
                          module: 'crm',
                        ),
                      ),
                    ),
                  ),
                  AppSectionCard(
                    title: 'Insights',
                    child: Column(
                      children: [
                        _StatRow(
                          icon: GudgideIcon.tag,
                          title: 'Keyword clusters',
                          value: '${data.keywordClusters}',
                          detail: 'Problem / opportunity demand',
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.insights,
                              module: 'keywords',
                            ),
                          ),
                        ),
                        _StatRow(
                          icon: GudgideIcon.insights,
                          title: 'Journey insights',
                          value: '${data.journeyInsights}',
                          detail: 'Stage stall / completion signals',
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.insights,
                              module: 'journey',
                            ),
                          ),
                        ),
                        _StatRow(
                          icon: GudgideIcon.folder,
                          title: 'Relocation profiles',
                          value: '${data.relocationProfiles}',
                          detail: 'Recent gap profiles (sample)',
                          onTap: () => AdminFocus.request(
                            const AdminFocusTarget(
                              tab: AdminConsoleTab.insights,
                              module: 'relocation',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (widget.isSuperAdmin)
                    AppSectionCard(
                      title: 'Team',
                      child: Column(
                        children: [
                          _StatRow(
                            icon: GudgideIcon.groups,
                            title: 'Staff accounts',
                            value: '${data.staffAccounts}',
                            detail: 'staff + superAdmin roles',
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.team,
                                module: 'privileges',
                              ),
                            ),
                          ),
                          _StatRow(
                            icon: GudgideIcon.mail,
                            title: 'Pending invites',
                            value: '${data.pendingInvites}',
                            detail: data.pendingInvites == 0
                                ? 'None waiting'
                                : 'Awaiting accept',
                            onTap: () => AdminFocus.request(
                              const AdminFocusTarget(
                                tab: AdminConsoleTab.team,
                                module: 'invites',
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
                                        child: AppIcon(
                                          GudgideIcon.groups,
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
                                    planTier: m.planTier,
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
                                trailing: const AppIcon(
                                  GudgideIcon.chevronRight,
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
                          stream: AdminNotificationService()
                              .watchInbox(limit: 5),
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
                                    trailing: const AppIcon(
                                      GudgideIcon.chevronRight,
                                    ),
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
    required this.openRights,
    required this.openFeedback,
    required this.deletionsDue,
    required this.complaintDeletionsDue,
    required this.knowledgePending,
    required this.partners,
    required this.keywordClusters,
    required this.journeyInsights,
    required this.relocationProfiles,
    required this.pendingInvites,
    required this.staffAccounts,
    required this.safetyOpen,
  });

  final int registrations;
  final int emailVerified;
  final int plusSubscriptions;
  final int freeSubscriptions;
  final int openTargets;
  final int openFlags;
  final int openReports;
  final int openHitl;
  final int openRights;
  final int openFeedback;
  final int deletionsDue;
  final int complaintDeletionsDue;
  final int knowledgePending;
  final int partners;
  final int keywordClusters;
  final int journeyInsights;
  final int relocationProfiles;
  final int pendingInvites;
  final int staffAccounts;
  final int safetyOpen;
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
    final deletionAccent =
        hasComplaintDeletions ? scheme.error : GudGideColors.warning;
    final deletionFill = hasComplaintDeletions
        ? scheme.errorContainer.withValues(alpha: 0.55)
        : GudGideColors.warning.withValues(alpha: 0.28);
    final title = hasDeletions
        ? (hasComplaintDeletions
            ? 'Priority: account deletions (complaint)'
            : 'Priority: account deletions')
        : snapshot.openRights > 0
            ? 'Priority: rights requests'
            : snapshot.openFlags > 0
                ? 'Priority: moderation flags'
                : snapshot.openFeedback > 0
                    ? 'Priority: member feedback'
                    : snapshot.knowledgePending > 0
                        ? 'Priority: corpus reviews'
                        : 'Ops board is clear';
    final detail = hasDeletions
        ? hasComplaintDeletions
            ? '${snapshot.complaintDeletionsDue} complaint deletion(s) · '
                '${snapshot.deletionsDue} total in the 30-day grace window.'
            : '${snapshot.deletionsDue} member(s) in the 30-day grace window — '
                'normal deletion, contact before due.'
        : snapshot.openRights > 0
            ? '${snapshot.openRights} rights request(s) need a staff decision.'
            : snapshot.openFlags > 0
                ? '${snapshot.openFlags} open flag(s) need a staff decision.'
                : snapshot.openFeedback > 0
                    ? '${snapshot.openFeedback} feedback item(s) waiting.'
                    : snapshot.knowledgePending > 0
                        ? '${snapshot.knowledgePending} Tier 1 change(s) waiting.'
                        : 'No urgent queues. Scan section stats below.';
    final progress = snapshot.openTargets == 0
        ? 1.0
        : (1.0 -
                (snapshot.openTargets /
                    (snapshot.openTargets +
                            snapshot.registrations.clamp(1, 999))
                        .clamp(1, 999)))
            .clamp(0.05, 1.0);

    AdminFocusTarget focusTarget() {
      if (hasDeletions) {
        return const AdminFocusTarget(
          tab: AdminConsoleTab.dashboard,
          module: 'deletions',
        );
      }
      if (snapshot.openRights > 0) {
        return const AdminFocusTarget(
          tab: AdminConsoleTab.safety,
          module: 'rights',
        );
      }
      if (snapshot.openFlags > 0) {
        return const AdminFocusTarget(
          tab: AdminConsoleTab.safety,
          module: 'flags',
        );
      }
      if (snapshot.openFeedback > 0) {
        return const AdminFocusTarget(
          tab: AdminConsoleTab.dashboard,
          module: 'feedback',
        );
      }
      if (snapshot.knowledgePending > 0) {
        return const AdminFocusTarget(
          tab: AdminConsoleTab.knowledge,
          module: 'reviews',
        );
      }
      return const AdminFocusTarget(
        tab: AdminConsoleTab.safety,
        module: 'flags',
      );
    }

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
        onTap: () => AdminFocus.request(focusTarget()),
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

/// Compact queue pills — Open / Safety / Knowledge (reference “To Do” strip).
class _QueueStatusRow extends StatelessWidget {
  const _QueueStatusRow({required this.snapshot});

  final _CompanySnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Expanded(
          child: _StatusPill(
            label: 'Open',
            value: '${snapshot.openTargets}',
            accent: scheme.primary,
            wash: scheme.primary.withValues(alpha: 0.1),
            onTap: () => AdminFocus.request(
              const AdminFocusTarget(
                tab: AdminConsoleTab.safety,
                module: 'flags',
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatusPill(
            label: 'Safety',
            value: '${snapshot.safetyOpen}',
            accent: scheme.error,
            wash: scheme.errorContainer.withValues(alpha: 0.45),
            onTap: () => AdminFocus.request(
              const AdminFocusTarget(
                tab: AdminConsoleTab.safety,
                module: 'flags',
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatusPill(
            label: 'Knowledge',
            value: '${snapshot.knowledgePending}',
            accent: GudGideColors.success,
            wash: GudGideColors.success.withValues(alpha: 0.12),
            onTap: () => AdminFocus.request(
              AdminFocusTarget(
                tab: AdminConsoleTab.knowledge,
                module: snapshot.knowledgePending == 0
                    ? 'overview'
                    : 'reviews',
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.value,
    required this.accent,
    required this.wash,
    required this.onTap,
  });

  final String label;
  final String value;
  final Color accent;
  final Color wash;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: wash,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: accent.withValues(alpha: 0.25)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Column(
            children: [
              Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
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
    this.wash,
  });

  final double width;
  final GudgideIcon icon;
  final String label;
  final String value;
  final String detail;
  final Color accent;
  final Color? wash;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      width: width,
      child: Material(
        color: wash ?? scheme.surfaceContainerLowest,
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

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.detail,
    required this.onTap,
    this.accent,
  });

  final GudgideIcon icon;
  final String title;
  final String value;
  final String detail;
  final VoidCallback onTap;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = accent ?? scheme.primary;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.12),
        child: AppIcon(icon, color: color, size: 20, forceSvg: true),
      ),
      title: Text(title),
      subtitle: Text(detail),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          const AppIcon(GudgideIcon.chevronRight),
        ],
      ),
      onTap: onTap,
    );
  }
}
