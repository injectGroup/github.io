import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/staff_id.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/admin/staff_stat_detail_screen.dart';
import 'package:gudgide/features/profile/profile_photo_editor.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/ops_email_prefs_service.dart';
import 'package:gudgide/services/staff_contribution_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Staff / super-admin employment profile — separate from the member Profile tab.
///
/// Why: Staff ID card leads; contribution KPIs deep-link to work detail. Super
/// admins can open another staffer's card and assign roles (including promote).
class StaffProfileScreen extends StatefulWidget {
  const StaffProfileScreen({
    super.key,
    required this.session,
    this.subjectUid,
    this.contributionService,
    this.adminAccess,
  });

  final SessionState session;

  /// When set (and different from self), loads that staffer's card — super admin.
  final String? subjectUid;
  final StaffContributionService? contributionService;
  final AdminAccessClient? adminAccess;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    String? subjectUid,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StaffProfileScreen(
          session: session,
          subjectUid: subjectUid,
        ),
      ),
    );
  }

  @override
  State<StaffProfileScreen> createState() => _StaffProfileScreenState();
}

class _StaffProfileScreenState extends State<StaffProfileScreen> {
  late final StaffContributionService _contrib =
      widget.contributionService ?? StaffContributionService();
  late final AdminAccessClient _admin =
      widget.adminAccess ?? AdminAccessService();
  late Future<StaffContributionSnapshot> _future;
  late String _uid;
  bool _rolesBusy = false;

  bool get _isSelf {
    final self = widget.session.profile.uid;
    return widget.subjectUid == null ||
        widget.subjectUid!.isEmpty ||
        widget.subjectUid == self;
  }

  bool get _viewerIsSuper =>
      widget.session.roles.contains('superAdmin');

  @override
  void initState() {
    super.initState();
    _uid = _resolveUid();
    _future = _contrib.load(_uid);
  }

  @override
  void didUpdateWidget(covariant StaffProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _resolveUid();
    if (next != _uid) {
      _uid = next;
      _future = _contrib.load(_uid);
    }
  }

  String _resolveUid() {
    if (!_isSelf && (widget.subjectUid?.isNotEmpty ?? false)) {
      return widget.subjectUid!;
    }
    return widget.session.profile.uid ?? '';
  }

  void _reload() {
    setState(() => _future = _contrib.load(_uid));
  }

  String _roleTitle(StaffContributionSnapshot snap) {
    if (snap.isSuperAdmin) return 'Super admin';
    if (snap.isStaff) return 'Staff';
    if (snap.roles.contains('partner')) return 'Partner';
    return 'Admin';
  }

  String _roleKey(StaffContributionSnapshot snap) {
    if (snap.isSuperAdmin) return 'superAdmin';
    if (snap.isStaff) return 'staff';
    if (snap.roles.contains('partner')) return 'partner';
    return 'admin';
  }

  String _defaultJobTitle(StaffContributionSnapshot snap) {
    if (snap.isSuperAdmin) return 'Platform owner · Super admin';
    if (snap.isStaff) return 'Operations staff';
    if (snap.roles.contains('partner')) return 'Partner operator';
    return 'Admin operator';
  }

  String _defaultDepartment(StaffContributionSnapshot snap) {
    if (snap.roles.contains('partner') && !snap.isStaff) return 'Partners';
    if (snap.isSuperAdmin) return 'Platform · Safety · Knowledge · Team';
    return 'Operations';
  }

  String _jobTitle(StaffContributionSnapshot snap) {
    if (_isSelf) {
      final custom = widget.session.profile.staffJobTitle.trim();
      return custom.isEmpty ? _defaultJobTitle(snap) : custom;
    }
    final custom = snap.staffJobTitle.trim();
    return custom.isEmpty ? _defaultJobTitle(snap) : custom;
  }

  String _department(StaffContributionSnapshot snap) {
    if (_isSelf) {
      final custom = widget.session.profile.staffDepartment.trim();
      return custom.isEmpty ? _defaultDepartment(snap) : custom;
    }
    final custom = snap.staffDepartment.trim();
    return custom.isEmpty ? _defaultDepartment(snap) : custom;
  }

  String _displayName(StaffContributionSnapshot snap) {
    if (_isSelf) {
      final full = widget.session.profile.fullLegalName.trim();
      if (full.isNotEmpty) return full;
      final email = widget.session.profile.email.trim();
      if (email.contains('@')) return email.split('@').first;
      return 'Staff member';
    }
    return snap.displayName;
  }

  String _workEmail(StaffContributionSnapshot snap) {
    if (_isSelf) {
      final email = widget.session.profile.email.trim();
      return email.isEmpty ? 'Not on file' : email;
    }
    return snap.email.isEmpty ? 'Not on file' : snap.email;
  }

  Future<void> _editField(
    BuildContext context, {
    required String title,
    required String initial,
    required Future<void> Function(String value) onSave,
  }) async {
    final controller = TextEditingController(text: initial);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
            ),
            onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (next == null) return;
    try {
      await onSave(next);
      if (context.mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Saved.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not save.')),
        );
      }
    }
  }

  Future<void> _saveJobTitle(String value) async {
    widget.session.patchProfile((cur) => cur.copyWith(staffJobTitle: value));
    await AuthService().persistProfile(widget.session);
  }

  Future<void> _saveDepartment(String value) async {
    widget.session.patchProfile((cur) => cur.copyWith(staffDepartment: value));
    await AuthService().persistProfile(widget.session);
  }

  Future<void> _applyRoles(
    StaffContributionSnapshot snap,
    List<String> roles,
  ) async {
    if (_rolesBusy) return;
    setState(() => _rolesBusy = true);
    final result = await _admin.setStaffRoles(
      widget.session,
      userId: snap.uid,
      roles: roles,
    );
    if (!mounted) return;
    setState(() => _rolesBusy = false);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'Roles updated for ${snap.displayName}'
              : (result.message ?? 'Could not update roles'),
        ),
      ),
    );
    if (result.ok) _reload();
  }

  void _openStat(StaffStatKind kind, StaffContributionSnapshot snap) {
    StaffStatDetailScreen.open(
      context,
      kind: kind,
      uid: snap.uid,
      snapshot: snap,
      service: _contrib,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: Text(_isSelf ? 'Staff ID' : 'Staff profile'),
          ),
          body: FutureBuilder<StaffContributionSnapshot>(
            future: _future,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Could not load Staff ID: ${snap.error}'),
                  ),
                );
              }
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              return _buildBody(context, snap.data!);
            },
          ),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, StaffContributionSnapshot contrib) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badgeId = staffBadgeIdForUid(contrib.uid.isNotEmpty ? contrib.uid : null);
    final roleTitle = _roleTitle(contrib);
    final qrPayload = staffQrPayload(
      uid: contrib.uid.isNotEmpty ? contrib.uid : null,
      role: _roleKey(contrib),
      badgeId: badgeId,
    );
    final jobTitle = _jobTitle(contrib);
    final department = _department(contrib);
    final displayName = _displayName(contrib);
    final workEmail = _workEmail(contrib);
    final accessLabels = adminTabsForRoles(
      contrib.roles,
      privileges: contrib.privileges,
    ).map(adminTabLabel).toList();
    final photoUrl = _isSelf
        ? widget.session.profile.profilePhotoUrl
        : contrib.profilePhotoUrl;
    final photoBytes = _isSelf ? widget.session.profilePhotoBytes : null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        _StaffIdCard(
          displayName: displayName,
          jobTitle: jobTitle,
          roleTitle: roleTitle,
          workEmail: workEmail,
          department: department,
          badgeId: badgeId,
          qrPayload: qrPayload,
          photoUrl: photoUrl,
          photoBytes: photoBytes,
          canEditPhoto: _isSelf,
          onOpenPhoto: _isSelf
              ? () => ProfilePhotoEditor.openCurrent(context, widget.session)
              : () {},
          onChangePhoto: _isSelf
              ? () => ProfilePhotoEditor.pickAndUpload(context, widget.session)
              : () {},
        ),
        if (_isSelf)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: InlineNoticeHost(slotId: ProfilePhotoEditor.noticeSlotId),
          ),
        const SizedBox(height: 14),
        _StaffContributionStatsStrip(
          snapshot: contrib,
          onOpen: (kind) => _openStat(kind, contrib),
        ),
        const SizedBox(height: 12),
        if (!_isSelf && _viewerIsSuper)
          _StaffRoleAssignmentCard(
            snapshot: contrib,
            busy: _rolesBusy,
            onApply: (roles) => _applyRoles(contrib, roles),
          ),
        AppSectionCard(
          title: 'Employment',
          child: Column(
            children: [
              if (_isSelf) ...[
                _EditableTile(
                  label: 'Job title',
                  value: jobTitle,
                  onEdit: () => _editField(
                    context,
                    title: 'Job title',
                    initial: widget.session.profile.staffJobTitle.trim().isEmpty
                        ? _defaultJobTitle(contrib)
                        : widget.session.profile.staffJobTitle,
                    onSave: _saveJobTitle,
                  ),
                ),
                _EditableTile(
                  label: 'Department',
                  value: department,
                  onEdit: () => _editField(
                    context,
                    title: 'Department',
                    initial:
                        widget.session.profile.staffDepartment.trim().isEmpty
                            ? _defaultDepartment(contrib)
                            : widget.session.profile.staffDepartment,
                    onSave: _saveDepartment,
                  ),
                ),
              ] else ...[
                _InfoTile(label: 'Job title', value: jobTitle),
                _InfoTile(label: 'Department', value: department),
              ],
              _InfoTile(label: 'Work email', value: workEmail),
              _InfoTile(label: 'Role', value: roleTitle),
              _InfoTile(
                label: 'Staff ID',
                value: badgeId,
                trailing: IconButton(
                  tooltip: 'Copy staff ID',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: badgeId));
                    if (context.mounted) {
                      TopNoticeMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Staff ID copied.')),
                      );
                    }
                  },
                  icon: const AppIcon(GudgideIcon.copy, size: 18),
                ),
              ),
              const _InfoTile(
                label: 'Employment status',
                value: 'Active',
              ),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Company',
          child: Column(
            children: [
              const _InfoTile(
                label: 'Employer',
                value: GudGideLegal.ukCompanyName,
              ),
              const _InfoTile(
                label: 'Trading as',
                value: GudGideLegal.tradingName,
              ),
              const _InfoTile(
                label: 'Company number',
                value: GudGideLegal.ukCompanyNumber,
              ),
              const _InfoTile(
                label: 'Jurisdiction',
                value: GudGideLegal.ukJurisdiction,
              ),
              const _InfoTile(
                label: 'Team contact',
                value: GudGideLegal.contactEmail,
              ),
            ],
          ),
        ),
        AppSectionCard(
          title: 'Console access',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (accessLabels.isEmpty)
                Text(
                  'No Admin sections for this role.',
                  style: theme.textTheme.bodyMedium,
                )
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final label in accessLabels)
                      Chip(
                        label: Text(label),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        backgroundColor:
                            scheme.primaryContainer.withValues(alpha: 0.55),
                      ),
                  ],
                ),
            ],
          ),
        ),
        if (_isSelf &&
            (widget.session.roles.contains('staff') ||
                widget.session.roles.contains('superAdmin')))
          const _StaffOpsEmailNotificationsCard(),
      ],
    );
  }
}

/// Contribution KPIs — each tile opens full detail / Admin deep-link.
class _StaffContributionStatsStrip extends StatelessWidget {
  const _StaffContributionStatsStrip({
    required this.snapshot,
    required this.onOpen,
  });

  final StaffContributionSnapshot snapshot;
  final void Function(StaffStatKind kind) onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = snapshot;
    final roleValue = s.isSuperAdmin
        ? 'Super'
        : s.isStaff
            ? 'Staff'
            : s.roles.contains('partner')
                ? 'Partner'
                : 'Admin';
    final k = s.knowledge;
    final knowledgeDetail = k.totalTutorials == 0
        ? 'No tutorials'
        : '${k.completed} done · ${k.reading} reading';

    final tiles = <(StaffStatKind, GudgideIcon, Color, String, String, String)>[
      (
        StaffStatKind.role,
        GudgideIcon.verifiedUser,
        GudGideColors.success,
        'Role',
        roleValue,
        'Employment clearance',
      ),
      (
        StaffStatKind.access,
        GudgideIcon.shield,
        GudGideColors.info,
        'Access',
        '${s.accessModules}',
        'Console modules',
      ),
      (
        StaffStatKind.targets,
        GudgideIcon.flag,
        GudGideColors.goldBright,
        'Targets',
        '${s.feedbackAttended + s.reviewsClosed + k.completed}',
        'Attended + closed + tutorials',
      ),
      (
        StaffStatKind.engagement,
        GudgideIcon.chat,
        scheme.primary,
        'Engagement',
        '${s.chatMessages}',
        'Chat contributions',
      ),
      (
        StaffStatKind.feedback,
        GudgideIcon.feedback,
        scheme.tertiary,
        'Feedback',
        '${s.feedbackAttended}',
        'Tickets attended',
      ),
      (
        StaffStatKind.reviews,
        GudgideIcon.checkCircle,
        GudGideColors.success,
        'Reviews',
        '${s.reviewsClosed}',
        'Flags · escalations · corpus',
      ),
      (
        StaffStatKind.knowledge,
        GudgideIcon.document,
        GudGideColors.info,
        'Knowledge',
        '${k.completed}/${k.totalTutorials}',
        knowledgeDetail,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final half = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final t in tiles)
              SizedBox(
                width: half,
                child: _StaffStatTile(
                  icon: t.$2,
                  iconColor: t.$3,
                  label: t.$4,
                  value: t.$5,
                  detail: t.$6,
                  onTap: () => onOpen(t.$1),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StaffStatTile extends StatelessWidget {
  const _StaffStatTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.detail,
    this.onTap,
  });

  final GudgideIcon icon;
  final Color iconColor;
  final String label;
  final String value;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: iconColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: AppIcon(icon, size: 18, color: iconColor),
                  ),
                  const Spacer(),
                  if (onTap != null)
                    AppIcon(
                      GudgideIcon.chevronRight,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                label,
                style: textTheme.labelMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.25,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Super-admin role editor on another staffer's Staff ID.
class _StaffRoleAssignmentCard extends StatefulWidget {
  const _StaffRoleAssignmentCard({
    required this.snapshot,
    required this.busy,
    required this.onApply,
  });

  final StaffContributionSnapshot snapshot;
  final bool busy;
  final Future<void> Function(List<String> roles) onApply;

  @override
  State<_StaffRoleAssignmentCard> createState() =>
      _StaffRoleAssignmentCardState();
}

class _StaffRoleAssignmentCardState extends State<_StaffRoleAssignmentCard> {
  late Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.snapshot.roles
        .where((r) => r == 'staff' || r == 'superAdmin' || r == 'partner')
        .toSet();
    if (_selected.isEmpty) _selected.add('staff');
  }

  @override
  void didUpdateWidget(covariant _StaffRoleAssignmentCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.snapshot.uid != widget.snapshot.uid ||
        oldWidget.snapshot.roles.join() != widget.snapshot.roles.join()) {
      _selected = widget.snapshot.roles
          .where((r) => r == 'staff' || r == 'superAdmin' || r == 'partner')
          .toSet();
      if (_selected.isEmpty) _selected.add('staff');
    }
  }

  void _toggle(String role, bool on) {
    setState(() {
      if (on) {
        _selected.add(role);
        if (role == 'superAdmin') _selected.add('staff');
      } else {
        _selected.remove(role);
        if (_selected.isEmpty) _selected.add('staff');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionCard(
      title: 'Assign roles',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Promote carefully. Super admin unlocks full console ownership. '
            'You cannot change your own roles here, and the last super admin '
            'cannot be removed.',
            style: GudGideChromeText.description(context),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Staff'),
            subtitle: const Text('Operations console clearance'),
            value: _selected.contains('staff'),
            onChanged: widget.busy
                ? null
                : (on) {
                    // Why: superAdmin always implies staff — keep staff on.
                    if (!on && _selected.contains('superAdmin')) return;
                    _toggle('staff', on);
                  },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Partner'),
            subtitle: const Text('Partner CRM operator role'),
            value: _selected.contains('partner'),
            onChanged:
                widget.busy ? null : (on) => _toggle('partner', on),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Super admin'),
            subtitle: const Text('Full ownership · invites · reinstate'),
            value: _selected.contains('superAdmin'),
            onChanged:
                widget.busy ? null : (on) => _toggle('superAdmin', on),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: widget.busy
                  ? null
                  : () => widget.onApply(_selected.toList()..sort()),
              child: Text(widget.busy ? 'Saving…' : 'Save roles'),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Employment ID card — photo, badge id, employer strip, QR for events.
class _StaffIdCard extends StatelessWidget {
  const _StaffIdCard({
    required this.displayName,
    required this.jobTitle,
    required this.roleTitle,
    required this.workEmail,
    required this.department,
    required this.badgeId,
    required this.qrPayload,
    required this.photoUrl,
    required this.photoBytes,
    required this.onOpenPhoto,
    required this.onChangePhoto,
    this.canEditPhoto = true,
  });

  final String displayName;
  final String jobTitle;
  final String roleTitle;
  final String workEmail;
  final String department;
  final String badgeId;
  final String qrPayload;
  final String photoUrl;
  final Uint8List? photoBytes;
  final VoidCallback onOpenPhoto;
  final VoidCallback onChangePhoto;
  final bool canEditPhoto;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: scheme.surfaceContainerLowest,
      elevation: 1,
      shadowColor: GudGideColors.primary.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: GudGideColors.goldBright.withValues(alpha: 0.55),
          width: 1.4,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  GudGideColors.primary,
                  GudGideColors.primary.withValues(alpha: 0.82),
                ],
              ),
            ),
            child: Row(
              children: [
                Text(
                  'gudgide',
                  style: textTheme.titleMedium?.copyWith(
                    color: scheme.onPrimary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
                const Spacer(),
                Text(
                  'STAFF ID',
                  style: textTheme.labelLarge?.copyWith(
                    color: scheme.onPrimary.withValues(alpha: 0.92),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    InkWell(
                      onTap: canEditPhoto ? onOpenPhoto : null,
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: GudGideColors.goldBright.withValues(
                              alpha: 0.7,
                            ),
                            width: 2,
                          ),
                        ),
                        child: ProfilePhotoAvatar(
                          photoUrl: photoUrl,
                          photoBytes: photoBytes,
                          radius: 40,
                          shape: BoxShape.rectangle,
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    if (canEditPhoto)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Material(
                          color: scheme.primary,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onChangePhoto,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: AppIcon(
                                GudgideIcon.camera,
                                size: 14,
                                color: scheme.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        jobTitle,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        department,
                        style: GudGideChromeText.description(context),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _IdChip(label: roleTitle, emphasize: true),
                          _IdChip(label: badgeId),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _IdMetaLine(
                        label: 'Employer',
                        value: GudGideLegal.ukCompanyName,
                      ),
                      const SizedBox(height: 8),
                      _IdMetaLine(
                        label: 'Company no.',
                        value: GudGideLegal.ukCompanyNumber,
                      ),
                      const SizedBox(height: 8),
                      _IdMetaLine(label: 'Email', value: workEmail),
                      const SizedBox(height: 10),
                      Text(
                        'Present this card for staff confirmation at events.',
                        style: GudGideChromeText.description(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: scheme.outlineVariant.withValues(alpha: 0.6),
                    ),
                  ),
                  child: QrImageView(
                    data: qrPayload,
                    version: QrVersions.auto,
                    size: 108,
                    gapless: true,
                    backgroundColor: Colors.white,
                    eyeStyle: const QrEyeStyle(
                      eyeShape: QrEyeShape.square,
                      color: Color(0xFF1E1B16),
                    ),
                    dataModuleStyle: const QrDataModuleStyle(
                      dataModuleShape: QrDataModuleShape.square,
                      color: Color(0xFF1E1B16),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IdChip extends StatelessWidget {
  const _IdChip({required this.label, this.emphasize = false});

  final String label;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: emphasize
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: emphasize
                  ? scheme.onPrimaryContainer
                  : scheme.onSurface,
            ),
      ),
    );
  }
}

class _IdMetaLine extends StatelessWidget {
  const _IdMetaLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: textTheme.labelSmall?.copyWith(
            letterSpacing: 0.8,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _EditableTile extends StatelessWidget {
  const _EditableTile({
    required this.label,
    required this.value,
    required this.onEdit,
  });

  final String label;
  final String value;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value),
      trailing: IconButton(
        tooltip: 'Edit $label',
        onPressed: onEdit,
        icon: const AppIcon(GudgideIcon.edit, size: 20),
      ),
      onTap: onEdit,
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({
    required this.label,
    required this.value,
    this.trailing,
  });

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value),
      trailing: trailing,
    );
  }
}

/// Shared ops-inbox toggles — which Admin attention events also email team@.
class _StaffOpsEmailNotificationsCard extends StatefulWidget {
  const _StaffOpsEmailNotificationsCard();

  @override
  State<_StaffOpsEmailNotificationsCard> createState() =>
      _StaffOpsEmailNotificationsCardState();
}

class _StaffOpsEmailNotificationsCardState
    extends State<_StaffOpsEmailNotificationsCard> {
  final OpsEmailPrefsService _service = OpsEmailPrefsService();
  final Set<String> _saving = {};

  Future<void> _onToggle(String id, bool next) async {
    if (_saving.contains(id)) return;
    setState(() => _saving.add(id));
    try {
      await _service.setCategory(id, next);
    } catch (_) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update team@ email preference.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppSectionCard(
      title: 'Notifications',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Choose which Admin attention events also email '
            '${GudGideLegal.contactEmail}. In-app Admin Alerts always stay on. '
            'These toggles are shared for the whole ops inbox — all start on.',
            style: GudGideChromeText.description(context),
          ),
          const SizedBox(height: 8),
          StreamBuilder<Map<String, bool>>(
            stream: _service.watchPrefs(),
            builder: (context, snap) {
              if (snap.hasError) {
                return Text(
                  'Could not load email preferences.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
                );
              }
              final prefs = snap.data ?? opsEmailPrefsWithDefaults(null);
              return Column(
                children: [
                  for (final category in kOpsEmailAlertCategories)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(category.title),
                      subtitle: Text(category.subtitle),
                      value: prefs[category.id] ?? true,
                      onChanged: _saving.contains(category.id)
                          ? null
                          : (on) => _onToggle(category.id, on),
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
