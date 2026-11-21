import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/admin/admin_dashboard_panel.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/admin_module_shell.dart';
import 'package:gudgide/features/admin/admin_notifications_panel.dart';
import 'package:gudgide/features/admin/escalation_queue_panel.dart';
import 'package:gudgide/features/admin/feedback_inbox_panel.dart';
import 'package:gudgide/features/admin/journey_insights_panel.dart';
import 'package:gudgide/features/admin/keyword_analytics_panel.dart';
import 'package:gudgide/features/admin/knowledge_library_panel.dart';
import 'package:gudgide/features/admin/knowledge_review_panel.dart';
import 'package:gudgide/features/admin/member_reports_panel.dart';
import 'package:gudgide/features/admin/moderation_flags_panel.dart';
import 'package:gudgide/features/admin/ops_tools_panel.dart';
import 'package:gudgide/features/admin/partners_panel.dart';
import 'package:gudgide/features/admin/reinstate_member_panel.dart';
import 'package:gudgide/features/admin/relocation_profiles_panel.dart';
import 'package:gudgide/features/admin/team_invites_panel.dart';
import 'package:gudgide/features/admin/topic_research_panel.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/features/admin/deletion_requests_panel.dart';
import 'package:gudgide/widgets/app_icon.dart';

export 'package:gudgide/features/admin/admin_console_tab.dart';

/// Segmented ops console — bottom section nav, modular tabs, Dashboard + notifs.
class AdminScreen extends StatefulWidget {
  const AdminScreen({
    super.key,
    required this.session,
    this.adminAccess,
    this.feedbackService,
  });

  final SessionState session;
  final AdminAccessClient? adminAccess;
  final FeedbackService? feedbackService;

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  List<AdminConsoleTab> _visible = const [];
  int _index = 0;
  String? _module;
  VoidCallback? _focusListener;

  bool get _isSuper => widget.session.roles.contains('superAdmin');
  bool get _isStaff =>
      _isSuper || widget.session.roles.contains('staff');
  bool get _isPartnerOnly =>
      !_isStaff && widget.session.roles.contains('partner');

  String get _roleBadge {
    if (_isSuper) return 'superAdmin';
    if (_isStaff) return 'staff';
    if (_isPartnerOnly) return 'partner';
    return 'admin';
  }

  @override
  void initState() {
    super.initState();
    _visible = adminTabsForRoles(widget.session.roles);
    _focusListener = () {
      final target = AdminFocus.pending.value;
      if (target == null || !mounted) return;
      final i = _visible.indexOf(target.tab);
      if (i < 0) return;
      setState(() {
        _index = i;
        _module = target.module;
      });
      AdminFocus.pending.value = null;
    };
    AdminFocus.pending.addListener(_focusListener!);
    // Consume any pending focus set before this screen mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusListener?.call());
  }

  @override
  void didUpdateWidget(covariant AdminScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.roles.join() != widget.session.roles.join()) {
      final next = adminTabsForRoles(widget.session.roles);
      setState(() {
        _visible = next;
        _index = _index.clamp(0, next.isEmpty ? 0 : next.length - 1);
      });
    }
  }

  @override
  void dispose() {
    if (_focusListener != null) {
      AdminFocus.pending.removeListener(_focusListener!);
    }
    super.dispose();
  }

  void _openNotifications() {
    AdminFocus.request(
      const AdminFocusTarget(
        tab: AdminConsoleTab.dashboard,
        module: 'notifications',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_visible.isEmpty) {
      return const Center(child: Text('No Admin sections for this role'));
    }
    final scheme = Theme.of(context).colorScheme;
    final tab = _visible[_index.clamp(0, _visible.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Admin', style: GudGideChromeText.pageTitle(context)),
                    const SizedBox(height: 2),
                    Text(
                      _isPartnerOnly
                          ? 'Partner console'
                          : 'Operations console',
                      style: GudGideChromeText.description(context),
                    ),
                  ],
                ),
              ),
              Chip(
                label: Text(_roleBadge),
                visualDensity: VisualDensity.compact,
                side: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              if (!_isPartnerOnly)
                StreamBuilder<int>(
                  stream: AdminNotificationService().watchUnreadCount(),
                  builder: (context, snap) {
                    final unread = snap.data ?? 0;
                    return IconButton(
                      tooltip: 'Admin notifications',
                      onPressed: _openNotifications,
                      icon: Badge(
                        isLabelVisible: unread > 0,
                        label: Text(unread > 99 ? '99+' : '$unread'),
                        child: AppIcon(
                          GudgideIcon.notifications,
                          size: 22,
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        Expanded(child: _buildTab(tab)),
        Material(
          color: scheme.surfaceContainerLowest,
          elevation: 0,
          child: SafeArea(
            top: false,
            // Why: main shell already clears the glass nav; keep this bar flush.
            bottom: false,
            child: NavigationBar(
              height: 64,
              backgroundColor: scheme.surfaceContainerLowest,
              indicatorColor: scheme.primary.withValues(alpha: 0.16),
              selectedIndex: _index.clamp(0, _visible.length - 1),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (i) {
                setState(() {
                  _index = i;
                  _module = null;
                });
              },
              destinations: [
                for (final t in _visible)
                  NavigationDestination(
                    icon: Icon(adminTabIcon(t)),
                    selectedIcon: Icon(
                      adminTabIcon(t),
                      color: scheme.primary,
                    ),
                    label: adminTabLabel(t),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTab(AdminConsoleTab tab) {
    return switch (tab) {
      AdminConsoleTab.dashboard => AdminModuleShell(
          title: 'Dashboard',
          blurb:
              'KPIs, priority deletions, shortcuts, and the admin notification center.',
          externalModuleId: _module,
          initialModuleId: 'home',
          modules: [
            AdminModule(
              id: 'home',
              label: 'Home',
              icon: Icons.dashboard_outlined,
              subtitle: 'Ops snapshot',
              builder: (_) => AdminDashboardPanel(
                session: widget.session,
                isSuperAdmin: _isSuper,
                onOpenNotifications: _openNotifications,
              ),
            ),
            AdminModule(
              id: 'deletions',
              label: 'Deletions',
              icon: Icons.person_off_outlined,
              builder: (_) => const SingleChildScrollView(
                child: DeletionRequestsPanel(),
              ),
            ),
            AdminModule(
              id: 'feedback',
              label: 'Feedback',
              icon: Icons.feedback_outlined,
              builder: (_) => SingleChildScrollView(
                child: FeedbackInboxPanel(
                  session: widget.session,
                  feedbackService: widget.feedbackService,
                ),
              ),
            ),
            AdminModule(
              id: 'notifications',
              label: 'Alerts',
              icon: Icons.notifications_outlined,
              builder: (_) => const SingleChildScrollView(
                child: AdminNotificationsPanel(),
              ),
            ),
            if (_isSuper)
              AdminModule(
                id: 'ops',
                label: 'Ops',
                icon: Icons.build_outlined,
                builder: (_) => const SingleChildScrollView(
                  child: OpsToolsPanel(),
                ),
              ),
          ],
        ),
      AdminConsoleTab.safety => AdminModuleShell(
          title: 'Safety',
          blurb: 'Flags, reports, HITL queues, and reinstate tools.',
          externalModuleId: _module,
          initialModuleId: 'flags',
          modules: [
            AdminModule(
              id: 'flags',
              label: 'Flags',
              icon: Icons.flag_outlined,
              builder: (_) => SingleChildScrollView(
                child: ModerationFlagsPanel(isSuperAdmin: _isSuper),
              ),
            ),
            AdminModule(
              id: 'reports',
              label: 'Reports',
              icon: Icons.report_outlined,
              builder: (_) => const SingleChildScrollView(
                child: MemberReportsPanel(),
              ),
            ),
            AdminModule(
              id: 'escalations',
              label: 'HITL',
              icon: Icons.support_agent_outlined,
              builder: (_) => const SingleChildScrollView(
                child: EscalationQueuePanel(),
              ),
            ),
            if (_isSuper)
              AdminModule(
                id: 'reinstate',
                label: 'Reinstate',
                icon: Icons.lock_open_outlined,
                builder: (_) => const SingleChildScrollView(
                  child: ReinstateMemberPanel(),
                ),
              ),
          ],
        ),
      AdminConsoleTab.knowledge => AdminModuleShell(
          title: 'Knowledge',
          blurb: 'Corpus reviews, topic research, and the library.',
          externalModuleId: _module,
          initialModuleId: 'reviews',
          modules: [
            AdminModule(
              id: 'reviews',
              label: 'Reviews',
              icon: Icons.rate_review_outlined,
              builder: (_) => const SingleChildScrollView(
                child: KnowledgeReviewPanel(),
              ),
            ),
            AdminModule(
              id: 'topics',
              label: 'Topics',
              icon: Icons.tag_outlined,
              builder: (_) => const SingleChildScrollView(
                child: TopicResearchPanel(),
              ),
            ),
            AdminModule(
              id: 'library',
              label: 'Library',
              icon: Icons.local_library_outlined,
              builder: (_) => const SingleChildScrollView(
                child: KnowledgeLibraryPanel(),
              ),
            ),
          ],
        ),
      AdminConsoleTab.partners => AdminModuleShell(
          title: 'Partners',
          blurb: _isPartnerOnly
              ? 'Your partner CRM.'
              : 'Partner pipeline, notes, and activation.',
          externalModuleId: _module,
          initialModuleId: 'crm',
          modules: [
            AdminModule(
              id: 'crm',
              label: 'CRM',
              icon: Icons.handshake_outlined,
              builder: (_) => SingleChildScrollView(
                child: PartnersPanel(isSuperAdmin: _isSuper),
              ),
            ),
          ],
        ),
      AdminConsoleTab.insights => AdminModuleShell(
          title: 'Insights',
          blurb: 'Keyword analytics, journey insights, relocation gaps.',
          externalModuleId: _module,
          initialModuleId: 'keywords',
          modules: [
            AdminModule(
              id: 'keywords',
              label: 'Keywords',
              icon: Icons.insights_outlined,
              builder: (_) => const SingleChildScrollView(
                child: KeywordAnalyticsPanel(),
              ),
            ),
            AdminModule(
              id: 'journey',
              label: 'Journey',
              icon: Icons.route_outlined,
              builder: (_) => const SingleChildScrollView(
                child: JourneyInsightsPanel(),
              ),
            ),
            AdminModule(
              id: 'relocation',
              label: 'Relocation',
              icon: Icons.flight_takeoff_outlined,
              builder: (_) => const SingleChildScrollView(
                child: RelocationProfilesPanel(),
              ),
            ),
          ],
        ),
      AdminConsoleTab.team => AdminModuleShell(
          title: 'Team',
          blurb: 'Staff invites, acceptance state, and revoke.',
          externalModuleId: _module,
          initialModuleId: 'invites',
          modules: [
            AdminModule(
              id: 'invites',
              label: 'Invites',
              icon: Icons.groups_outlined,
              builder: (_) => SingleChildScrollView(
                child: TeamInvitesPanel(
                  session: widget.session,
                  adminAccess: widget.adminAccess,
                ),
              ),
            ),
          ],
        ),
    };
  }
}