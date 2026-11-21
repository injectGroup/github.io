import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/ops_email_alert_prefs.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/admin/admin_console_tab.dart';
import 'package:gudgide/features/profile/profile_photo_editor.dart';
import 'package:gudgide/services/ops_email_prefs_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Staff / super-admin employment profile — separate from the member Profile tab.
///
/// Why: Admin identity is company employment context (role, employer, access,
/// ops focus). App Store review and day-to-day ops must not confuse it with the
/// member relocation profile. The profile photo is shared with personal Profile
/// so the account has one face everywhere.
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

  String get _jobTitle {
    if (_isSuper) return 'Platform owner · Super admin';
    if (_isStaff) return 'Operations staff';
    if (_isPartnerOnly) return 'Partner operator';
    return 'Admin operator';
  }

  String get _department {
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

  List<String> get _accessLabels => adminTabsForRoles(
        session.roles,
        privileges: session.adminPrivileges,
      ).map(adminTabLabel).toList();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;

        return Scaffold(
          appBar: AppBar(title: const Text('Staff profile')),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              AppSectionIntro(
                title: 'Employment identity',
                child: Text(
                  'This is your company staff record for Admin. Employment '
                  'details stay separate from the member Profile tab. Your '
                  'profile photo is shared with personal Profile — change it '
                  'here or there and both update.',
                  style: GudGideChromeText.description(context),
                ),
              ),
              Material(
                color: scheme.surfaceContainerLowest,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                  child: Row(
                    children: [
                      Stack(
                        children: [
                          InkWell(
                            onTap: () =>
                                ProfilePhotoEditor.openCurrent(context, session),
                            borderRadius: BorderRadius.circular(36),
                            child: ProfilePhotoAvatar(
                              photoUrl: session.profile.profilePhotoUrl,
                              photoBytes: session.profilePhotoBytes,
                              radius: 36,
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
                                onTap: () => ProfilePhotoEditor.pickAndUpload(
                                  context,
                                  session,
                                ),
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
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _displayName,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _jobTitle,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _roleTitle,
                              style: GudGideChromeText.description(context),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: InlineNoticeHost(slotId: ProfilePhotoEditor.noticeSlotId),
              ),
              const SizedBox(height: 8),
              AppSectionCard(
                title: 'Staff details',
                child: Column(
                  children: [
                    _InfoTile(label: 'Full name', value: _displayName),
                    _InfoTile(label: 'Work email', value: _workEmail),
                    _InfoTile(label: 'Job title', value: _jobTitle),
                    _InfoTile(label: 'Department', value: _department),
                    _InfoTile(label: 'Employment status', value: 'Active'),
                    _InfoTile(
                      label: 'Roles on account',
                      value: session.roles.isEmpty
                          ? 'None'
                          : session.roles.join(', '),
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
                            ),
                        ],
                      ),
                  ],
                ),
              ),
              AppSectionCard(
                title: 'Targets & focus',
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
              final prefs =
                  snap.data ?? opsEmailPrefsWithDefaults(null);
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

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      subtitle: Text(value),
    );
  }
}
