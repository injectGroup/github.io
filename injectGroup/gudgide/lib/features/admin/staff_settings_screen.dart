import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/feature_flags.dart';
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
                      subtitle: Text(
                        FeatureFlags.organization
                            ? '$placement · ask Team to move you'
                            : placement,
                      ),
                      trailing: FeatureFlags.organization
                          ? null
                          : const AppIcon(GudgideIcon.chevronRight, size: 18),
                      // Why: when Organization hub is on, placement is manager-owned.
                      onTap: FeatureFlags.organization
                          ? null
                          : () => _editOrgPlacement(context),
                    ),
                  ],
                ),
              ),
              const _StaffOpsEmailNotificationsCard(),
              AppSectionCard(
                title: 'About notification prefs',
                child: Text(
                  'Turn a category on to show it in your Admin Alerts inbox '
                  'and email your account. Off means you will not get that '
                  'category in-app or by email. Each admin chooses for '
                  'themselves on this screen.',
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

/// Personal notification toggles — in-app Alerts + ops email (all admin roles).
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

  @override
  void initState() {
    super.initState();
    // Why: unlock toggles for super admin without muting them — seed all-on
    // once when prefs were never saved under the old always-on behaviour.
    _service.seedAllOnIfSuperAdminMissingPrefs();
  }

  Future<void> _onToggle(String id, bool next) async {
    if (_saving.contains(id)) return;
    setState(() => _saving.add(id));
    try {
      await _service.setCategory(id, next);
    } catch (_) {
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update notification preference.'),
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
      title: 'Notifications · in-app & email',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Choose which Admin attention events appear in your Alerts '
            'inbox and email your account. Staff categories start off until '
            'you enable them. Super admin is seeded all-on once if prefs '
            'were never saved (Alerts stay visible until then).',
            style: GudGideChromeText.description(context),
          ),
          const SizedBox(height: 8),
          StreamBuilder<Map<String, bool>>(
            stream: _service.watchPrefs(),
            builder: (context, snap) {
              if (snap.hasError) {
                return Text(
                  'Could not load notification preferences.',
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
