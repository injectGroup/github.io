import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';

/// Account, guide, appearance, privacy, and security settings.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.session,
    required this.themeController,
    this.adminAccess,
  });

  final SessionState session;
  final ThemeController themeController;
  final AdminAccessClient? adminAccess;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    required ThemeController themeController,
    AdminAccessClient? adminAccess,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          session: session,
          themeController: themeController,
          adminAccess: adminAccess,
        ),
      ),
    );
  }

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final AdminAccessClient _adminAccess =
      widget.adminAccess ?? AdminAccessService();
  bool _adminBusy = false;

  SessionState get session => widget.session;
  ThemeController get themeController => widget.themeController;

  @override
  void initState() {
    super.initState();
    // Why: refresh claim/invite visibility whenever Settings opens.
    _adminAccess.refreshAccess(session);
  }

  Future<void> _onAdminSwitch(bool enabled) async {
    if (_adminBusy) return;
    setState(() => _adminBusy = true);
    final result =
        await _adminAccess.setAdminEnabled(session, enabled: enabled);
    if (!mounted) return;
    setState(() => _adminBusy = false);
    if (!result.ok && result.message != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.message!)),
      );
    } else if (enabled && session.roles.contains('superAdmin')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You are the super admin. Invite staff from the Admin tab.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          IconButton(
            onPressed: () => showMenuFeedback(context, session, 'Settings'),
            icon: const Icon(Icons.rate_review_outlined),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final adminSubtitle = !session.adminBootstrapClaimed
              ? 'First person to enable becomes super admin'
              : session.roles.contains('superAdmin')
                  ? 'Super admin — invite staff from the Admin tab'
                  : session.roles.contains('staff')
                      ? 'Staff access enabled'
                      : 'Invited — enable to open the Admin tab';

          return ListView(
            children: [
              const ListTile(
                title: Text('Guide'),
                subtitle: Text('Change anytime — corridor, pathway, and AI companion'),
              ),
              ListTile(
                title: const Text('Corridor'),
                subtitle: Text(
                  session.corridor == Corridor.nigeria
                      ? 'Nigeria'
                      : 'United Kingdom',
                ),
                trailing: SegmentedButton<Corridor>(
                  segments: const [
                    ButtonSegment(value: Corridor.nigeria, label: Text('NG')),
                    ButtonSegment(value: Corridor.uk, label: Text('UK')),
                  ],
                  selected: {session.corridor},
                  onSelectionChanged: (s) =>
                      session.updateGuide(corridor: s.first),
                ),
              ),
              ListTile(
                title: const Text('Pathway'),
                subtitle: Text(session.pathway?.label ?? 'Not set'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _pickPathway(context),
              ),
              ListTile(
                title: const Text('Readiness stage'),
                subtitle: Text(session.readinessStage ?? 'Not set'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _editReadiness(context),
              ),
              ListTile(
                title: const Text('Preferred guide'),
                subtitle: Text(
                  session.profile.preferredCompanion == GuideCompanion.agency
                      ? 'Agency desk'
                      : 'General guide',
                ),
                trailing: SegmentedButton<GuideCompanion>(
                  segments: const [
                    ButtonSegment(
                      value: GuideCompanion.general,
                      label: Text('General'),
                    ),
                    ButtonSegment(
                      value: GuideCompanion.agency,
                      label: Text('Agency'),
                    ),
                  ],
                  selected: {session.profile.preferredCompanion},
                  onSelectionChanged: (s) =>
                      session.updateGuide(preferredCompanion: s.first),
                ),
              ),
              const Divider(),
              ListenableBuilder(
                listenable: themeController,
                builder: (context, _) {
                  return ListTile(
                    leading: Icon(themeController.icon),
                    title: const Text('Appearance'),
                    subtitle: Text('Theme: ${themeController.label}'),
                    trailing: FilledButton.tonal(
                      onPressed: themeController.cycle,
                      child: Text(themeController.label),
                    ),
                  );
                },
              ),
              SwitchListTile(
                title: const Text('Notifications'),
                subtitle: const Text('Journey reminders and advisor updates'),
                value: session.profile.notificationsEnabled,
                onChanged: session.setNotificationsEnabled,
              ),
              SwitchListTile(
                title: const Text('Simulate VPN lock'),
                value: session.vpnLocked,
                onChanged: session.setVpnLocked,
              ),
              if (session.canSeeAdminSwitch)
                SwitchListTile(
                  title: const Text('Staff / admin dashboard'),
                  subtitle: Text(adminSubtitle),
                  value: session.isAdmin,
                  onChanged: _adminBusy ? null : _onAdminSwitch,
                ),
              const Divider(),
              ListTile(
                title: const Text('Account email'),
                subtitle: Text(
                  session.profile.email.isEmpty
                      ? 'Not registered yet'
                      : session.profile.email,
                ),
              ),
              ListTile(
                title: const Text('Email verified'),
                subtitle: Text(session.profile.emailVerified ? 'Yes' : 'No'),
              ),
              ListTile(
                title: const Text('Sign out'),
                leading: const Icon(Icons.logout),
                onTap: () async {
                  await AuthService().signOut(session);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Signed out locally')),
                    );
                  }
                },
              ),
              ListTile(
                title: const Text('Ban strikes'),
                subtitle: Text(
                  '${session.banStrikes}/2 · banned=${session.banned}',
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _pickPathway(BuildContext context) async {
    final chosen = await showModalBottomSheet<MigrationPathway>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Choose your pathway',
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            ...MigrationPathway.values.map(
              (p) => ListTile(
                title: Text(p.label),
                onTap: () => Navigator.pop(ctx, p),
              ),
            ),
          ],
        );
      },
    );
    if (chosen != null) session.updateGuide(pathway: chosen);
  }

  Future<void> _editReadiness(BuildContext context) async {
    final controller =
        TextEditingController(text: session.readinessStage ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Readiness stage'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            hintText: 'e.g. Researching routes',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true) {
      session.updateGuide(readinessStage: controller.text.trim());
    }
  }
}
