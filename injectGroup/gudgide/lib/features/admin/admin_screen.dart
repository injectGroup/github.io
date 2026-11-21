import 'package:flutter/material.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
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
import 'package:gudgide/widgets/profile_photo_avatar.dart';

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

  /// Human-readable role under the header photo (no legal name required).
  String get _roleLabel {
    if (_isSuper) return 'Super admin';
    if (_isStaff) return 'Staff';
    if (_isPartnerOnly) return 'Partner';
    return 'Admin';
  }

  void _openEmployeeProfile() {
    openAppNavTarget(context, 'profile.home');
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
      final openInbox = target.openNotifications;
      setState(() {
        _index = i;
        _module = openInbox ? null : target.module;
      });
      AdminFocus.pending.value = null;
      // Why: deep link admin.notifications pushes Alerts like the Profile bell.
      if (openInbox) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) AdminNotificationsScreen.open(context);
        });
      }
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
    // Why: same as Profile bell — push a dedicated screen; do not switch modules.
    AdminNotificationsScreen.open(context);
  }

  @override
  Widget build(BuildContext context) {
    if (_visible.isEmpty) {
      return const Center(child: Text('No Admin sections for this role'));
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tab = _visible[_index.clamp(0, _visible.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Why: identity lives in the role box — photo + role only; name
              // and edits happen on the Profile tab after tap.
              Tooltip(
                message: 'Open profile',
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
                    onTap: _openEmployeeProfile,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ProfilePhotoAvatar(
                            photoUrl: widget.session.profile.profilePhotoUrl,
                            photoBytes: widget.session.profilePhotoBytes,
                            radius: 36,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _roleLabel,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (!_isPartnerOnly)
                IconButton(
                  tooltip: 'Admin notifications',
                  onPressed: _openNotifications,
                  icon: StreamBuilder<int>(
                    stream: AdminNotificationService().watchUnreadCount(),
                    builder: (context, snap) {
                      final unread =
                          snap.hasError ? 0 : (snap.data ?? 0);
                      return Badge(
                        isLabelVisible: unread > 0,
                        label: Text(unread > 99 ? '99+' : '$unread'),
                        child: AppIcon(
                          GudgideIcon.notifications,
                          size: 22,
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
        Expanded(child: _buildTab(tab)),
        _AdminSectionBottomBar(
          tabs: _visible,
          selectedIndex: _index.clamp(0, _visible.length - 1),
          onSelect: (i) {
            setState(() {
              _index = i;
              _module = null;
            });
          },
        ),
      ],
    );
  }

  Widget _buildTab(AdminConsoleTab tab) {
    // Why: ValueKey forces a fresh module shell per section so Dashboard
    // selection state cannot leak into Safety and blank the body.
    final key = ValueKey('admin-shell-${tab.name}');
    return switch (tab) {
      AdminConsoleTab.dashboard => AdminModuleShell(
          key: key,
          // Why: ownership greeting lives inside AdminDashboardPanel — avoid a
          // second "Dashboard" intro competing with the employee header.
          title: '',
          blurb: '',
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
          key: key,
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
          key: key,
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
          key: key,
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
          key: key,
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
          key: key,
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

/// Custom Admin section bar — always shows icon + label (M3 NavigationBar
/// with 6 destinations often compresses icons away on web).
class _AdminSectionBottomBar extends StatelessWidget {
  const _AdminSectionBottomBar({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<AdminConsoleTab> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return Material(
      color: scheme.surfaceContainerLowest,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: i == selectedIndex
                                  ? scheme.primary.withValues(alpha: 0.18)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              adminTabIcon(tabs[i]),
                              size: 22,
                              color: i == selectedIndex
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            adminTabLabel(tabs[i]),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: i == selectedIndex
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                              fontWeight: i == selectedIndex
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}