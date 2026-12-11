import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/adaptive/adaptive.dart';
import 'package:gudgide/core/admin_nav_catalog.dart';
import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/widgets/adaptive_two_pane.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/core/customer_privacy.dart';
import 'package:gudgide/features/admin/admin_dashboard_panel.dart';
import 'package:gudgide/features/admin/admin_focus.dart';
import 'package:gudgide/features/admin/admin_guide_floater.dart';
import 'package:gudgide/features/admin/admin_module_shell.dart';
import 'package:gudgide/features/admin/admin_notifications_panel.dart';
import 'package:gudgide/features/admin/admin_security_card.dart';
import 'package:gudgide/features/admin/customers_directory_panel.dart';
import 'package:gudgide/features/admin/escalation_queue_panel.dart';
import 'package:gudgide/features/admin/feedback_inbox_panel.dart';
import 'package:gudgide/features/admin/journey_insights_panel.dart';
import 'package:gudgide/features/admin/journey_rd_panel.dart';
import 'package:gudgide/features/admin/ask_insights_panel.dart';
import 'package:gudgide/features/admin/keyword_analytics_panel.dart';
import 'package:gudgide/features/admin/knowledge_guide_panel.dart';
import 'package:gudgide/features/admin/knowledge_library_panel.dart';
import 'package:gudgide/features/admin/knowledge_overview_panel.dart';
import 'package:gudgide/features/admin/knowledge_review_panel.dart';
import 'package:gudgide/features/admin/staff_training_panel.dart';
import 'package:gudgide/features/admin/staff_private_ai_inbox_panel.dart';
import 'package:gudgide/features/admin/member_reports_panel.dart';
import 'package:gudgide/features/admin/moderation_flags_panel.dart';
import 'package:gudgide/features/admin/ops_tools_panel.dart';
import 'package:gudgide/features/admin/partners_panel.dart';
import 'package:gudgide/features/admin/reinstate_member_panel.dart';
import 'package:gudgide/features/admin/relocation_profiles_panel.dart';
import 'package:gudgide/features/admin/staff_profile_screen.dart';
import 'package:gudgide/features/admin/staff_settings_screen.dart';
import 'package:gudgide/features/admin/team_audit_panel.dart';
import 'package:gudgide/features/admin/team_departments_panel.dart';
import 'package:gudgide/features/admin/team_invites_panel.dart';
import 'package:gudgide/features/admin/team_live_departments_panel.dart';
import 'package:gudgide/features/admin/team_org_hub_panels.dart';
import 'package:gudgide/features/admin/team_people_panel.dart';
import 'package:gudgide/features/admin/team_privileges_panel.dart';
import 'package:gudgide/features/admin/topic_research_panel.dart';
import 'package:gudgide/features/admin/diaspora_briefs_panel.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/services/admin_security_service.dart';
import 'package:gudgide/services/feedback_service.dart';
import 'package:gudgide/services/staff_training_service.dart';
import 'package:gudgide/features/admin/deletion_requests_panel.dart';
import 'package:gudgide/features/admin/rights_requests_panel.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';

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
  String? _customerUid;
  bool _openCustomerPrivateAi = false;
  VoidCallback? _focusListener;
  final _guide = AdminGuideFloaterController();
  final _mfa = AdminMfaService();
  final _training = StaffTrainingService();
  final _security = AdminSecurityService();
  bool? _mfaEnrolled;
  bool? _systemTrainingDone;
  bool _sessionTouched = false;

  bool get _isSuper => widget.session.roles.contains('superAdmin');
  bool get _isStaff =>
      _isSuper || widget.session.roles.contains('staff');
  bool get _isPartnerOnly =>
      !_isStaff && widget.session.roles.contains('partner');
  bool get _canViewCustomerPii => customerCanViewPersonalDetails(
        widget.session.roles,
        privileges: widget.session.adminPrivileges,
      );

  bool get _adminAccessBlocked {
    if (!_isStaff) return false;
    if (_mfaEnrolled == false) return true;
    // Why: System training gates staff/admin only — super admin skips it.
    if (!_isSuper && _systemTrainingDone == false) return true;
    return false;
  }

  bool _hasPriv(String id) =>
      _isSuper || hasAdminPrivilege(widget.session.adminPrivileges, id);

  /// Human-readable role under the header photo (no legal name required).
  String get _roleLabel {
    if (_isSuper) return 'Super admin';
    if (_isStaff) return 'Staff';
    if (_isPartnerOnly) return 'Partner';
    return 'Admin';
  }

  void _openStaffProfile() {
    // Why: Admin identity is employment context — do not open member Profile.
    StaffProfileScreen.open(context, session: widget.session);
  }

  Future<void> _refreshAccessGates() async {
    if (!_isStaff) {
      if (mounted) {
        setState(() {
          _mfaEnrolled = true;
          _systemTrainingDone = true;
        });
      }
      return;
    }
    // Why: staff may choose Email OTP instead of authenticator — either counts.
    final enrolled = widget.session.profile.wantsLoginEmailOtp ||
        await _mfa.hasEnrolledFactors();
    var trainingOk = true;
    // Why: super admin may use the dashboard without System onboarding.
    if (!_isSuper) {
      final uid = (widget.session.profile.uid ?? '').trim();
      if (uid.isNotEmpty) {
        await _training.ensureAssignedSessions(
          uid: uid,
          privileges: widget.session.adminPrivileges,
          isSuperAdmin: _isSuper,
        );
        final sessions = await _training.watchSessions(uid).first;
        trainingOk = sessions['session.system']?.isCompleted == true;
      }
    }
    if (!mounted) return;
    setState(() {
      _mfaEnrolled = enrolled;
      _systemTrainingDone = trainingOk;
    });
  }

  @override
  void initState() {
    super.initState();
    _visible = adminTabsForRoles(
      widget.session.roles,
      privileges: widget.session.adminPrivileges,
    );
    _guide.load();
    _refreshAccessGates();
    _touchAdminDeviceSession();
    _focusListener = () {
      final target = AdminFocus.pending.value;
      if (target == null || !mounted) return;
      // Why: Alerts pop + focus can land mid-frame; apply after the frame so
      // setState and follow-up pushes (dossier / sheets) are navigator-safe.
      final captured = target;
      AdminFocus.pending.value = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _applyAdminFocus(captured);
      });
    };
    AdminFocus.pending.addListener(_focusListener!);
    // Consume any pending focus set before this screen mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusListener?.call());
  }

  @override
  void didUpdateWidget(covariant AdminScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session.roles.join() != widget.session.roles.join() ||
        oldWidget.session.adminPrivileges.join() !=
            widget.session.adminPrivileges.join()) {
      final next = adminTabsForRoles(
        widget.session.roles,
        privileges: widget.session.adminPrivileges,
      );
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
    _guide.dispose();
    super.dispose();
  }

  void _applyAdminFocus(AdminFocusTarget target) {
    final i = _visible.indexOf(target.tab);
    if (i < 0) return;
    final openInbox = target.openNotifications;
    var module = target.module;
    String? unavailableNotice;
    // Why: remap Organization / super-only Team modules so chips never open empty.
    if (!openInbox &&
        target.tab == AdminConsoleTab.team &&
        module != null &&
        module != 'security') {
      final resolved = AdminNavCatalog.resolveDeepLink(
        'admin.team.$module',
        privileges: widget.session.adminPrivileges,
        isSuperAdmin: _isSuper,
      );
      unavailableNotice = resolved.notice;
      final parts = resolved.link.split('.');
      module = parts.length >= 3 ? parts.sublist(2).join('.') : 'departments';
    }
    final openSecurity = module == 'security' || target.module == 'security';
    setState(() {
      _index = i;
      _module = openInbox || openSecurity ? null : module;
      _customerUid = openInbox || openSecurity ? null : target.customerUid;
      _openCustomerPrivateAi =
          !openInbox && !openSecurity && target.openPrivateAi;
    });
    if (unavailableNotice != null) {
      final notice = unavailableNotice;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(content: Text(notice)),
        );
      });
    }
    // Why: deep link admin.notifications pushes Alerts like the Profile bell.
    if (openInbox) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) AdminNotificationsScreen.open(context);
      });
    }
    // Why: admin.team.security opens Staff Settings (Security section), not a Team chip.
    if (openSecurity) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          StaffSettingsScreen.open(context, session: widget.session);
        }
      });
    }
  }

  void _openNotifications() {
    // Why: same as Profile bell — push a dedicated screen; do not switch modules.
    AdminNotificationsScreen.open(context);
  }

  Future<void> _touchAdminDeviceSession() async {
    if (!_isStaff || _sessionTouched) return;
    _sessionTouched = true;
    try {
      final result = await _security.touchSession(nickname: null);
      if (!mounted) return;
      if (result.needsNickname) {
        final controller = TextEditingController();
        final nickname = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text('Name this device'),
            content: TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'e.g. Office MacBook',
                border: OutlineInputBorder(),
                helperText: 'Required the first time Admin runs here.',
              ),
            ),
            actions: [
              FilledButton(
                onPressed: () =>
                    Navigator.pop(ctx, controller.text.trim()),
                child: const Text('Trust device'),
              ),
            ],
          ),
        );
        controller.dispose();
        if (nickname != null && nickname.length >= 2) {
          final again = await _security.touchSession(nickname: nickname);
          if (!mounted) return;
          if (again.needsApproval) {
            TopNoticeMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  again.message ??
                      'Approve this device from another trusted Admin device.',
                ),
              ),
            );
          } else if (again.replacedOthers) {
            TopNoticeMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Super admin: this is now your only active Admin device.',
                ),
              ),
            );
          }
        }
      } else if (result.needsApproval) {
        TopNoticeMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.message ??
                  'Approve this device from another trusted Admin device.',
            ),
          ),
        );
      }
    } catch (e) {
      debugPrint('admin_session_touch_failed: $e');
    }
  }

  Widget _accessGateCard() {
    final needsTraining = !_isSuper && _systemTrainingDone == false;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        AdminSecurityDashboardCard(
          session: widget.session,
          onSecurityChanged: _refreshAccessGates,
        ),
        if (needsTraining) ...[
          const SizedBox(height: 8),
          AppSectionCard(
            title: 'Finish system training',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Complete Knowledge → Training → System onboarding before '
                  'working live queues.',
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonal(
                    onPressed: () {
                      setState(() {
                        final i = _visible.indexOf(AdminConsoleTab.knowledge);
                        if (i >= 0) {
                          _index = i;
                          _module = 'training';
                        }
                      });
                    },
                    child: const Text('Open Training'),
                  ),
                ),
              ],
            ),
          ),
        ],
        TextButton(
          onPressed: _refreshAccessGates,
          child: const Text('Refresh access'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_visible.isEmpty) {
      return const Center(child: Text('No Admin sections for this role'));
    }
    final scheme = Theme.of(context).colorScheme;
    final tab = _visible[_index.clamp(0, _visible.length - 1)];
    final blocked = _adminAccessBlocked;
    // Why: allow Knowledge → Training / Guide while MFA or training incomplete.
    final allowKnowledgeWhileBlocked = blocked &&
        tab == AdminConsoleTab.knowledge &&
        (_module == 'training' ||
            _module == 'guide' ||
            _module == 'overview' ||
            _module == null);

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Row(
        children: [
          // Why: match Admin Alerts bell IconButton size — photo only, role in tooltip.
          ListenableBuilder(
            listenable: widget.session,
            builder: (context, _) {
              return IconButton(
                tooltip: '$_roleLabel · Open staff profile',
                onPressed: _openStaffProfile,
                icon: ProfilePhotoAvatar(
                  photoUrl: widget.session.profile.profilePhotoUrl,
                  photoBytes: widget.session.profilePhotoBytes,
                  radius: 11,
                ),
              );
            },
          ),
          const Spacer(),
          if (_isStaff)
            IconButton(
              tooltip: 'Staff Guide',
              onPressed: () => _guide.toggle(),
              icon: const Icon(Icons.auto_awesome_outlined),
            ),
          if (!_isPartnerOnly)
            IconButton(
              tooltip: 'Admin notifications',
              onPressed: _openNotifications,
              icon: StreamBuilder<int>(
                stream: AdminNotificationService().watchUnreadCount(),
                builder: (context, snap) {
                  final unread = snap.hasError ? 0 : (snap.data ?? 0);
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
    );

    final body = Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: blocked && !allowKnowledgeWhileBlocked
              ? _accessGateCard()
              : _buildTab(tab),
        ),
        if (_isStaff)
          AdminGuideFloater(
            session: widget.session,
            controller: _guide,
          ),
      ],
    );

    void selectSection(int i) {
      setState(() {
        _index = i;
        _module = null;
        _customerUid = null;
        _openCustomerPrivateAi = false;
      });
    }

    // Why: wide / hinge — section list | console instead of bottom section bar.
    if (AdaptiveWindow.of(context).useTwoPane) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(
            child: AdaptiveTwoPane(
              paneProportion: 0.26,
              startPane: Material(
                color: scheme.surfaceContainerLowest,
                child: ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _visible.length,
                  itemBuilder: (context, i) {
                    final t = _visible[i];
                    return ListTile(
                      selected: i == _index.clamp(0, _visible.length - 1),
                      leading: AppIcon(adminTabIcon(t), size: 22),
                      title: Text(adminTabLabel(t)),
                      onTap: () => selectSection(i),
                    );
                  },
                ),
              ),
              endPane: body,
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(child: body),
        _AdminSectionBottomBar(
          tabs: _visible,
          selectedIndex: _index.clamp(0, _visible.length - 1),
          onSelect: selectSection,
        ),
      ],
    );
  }

  Widget _buildTab(AdminConsoleTab tab) {
    // Why: ValueKey forces a fresh module shell per section so Dashboard
    // selection state cannot leak into Safety and blank the body.
    // Include customer deep-link uid so CustomersPanel remounts when focus changes.
    final key = ValueKey(
      'admin-shell-${tab.name}-${_customerUid ?? ''}'
      '${_openCustomerPrivateAi ? '-pai' : ''}',
    );
    return switch (tab) {
      AdminConsoleTab.dashboard => AdminModuleShell(
          key: key,
          // Why: Dashboard home is the ops snapshot — no competing intro.
          title: '',
          blurb: '',
          externalModuleId: _module,
          initialModuleId: _hasPriv(AdminPrivilege.dashboard)
              ? 'home'
              : (_hasPriv(AdminPrivilege.customers)
                  ? 'customers'
                  : (_hasPriv(AdminPrivilege.deletions)
                      ? 'deletions'
                      : 'feedback')),
          modules: [
            if (_hasPriv(AdminPrivilege.dashboard))
              AdminModule(
                id: 'home',
                label: 'Home',
                icon: GudgideIcon.home,
                subtitle: 'All-section stats',
                builder: (_) => AdminDashboardPanel(
                  session: widget.session,
                  isSuperAdmin: _isSuper,
                  canViewCustomerPii: _canViewCustomerPii,
                  onOpenNotifications: _openNotifications,
                ),
              ),
            if (_hasPriv(AdminPrivilege.customers))
              AdminModule(
                id: 'customers',
                label: 'Customers',
                icon: GudgideIcon.groups,
                subtitle: _canViewCustomerPii ? 'Full PII' : 'Ops-safe',
                builder: (_) => CustomersDirectoryPanel(
                  canViewPersonalDetails: _canViewCustomerPii,
                  initialOpenUid: _customerUid,
                  initialOpenPrivateAi: _openCustomerPrivateAi,
                  session: widget.session,
                ),
              ),
            if (_hasPriv(AdminPrivilege.deletions))
              AdminModule(
                id: 'deletions',
                label: 'Deletions',
                icon: GudgideIcon.personOff,
                builder: (_) => const SingleChildScrollView(
                  child: DeletionRequestsPanel(),
                ),
              ),
            if (_hasPriv(AdminPrivilege.feedback))
              AdminModule(
                id: 'feedback',
                label: 'Feedback',
                icon: GudgideIcon.feedback,
                builder: (_) => FeedbackInboxPanel(
                  session: widget.session,
                  feedbackService: widget.feedbackService,
                  canViewPersonalDetails: _canViewCustomerPii,
                ),
              ),
            if (_isSuper)
              AdminModule(
                id: 'ops',
                label: 'Ops',
                icon: GudgideIcon.settings,
                builder: (_) => const SingleChildScrollView(
                  child: OpsToolsPanel(),
                ),
              ),
          ],
        ),
      AdminConsoleTab.safety => AdminModuleShell(
          key: key,
          title: 'Safety',
          blurb: 'Flags, reports, HITL, rights desk, and reinstate tools.',
          externalModuleId: _module,
          initialModuleId: 'flags',
          modules: [
            AdminModule(
              id: 'flags',
              label: 'Flags',
              icon: GudgideIcon.flag,
              builder: (_) => ModerationFlagsPanel(
                isSuperAdmin: _isSuper,
                canViewPersonalDetails: _canViewCustomerPii,
              ),
            ),
            AdminModule(
              id: 'reports',
              label: 'Reports',
              icon: GudgideIcon.warning,
              builder: (_) => const MemberReportsPanel(),
            ),
            AdminModule(
              id: 'escalations',
              label: 'HITL',
              icon: GudgideIcon.supportAgent,
              builder: (_) => EscalationQueuePanel(
                canViewPersonalDetails: _canViewCustomerPii,
                session: widget.session,
              ),
            ),
            AdminModule(
              id: 'privateAi',
              label: 'Private AI',
              icon: GudgideIcon.chat,
              builder: (_) => StaffPrivateAiInboxPanel(
                session: widget.session,
              ),
            ),
            if (_hasPriv(AdminPrivilege.deletions) ||
                _hasPriv(AdminPrivilege.safety) ||
                _isSuper)
              AdminModule(
                id: 'rights',
                label: 'Rights',
                icon: GudgideIcon.verifiedUser,
                builder: (_) => const RightsRequestsPanel(),
              ),
            if (_isSuper)
              AdminModule(
                id: 'reinstate',
                label: 'Reinstate',
                icon: GudgideIcon.lockOpen,
                builder: (_) => const SingleChildScrollView(
                  child: ReinstateMemberPanel(),
                ),
              ),
          ],
        ),
      AdminConsoleTab.knowledge => AdminModuleShell(
          key: key,
          title: 'Knowledge',
          blurb:
              'Staff tutorials, training, AI Guide, corpus reviews, topics, and library.',
          externalModuleId: _module,
          initialModuleId: 'overview',
          modules: [
            AdminModule(
              id: 'overview',
              label: 'Overview',
              icon: GudgideIcon.home,
              builder: (_) => KnowledgeOverviewPanel(session: widget.session),
            ),
            AdminModule(
              id: 'training',
              label: 'Training',
              icon: GudgideIcon.verified,
              builder: (_) => StaffTrainingPanel(session: widget.session),
            ),
            AdminModule(
              id: 'guide',
              label: 'Guide',
              icon: GudgideIcon.chat,
              builder: (_) => KnowledgeGuidePanel(
                session: widget.session,
                onOpenFloatingGuide: () => _guide.setOpen(true),
              ),
            ),
            AdminModule(
              id: 'reviews',
              label: 'Reviews',
              icon: GudgideIcon.feedback,
              builder: (_) => const KnowledgeReviewPanel(),
            ),
            AdminModule(
              id: 'topics',
              label: 'Topics',
              icon: GudgideIcon.tag,
              builder: (_) => const TopicResearchPanel(),
            ),
            AdminModule(
              id: 'library',
              label: 'Library',
              icon: GudgideIcon.document,
              builder: (_) => KnowledgeLibraryPanel(session: widget.session),
            ),
            AdminModule(
              id: 'briefs',
              label: 'Briefs',
              icon: GudgideIcon.chat,
              builder: (_) => DiasporaBriefsPanel(session: widget.session),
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
              icon: GudgideIcon.handshake,
              builder: (_) => PartnersPanel(isSuperAdmin: _isSuper),
            ),
          ],
        ),
      AdminConsoleTab.insights => AdminModuleShell(
          key: key,
          title: 'Insights',
          blurb:
              'Keyword analytics, journey insights, Journey R&D, relocation gaps, Ask Insights.',
          externalModuleId: _module,
          initialModuleId: 'keywords',
          modules: [
            AdminModule(
              id: 'keywords',
              label: 'Keywords',
              icon: GudgideIcon.insights,
              builder: (_) => const SingleChildScrollView(
                child: KeywordAnalyticsPanel(),
              ),
            ),
            AdminModule(
              id: 'journey',
              label: 'Journey',
              icon: GudgideIcon.route,
              builder: (_) => const JourneyInsightsPanel(),
            ),
            AdminModule(
              id: 'journey_rd',
              label: 'Journey R&D',
              icon: GudgideIcon.document,
              builder: (_) => const JourneyRdPanel(),
            ),
            AdminModule(
              id: 'relocation',
              label: 'Relocation',
              icon: GudgideIcon.flightTakeoff,
              builder: (_) => RelocationProfilesPanel(
                canViewPersonalDetails: _canViewCustomerPii,
              ),
            ),
            if (FeatureFlags.adminAskInsights)
              AdminModule(
                id: 'ask',
                label: 'Ask',
                icon: GudgideIcon.chat,
                builder: (_) => AskInsightsPanel(session: widget.session),
              ),
          ],
        ),
      AdminConsoleTab.team => AdminModuleShell(
          key: key,
          title: 'Team',
          blurb: FeatureFlags.organization
              ? 'Live org, invites, privileges, meetings, and audit.'
              : 'Departments catalog, invites, privilege packs, and audit.',
          externalModuleId: _module,
          initialModuleId: 'invites',
          modules: [
            AdminModule(
              id: 'invites',
              label: 'Invites',
              icon: GudgideIcon.groups,
              builder: (_) => SingleChildScrollView(
                child: TeamInvitesPanel(
                  session: widget.session,
                  adminAccess: widget.adminAccess,
                ),
              ),
            ),
            AdminModule(
              id: 'departments',
              label: 'Departments',
              icon: GudgideIcon.folder,
              subtitle: FeatureFlags.organization ? 'Live roster' : 'Catalog',
              builder: (_) => SingleChildScrollView(
                child: FeatureFlags.organization
                    ? TeamLiveDepartmentsPanel(session: widget.session)
                    : const TeamDepartmentsPanel(),
              ),
            ),
            if (FeatureFlags.organization)
              AdminModule(
                id: 'people',
                label: 'People',
                icon: GudgideIcon.user,
                subtitle: 'Directory',
                builder: (_) => SingleChildScrollView(
                  child: TeamPeoplePanel(
                    session: widget.session,
                    adminAccess: widget.adminAccess,
                  ),
                ),
              ),
            if (_isSuper)
              AdminModule(
                id: 'privileges',
                label: 'Privileges',
                icon: GudgideIcon.lock,
                subtitle: 'Assign Admin access',
                builder: (_) => SingleChildScrollView(
                  child: TeamPrivilegesPanel(
                    session: widget.session,
                    adminAccess: widget.adminAccess,
                  ),
                ),
              ),
            if (_isSuper)
              AdminModule(
                id: 'audit',
                label: 'Audit',
                icon: GudgideIcon.insights,
                subtitle: 'PII · privileges',
                builder: (_) => const SingleChildScrollView(
                  child: TeamAuditPanel(),
                ),
              ),
            if (FeatureFlags.organization) ...[
              AdminModule(
                id: 'meetings',
                label: 'Meetings',
                icon: GudgideIcon.calendarDay,
                builder: (_) => SingleChildScrollView(
                  child: TeamMeetingsPanel(session: widget.session),
                ),
              ),
              AdminModule(
                id: 'targets',
                label: 'Targets',
                icon: GudgideIcon.insights,
                subtitle: 'OKRs',
                builder: (_) => SingleChildScrollView(
                  child: TeamTargetsPanel(session: widget.session),
                ),
              ),
              AdminModule(
                id: 'promotions',
                label: 'Promotions',
                icon: GudgideIcon.checkCircle,
                builder: (_) => SingleChildScrollView(
                  child: TeamPromotionsPanel(session: widget.session),
                ),
              ),
              AdminModule(
                id: 'employment',
                label: 'Employment',
                icon: GudgideIcon.document,
                subtitle: 'Checklist',
                builder: (_) => const SingleChildScrollView(
                  child: TeamEmploymentChecklistPanel(),
                ),
              ),
            ],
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
                            child: AppIcon(
                              adminTabIcon(tabs[i]),
                              size: 22,
                              color: i == selectedIndex
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                              forceSvg: true,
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