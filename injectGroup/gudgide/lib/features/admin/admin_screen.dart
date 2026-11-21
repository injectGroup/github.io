import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/deletion_requests_panel.dart';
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
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';

/// Segmented ops console for staff / superAdmin / partner.
///
/// Tabs: Overview · Safety · Knowledge · Partners · Insights · Team.
/// Partner-only accounts see Partners (and a short intro) — not staff streams.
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

enum AdminConsoleTab {
  overview,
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
    AdminConsoleTab.overview,
    AdminConsoleTab.safety,
    AdminConsoleTab.knowledge,
    AdminConsoleTab.partners,
    AdminConsoleTab.insights,
    if (isSuper || isStaff) AdminConsoleTab.team,
  ];
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  TabController? _tabs;
  List<AdminConsoleTab> _visible = const [];

  bool get _isSuper => widget.session.roles.contains('superAdmin');
  bool get _isStaff =>
      _isSuper || widget.session.roles.contains('staff');
  bool get _isPartnerOnly =>
      !_isStaff && widget.session.roles.contains('partner');

  String _label(AdminConsoleTab tab) => switch (tab) {
        AdminConsoleTab.overview => 'Overview',
        AdminConsoleTab.safety => 'Safety',
        AdminConsoleTab.knowledge => 'Knowledge',
        AdminConsoleTab.partners => 'Partners',
        AdminConsoleTab.insights => 'Insights',
        AdminConsoleTab.team => 'Team',
      };

  String get _roleBadge {
    if (_isSuper) return 'superAdmin';
    if (_isStaff) return 'staff';
    if (_isPartnerOnly) return 'partner';
    return 'admin';
  }

  @override
  void initState() {
    super.initState();
    _syncTabs();
  }

  @override
  void didUpdateWidget(covariant AdminScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.roles.join() != widget.session.roles.join()) {
      _syncTabs();
    }
  }

  void _syncTabs() {
    final next = adminTabsForRoles(widget.session.roles);
    if (_listEq(_visible, next) && _tabs != null) return;
    _tabs?.dispose();
    _visible = next;
    _tabs = TabController(length: next.length, vsync: this);
    setState(() {});
  }

  bool _listEq(List<AdminConsoleTab> a, List<AdminConsoleTab> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  void dispose() {
    _tabs?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    if (tabs == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Admin',
                      style: GudGideChromeText.pageTitle(context),
                    ),
                  ),
                  Chip(
                    label: Text(_roleBadge),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                _isPartnerOnly
                    ? 'Partner console — manage your organisation CRM.'
                    : _isSuper
                        ? 'Super admin console — safety, knowledge, partners, insights, and team.'
                        : 'Staff console — review queues and knowledge ops.',
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 8),
              TabBar(
                controller: tabs,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                tabs: [for (final t in _visible) Tab(text: _label(t))],
              ),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: tabs,
            children: [
              for (final t in _visible) _buildTab(t),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTab(AdminConsoleTab tab) {
    return switch (tab) {
      AdminConsoleTab.overview => _OverviewTab(
          session: widget.session,
          isSuper: _isSuper,
          feedbackService: widget.feedbackService,
        ),
      AdminConsoleTab.safety => _SafetyTab(isSuper: _isSuper),
      AdminConsoleTab.knowledge => const _KnowledgeTab(),
      AdminConsoleTab.partners => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_isPartnerOnly)
              const AppSectionIntro(
                title: 'Partners',
                child: Text(
                  'Your partner CRM. Staff and super admins use the same surface.',
                ),
              ),
            PartnersPanel(isSuperAdmin: _isSuper),
          ],
        ),
      AdminConsoleTab.insights => const _InsightsTab(),
      AdminConsoleTab.team => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TeamInvitesPanel(
              session: widget.session,
              adminAccess: widget.adminAccess,
            ),
          ],
        ),
    };
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.session,
    required this.isSuper,
    this.feedbackService,
  });

  final SessionState session;
  final bool isSuper;
  final FeedbackService? feedbackService;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const AppSectionIntro(
          title: 'Overview',
          child: Text(
            'Priority deletion follow-ups, feedback inbox, and ops tools. '
            'Safety queues live on the Safety tab.',
          ),
        ),
        const DeletionRequestsPanel(),
        const SizedBox(height: 8),
        FeedbackInboxPanel(
          session: session,
          feedbackService: feedbackService,
        ),
        if (isSuper) ...[
          const SizedBox(height: 8),
          const OpsToolsPanel(),
        ],
      ],
    );
  }
}

class _SafetyTab extends StatelessWidget {
  const _SafetyTab({required this.isSuper});

  final bool isSuper;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const AppSectionIntro(
          title: 'Safety',
          child: Text(
            'Live moderation flags, member reports, HITL escalations, and '
            'reinstate tools for chat bans.',
          ),
        ),
        ModerationFlagsPanel(isSuperAdmin: isSuper),
        if (isSuper) const ReinstateMemberPanel(),
        const MemberReportsPanel(),
        const EscalationQueuePanel(),
      ],
    );
  }
}

class _KnowledgeTab extends StatelessWidget {
  const _KnowledgeTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        AppSectionIntro(
          title: 'Knowledge',
          child: Text(
            'Tier 1 corpus reviews, topic research briefs, and the knowledge library.',
          ),
        ),
        KnowledgeReviewPanel(),
        TopicResearchPanel(),
        KnowledgeLibraryPanel(),
      ],
    );
  }
}

class _InsightsTab extends StatelessWidget {
  const _InsightsTab();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        AppSectionIntro(
          title: 'Insights',
          child: Text(
            'Keyword analytics (live clusters when available), journey insights, '
            'and relocation profile gaps.',
          ),
        ),
        KeywordAnalyticsPanel(),
        JourneyInsightsPanel(),
        RelocationProfilesPanel(),
      ],
    );
  }
}
