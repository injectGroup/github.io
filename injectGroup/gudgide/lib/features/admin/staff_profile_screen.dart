import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/staff_id.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/profile/profile_photo_editor.dart';
import 'package:gudgide/services/admin_notification_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/ops_email_prefs_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:qr_flutter/qr_flutter.dart';

/// Staff / super-admin employment profile — separate from the member Profile tab.
///
/// Why: Admin identity is company employment context (role, employer, access,
/// ops focus). Layout matches Profile / Customer bento quality: live stats,
/// ID-card badge with QR for event confirmation, editable employment fields.
class StaffProfileScreen extends StatelessWidget {
  const StaffProfileScreen({
    super.key,
    required this.session,
  });

  final SessionState session;

  static Future<void> open(BuildContext context, {required SessionState session}) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StaffProfileScreen(session: session),
      ),
    );
  }

  bool get _isSuper => session.roles.contains('superAdmin');
  bool get _isStaff => _isSuper || session.roles.contains('staff');
  bool get _isPartnerOnly =>
      !_isStaff && session.roles.contains('partner');

  String get _roleTitle {
    if (_isSuper) return 'Super admin';
    if (_isStaff) return 'Staff';
    if (_isPartnerOnly) return 'Partner';
    return 'Admin';
  }

  String get _roleKey {
    if (_isSuper) return 'superAdmin';
    if (_isStaff) return 'staff';
    if (_isPartnerOnly) return 'partner';
    return 'admin';
  }

  String get _defaultJobTitle {
    if (_isSuper) return 'Platform owner · Super admin';
    if (_isStaff) return 'Operations staff';
    if (_isPartnerOnly) return 'Partner operator';
    return 'Admin operator';
  }

  String get _defaultDepartment {
    if (_isPartnerOnly) return 'Partners';
    if (_isSuper) return 'Platform · Safety · Knowledge · Team';
    return 'Operations';
  }

  String get _displayName {
    final full = session.profile.fullLegalName.trim();
    if (full.isNotEmpty) return full;
    final email = session.profile.email.trim();
    if (email.contains('@')) return email.split('@').first;
    return 'Staff member';
  }

  String get _workEmail {
    final email = session.profile.email.trim();
    return email.isEmpty ? 'Not on file' : email;
  }

  String get _jobTitle {
    final custom = session.profile.staffJobTitle.trim();
    return custom.isEmpty ? _defaultJobTitle : custom;
  }

  String get _department {
    final custom = session.profile.staffDepartment.trim();
    return custom.isEmpty ? _defaultDepartment : custom;
  }

  List<String> get _accessLabels => adminTabsForRoles(
        session.roles,
        privileges: session.adminPrivileges,
      ).map(adminTabLabel).toList();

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
    session.patchProfile((cur) => cur.copyWith(staffJobTitle: value));
    await AuthService().persistProfile(session);
  }

  Future<void> _saveDepartment(String value) async {
    session.patchProfile((cur) => cur.copyWith(staffDepartment: value));
    await AuthService().persistProfile(session);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final badgeId = staffBadgeIdForUid(session.profile.uid);
        final qrPayload = staffQrPayload(
          uid: session.profile.uid,
          role: _roleKey,
          badgeId: badgeId,
        );

        return Scaffold(
          appBar: AppBar(title: const Text('Staff ID')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              _StaffOpsStatsStrip(
                accessCount: _accessLabels.length,
                roleLabel: _roleTitle,
              ),
              const SizedBox(height: 14),
              _StaffIdCard(
                displayName: _displayName,
                jobTitle: _jobTitle,
                roleTitle: _roleTitle,
                workEmail: _workEmail,
                department: _department,
                badgeId: badgeId,
                qrPayload: qrPayload,
                photoUrl: session.profile.profilePhotoUrl,
                photoBytes: session.profilePhotoBytes,
                onOpenPhoto: () =>
                    ProfilePhotoEditor.openCurrent(context, session),
                onChangePhoto: () =>
                    ProfilePhotoEditor.pickAndUpload(context, session),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: InlineNoticeHost(slotId: ProfilePhotoEditor.noticeSlotId),
              ),
              const SizedBox(height: 12),
              AppSectionCard(
                title: 'Employment',
                child: Column(
                  children: [
                    _EditableTile(
                      label: 'Job title',
                      value: _jobTitle,
                      onEdit: () => _editField(
                        context,
                        title: 'Job title',
                        initial: session.profile.staffJobTitle.trim().isEmpty
                            ? _defaultJobTitle
                            : session.profile.staffJobTitle,
                        onSave: _saveJobTitle,
                      ),
                    ),
                    _EditableTile(
                      label: 'Department',
                      value: _department,
                      onEdit: () => _editField(
                        context,
                        title: 'Department',
                        initial:
                            session.profile.staffDepartment.trim().isEmpty
                                ? _defaultDepartment
                                : session.profile.staffDepartment,
                        onSave: _saveDepartment,
                      ),
                    ),
                    _InfoTile(label: 'Work email', value: _workEmail),
                    _InfoTile(label: 'Role', value: _roleTitle),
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
                    _InfoTile(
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
                    _InfoTile(
                      label: 'Employer',
                      value: GudGideLegal.ukCompanyName,
                    ),
                    _InfoTile(
                      label: 'Trading as',
                      value: GudGideLegal.tradingName,
                    ),
                    _InfoTile(
                      label: 'Company number',
                      value: GudGideLegal.ukCompanyNumber,
                    ),
                    _InfoTile(
                      label: 'Jurisdiction',
                      value: GudGideLegal.ukJurisdiction,
                    ),
                    _InfoTile(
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
                    if (_accessLabels.isEmpty)
                      Text(
                        'No Admin sections for this role.',
                        style: theme.textTheme.bodyMedium,
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final label in _accessLabels)
                            Chip(
                              label: Text(label),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              backgroundColor: scheme.primaryContainer
                                  .withValues(alpha: 0.55),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              AppSectionCard(
                title: 'Focus',
                child: Column(
                  children: [
                    _InfoTile(
                      label: 'Primary focus',
                      value: _isPartnerOnly
                          ? 'Partner CRM accuracy and listing readiness'
                          : 'Keep Safety, deletions, and knowledge queues clear',
                    ),
                    _InfoTile(
                      label: 'Ops targets',
                      value: _isPartnerOnly
                          ? 'Update partner notes · confirm compliance dates'
                          : 'Close open flags · review knowledge · contact deletion requests',
                    ),
                    _InfoTile(
                      label: 'Accountability',
                      value: _isSuper
                          ? 'Owner of invites, reinstate, and ops tools'
                          : _isStaff
                              ? 'Staff decisions on queues assigned in Admin'
                              : 'Partner pipeline hygiene',
                    ),
                  ],
                ),
              ),
              if (_isStaff) const _StaffOpsEmailNotificationsCard(),
            ],
          ),
        );
      },
    );
  }
}

/// Live ops KPIs — bento strip at the top of Staff ID.
class _StaffOpsStatsStrip extends StatelessWidget {
  const _StaffOpsStatsStrip({
    required this.accessCount,
    required this.roleLabel,
  });

  final int accessCount;
  final String roleLabel;

  Future<_StaffQueueSnapshot> _loadQueues() async {
    final db = FirebaseFirestore.instance;
    Future<int> count(Query<Map<String, dynamic>> q) async {
      try {
        final snap = await q.limit(40).get();
        return snap.docs.length;
      } catch (_) {
        return 0;
      }
    }

    final flags = await count(
      db.collection('moderationFlags').where('status', isEqualTo: 'open'),
    );
    final reports = await count(
      db.collection('escalations').where('status', isEqualTo: 'open'),
    );
    final feedback = await count(
      db.collection('feedback').where('status', isEqualTo: 'open'),
    );
    final deletions = await count(
      db
          .collection('accountDeletionRequests')
          .where('status', isEqualTo: 'scheduled'),
    );
    return _StaffQueueSnapshot(
      flags: flags,
      reports: reports,
      feedback: feedback,
      deletions: deletions,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<_StaffQueueSnapshot>(
      future: _loadQueues(),
      builder: (context, queueSnap) {
        final queues = queueSnap.data;
        final openQueues = queues == null
            ? '—'
            : '${queues.flags + queues.reports + queues.feedback + queues.deletions}';
        final queueDetail = queues == null
            ? 'Loading…'
            : '${queues.flags} flags · ${queues.reports} esc · ${queues.feedback} feedback';

        return LayoutBuilder(
          builder: (context, constraints) {
            final gap = 10.0;
            final half = (constraints.maxWidth - gap) / 2;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: half,
                  child: StreamBuilder<int>(
                    stream: AdminNotificationService().watchUnreadCount(),
                    builder: (context, snap) {
                      final unread = snap.data ?? 0;
                      return _StaffStatTile(
                        icon: GudgideIcon.notifications,
                        iconColor: scheme.error,
                        label: 'Alerts',
                        value: '$unread',
                        detail: unread == 0 ? 'All caught up' : 'Unread inbox',
                      );
                    },
                  ),
                ),
                SizedBox(
                  width: half,
                  child: _StaffStatTile(
                    icon: GudgideIcon.flag,
                    iconColor: GudGideColors.goldBright,
                    label: 'Open queues',
                    value: openQueues,
                    detail: queueDetail,
                  ),
                ),
                SizedBox(
                  width: half,
                  child: _StaffStatTile(
                    icon: GudgideIcon.shield,
                    iconColor: GudGideColors.info,
                    label: 'Access',
                    value: '$accessCount',
                    detail: 'Console modules',
                  ),
                ),
                SizedBox(
                  width: half,
                  child: _StaffStatTile(
                    icon: GudgideIcon.verifiedUser,
                    iconColor: GudGideColors.success,
                    label: 'Role',
                    value: roleLabel,
                    detail: 'Employment clearance',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _StaffQueueSnapshot {
  const _StaffQueueSnapshot({
    required this.flags,
    required this.reports,
    required this.feedback,
    required this.deletions,
  });

  final int flags;
  final int reports;
  final int feedback;
  final int deletions;
}

class _StaffStatTile extends StatelessWidget {
  const _StaffStatTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.detail,
  });

  final GudgideIcon icon;
  final Color iconColor;
  final String label;
  final String value;
  final String detail;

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
                      onTap: onOpenPhoto,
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
