import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';
import 'package:gudgide/core/org_departments.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/ops_email_prefs_service.dart';
import 'package:gudgide/features/admin/staff_security_section.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Staff-only prefs — employment fields + personal ops email categories.
///
/// Why: keep Staff ID focused on identity and contribution; prefs live here
/// like member Profile → Settings. Super admin always receives ops mail;
/// other staff opt in per category.
class StaffSettingsScreen extends StatelessWidget {
  const StaffSettingsScreen({
    super.key,
    required this.session,
  });

  final SessionState session;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StaffSettingsScreen(session: session),
      ),
    );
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

  Future<void> _editOrgPlacement(BuildContext context) async {
    var deptId = session.profile.staffDepartmentId.trim();
    if (deptId.isEmpty) {
      final label = session.profile.staffDepartment.trim();
      for (final d in GudGideOrg.departments) {
        if (d.label == label) {
          deptId = d.id;
          break;
        }
      }
    }
    var teamId = session.profile.staffTeamId.trim();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            final dept = GudGideOrg.departmentById(deptId);
            return AlertDialog(
              title: const Text('Department & team'),
              content: SizedBox(
                width: 360,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      // ignore: deprecated_member_use
                      value: deptId.isEmpty ? null : deptId,
                      decoration: const InputDecoration(
                        labelText: 'Department',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final d in GudGideOrg.departments)
                          DropdownMenuItem(value: d.id, child: Text(d.label)),
                      ],
                      onChanged: (id) {
                        setLocal(() {
                          deptId = id ?? '';
                          teamId = '';
                        });
                      },
                    ),
                    if (dept != null) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        // ignore: deprecated_member_use
                        value: teamId.isEmpty ? null : teamId,
                        decoration: const InputDecoration(
                          labelText: 'Team (optional)',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('No specific team'),
                          ),
                          for (final t in dept.teams)
                            DropdownMenuItem<String?>(
                              value: t.id,
                              child: Text(t.label),
                            ),
                        ],
                        onChanged: (id) => setLocal(() => teamId = id ?? ''),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: deptId.isEmpty
                      ? null
                      : () => Navigator.of(ctx).pop(true),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
    if (saved != true) return;
    final dept = GudGideOrg.departmentById(deptId);
    if (dept == null) return;
    final team = GudGideOrg.teamById(dept.id, teamId);
    try {
      session.patchProfile(
        (cur) => cur.copyWith(
          staffDepartment: dept.label,
          staffDepartmentId: dept.id,
          staffTeam: team?.label ?? '',
          staffTeamId: team?.id ?? '',
        ),
      );
      await AuthService().persistProfile(session);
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final job = session.profile.staffJobTitle.trim();
        final deptLabel = GudGideOrg.departmentLabel(
          session.profile.staffDepartmentId,
          fallback: session.profile.staffDepartment,
        );
        final teamLabel = GudGideOrg.teamLabel(
          session.profile.staffDepartmentId,
          session.profile.staffTeamId,
          fallback: session.profile.staffTeam,
        );
        final placement = [
          if (deptLabel.isNotEmpty) deptLabel else 'Not set',
          if (teamLabel.isNotEmpty) teamLabel,
        ].join(' · ');
        return Scaffold(
          appBar: AppBar(title: const Text('Staff settings')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              AppSectionIntro(
                title: 'Employment on Staff ID',
                child: Text(
                  'These labels appear on your Staff ID card. Console modules '
                  'are assigned by the super admin on Team.',
                  style: GudGideChromeText.description(context),
                ),
              ),
              StaffSecuritySection(session: session),
              AppSectionCard(
                title: 'Employment',
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const AppIcon(GudgideIcon.edit, size: 22),
                      title: const Text('Job title'),
                      subtitle: Text(
                        job.isEmpty ? 'Operations staff (default)' : job,
                      ),
                      trailing: const AppIcon(GudgideIcon.chevronRight, size: 18),
                      onTap: () => _editField(
                        context,
                        title: 'Job title',
                        initial: job.isEmpty ? 'Operations staff' : job,
                        onSave: (value) async {
                          session.patchProfile(
                            (cur) => cur.copyWith(staffJobTitle: value),
                          );
                          await AuthService().persistProfile(session);
                        },
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const AppIcon(GudgideIcon.groups, size: 22),
                      title: const Text('Department & team'),
                      subtitle: Text(placement),
                      trailing: const AppIcon(GudgideIcon.chevronRight, size: 18),
                      onTap: () => _editOrgPlacement(context),
                    ),
                  ],
                ),
              ),
              _StaffOpsEmailNotificationsCard(
                isSuperAdmin: session.roles.contains('superAdmin'),
              ),
              AppSectionCard(
                title: 'About ops prefs',
                child: Text(
                  session.roles.contains('superAdmin')
                      ? 'In-app Admin Alerts always stay on. Ops email '
                          'reports (signup, payment, escalations, and the '
                          'rest) always reach your account email as super '
                          'admin. Staff only receive a category when they '
                          'enable it on their own Staff settings.'
                      : 'In-app Admin Alerts always stay on. Ops email '
                          'reports always go to the super admin. Turn on a '
                          'category below to also receive that report at '
                          'your account email — all start off.',
                  style: GudGideChromeText.description(context),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Personal ops-email toggles — staff opt in; super admin always receives.
class _StaffOpsEmailNotificationsCard extends StatefulWidget {
  const _StaffOpsEmailNotificationsCard({required this.isSuperAdmin});

  final bool isSuperAdmin;

  @override
  State<_StaffOpsEmailNotificationsCard> createState() =>
      _StaffOpsEmailNotificationsCardState();
}

class _StaffOpsEmailNotificationsCardState
    extends State<_StaffOpsEmailNotificationsCard> {
  final OpsEmailPrefsService _service = OpsEmailPrefsService();
  final Set<String> _saving = {};

  Future<void> _onToggle(String id, bool next) async {
    if (widget.isSuperAdmin) return;
    if (_saving.contains(id)) return;
    setState(() => _saving.add(id));
    try {
      await _service.setCategory(id, next);
    } catch (_) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update ops email preference.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isSuper = widget.isSuperAdmin;
    return AppSectionCard(
      title: isSuper
          ? 'Notifications · ops email (always on)'
          : 'Notifications · ops email',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isSuper
                ? 'As super admin you always receive every ops email '
                    'category at your account address. Staff can opt in '
                    'from their own settings.'
                : 'Choose which Admin attention events also email your '
                    'account. Super admin always receives these; yours '
                    'start off until you enable them.',
            style: GudGideChromeText.description(context),
          ),
          const SizedBox(height: 8),
          if (isSuper)
            Column(
              children: [
                for (final category in kOpsEmailAlertCategories)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: AppIcon(
                      GudgideIcon.notifications,
                      size: 22,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    title: Text(category.title),
                    subtitle: Text(category.subtitle),
                    value: true,
                    onChanged: null,
                  ),
              ],
            )
          else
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
                        secondary: AppIcon(
                          GudgideIcon.notifications,
                          size: 22,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        title: Text(category.title),
                        subtitle: Text(category.subtitle),
                        value: prefs[category.id] ?? false,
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
