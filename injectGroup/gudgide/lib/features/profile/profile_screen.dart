import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/help/help_support_screen.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/settings/settings_screen.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/identity_upload.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/widgets/feedback_sheet.dart';
import 'package:image_picker/image_picker.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.session,
    required this.themeController,
  });

  final SessionState session;
  final ThemeController themeController;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final p = session.profile;
        final gateway = PaymentsService.gatewayForRegion(session.paymentRegion);
        final complete = session.identityLevel >= 100;
        final scheme = Theme.of(context).colorScheme;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Profile',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                IconButton(
                  onPressed: () =>
                      showMenuFeedback(context, session, 'Profile'),
                  icon: const Icon(Icons.rate_review_outlined),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _ProfileSection(
              title: 'Progress',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!complete)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Identity ${session.identityLevel}% — add your phone, '
                        'address, and ID documents below to unlock community chat.',
                        style: TextStyle(color: scheme.onErrorContainer),
                      ),
                    )
                  else
                    Row(
                      children: [
                        Icon(Icons.verified, color: scheme.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Identity 100% confirmed',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: session.identityLevel / 100,
                      minHeight: 8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${session.corridor == Corridor.nigeria ? 'Nigeria' : 'United Kingdom'}'
                    ' · ${session.pathway?.label ?? 'Pathway not set'}'
                    ' · ${session.readinessStage ?? 'Readiness not set'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => SettingsScreen.open(
                        context,
                        session: session,
                        themeController: themeController,
                      ),
                      child: const Text('Edit corridor / guide'),
                    ),
                  ),
                ],
              ),
            ),
            _ProfileSection(
              title: 'Account',
              child: Column(
                children: [
                  _EditableTile(
                    title: 'Full legal name',
                    value: p.fullLegalName,
                    onEdit: () => _editField(
                      context,
                      label: 'Full legal name',
                      initial: p.fullLegalName,
                      onSave: (v) async {
                        session.patchProfile(
                          (cur) => cur.copyWith(fullLegalName: v),
                        );
                        await AuthService().persistProfile(session);
                      },
                    ),
                  ),
                  _EditableTile(
                    title: 'Email',
                    value: p.email.isEmpty
                        ? '—'
                        : '${p.email}${p.emailVerified ? ' · verified' : ' · not verified'}',
                    onEdit: p.emailVerified
                        ? null
                        : () => _editField(
                              context,
                              label: 'Email',
                              initial: p.email,
                              onSave: (v) async {
                                session.patchProfile(
                                  (cur) => cur.copyWith(email: v),
                                );
                                await AuthService().persistProfile(session);
                              },
                            ),
                  ),
                ],
              ),
            ),
            _ProfileSection(
              title: 'Contact',
              child: Column(
                children: [
                  _EditableTile(
                    title: 'Phone',
                    value: p.phone,
                    onEdit: () => _editField(
                      context,
                      label: 'Phone',
                      initial: p.phone,
                      onSave: (v) async {
                        session.patchProfile((cur) => cur.copyWith(phone: v));
                        await AuthService().persistProfile(session);
                      },
                    ),
                  ),
                  _EditableTile(
                    title: 'Full address',
                    value: p.fullAddress,
                    onEdit: () => _editField(
                      context,
                      label: 'Full address',
                      initial: p.fullAddress,
                      multiline: true,
                      onSave: (v) async {
                        session.patchProfile(
                          (cur) => cur.copyWith(fullAddress: v),
                        );
                        await AuthService().persistProfile(session);
                      },
                    ),
                  ),
                ],
              ),
            ),
            _ProfileSection(
              title: session.corridor == Corridor.uk
                  ? 'UK identity'
                  : 'Nigeria identity',
              child: session.corridor == Corridor.uk
                  ? Column(
                      children: [
                        _EditableTile(
                          title: 'ID type',
                          value: p.ukIdType == UkIdType.drivingLicence
                              ? 'Driving licence'
                              : p.ukIdType == UkIdType.passport
                                  ? 'Passport'
                                  : '—',
                          onEdit: () => _pickUkIdType(context),
                        ),
                        _EditableTile(
                          title: 'ID number',
                          value: p.ukIdNumber,
                          onEdit: () => _editField(
                            context,
                            label: 'ID number',
                            initial: p.ukIdNumber,
                            onSave: (v) async {
                              session.patchProfile(
                                (cur) => cur.copyWith(ukIdNumber: v),
                              );
                              await AuthService().persistProfile(session);
                            },
                          ),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('ID image'),
                          subtitle: Text(
                            p.ukIdImageUrl.isEmpty
                                ? 'Not uploaded'
                                : 'Uploaded',
                          ),
                          trailing: TextButton(
                            onPressed: () => _uploadImage(
                              context,
                              label: 'uk_id',
                              apply: (url) => session.patchProfile(
                                (cur) => cur.copyWith(ukIdImageUrl: url),
                              ),
                            ),
                            child: const Text('Upload'),
                          ),
                        ),
                      ],
                    )
                  : Column(
                      children: [
                        _EditableTile(
                          title: 'NIN',
                          value: p.nin,
                          onEdit: () => _editField(
                            context,
                            label: 'NIN',
                            initial: p.nin,
                            onSave: (v) async {
                              session.patchProfile(
                                (cur) => cur.copyWith(nin: v),
                              );
                              await AuthService().persistProfile(session);
                            },
                          ),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('NIN image'),
                          subtitle: Text(
                            p.ninImageUrl.isEmpty
                                ? 'Not uploaded'
                                : 'Uploaded',
                          ),
                          trailing: TextButton(
                            onPressed: () => _uploadImage(
                              context,
                              label: 'nin',
                              apply: (url) => session.patchProfile(
                                (cur) => cur.copyWith(ninImageUrl: url),
                              ),
                            ),
                            child: const Text('Upload'),
                          ),
                        ),
                        _EditableTile(
                          title: 'Passport number',
                          value: p.passportNumber,
                          onEdit: () => _editField(
                            context,
                            label: 'Passport number',
                            initial: p.passportNumber,
                            onSave: (v) async {
                              session.patchProfile(
                                (cur) => cur.copyWith(passportNumber: v),
                              );
                              await AuthService().persistProfile(session);
                            },
                          ),
                        ),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Passport image'),
                          subtitle: Text(
                            p.passportImageUrl.isEmpty
                                ? 'Not uploaded'
                                : 'Uploaded',
                          ),
                          trailing: TextButton(
                            onPressed: () => _uploadImage(
                              context,
                              label: 'passport',
                              apply: (url) => session.patchProfile(
                                (cur) => cur.copyWith(passportImageUrl: url),
                              ),
                            ),
                            child: const Text('Upload'),
                          ),
                        ),
                      ],
                    ),
            ),
            _ProfileSection(
              title: 'App',
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.workspace_premium_outlined),
                    title: const Text('Plan & billing'),
                    subtitle: Text(
                      '${p.planTier == PlanTier.plus ? 'Plus' : 'Free'} · '
                      '${PaymentsService.label(gateway)}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => PlanScreen.open(context, session),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text('Settings'),
                    subtitle: const Text(
                      'Guide, appearance, notifications, account',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => SettingsScreen.open(
                      context,
                      session: session,
                      themeController: themeController,
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.support_agent_outlined),
                    title: const Text('Help & Support'),
                    subtitle: const Text('FAQ, contact, legal'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => HelpSupportScreen.open(context, session),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            _TrustStrip(scheme: scheme),
          ],
        );
      },
    );
  }

  Future<void> _pickUkIdType(BuildContext context) async {
    final chosen = await showModalBottomSheet<UkIdType>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: const Text('Driving licence'),
            onTap: () => Navigator.pop(ctx, UkIdType.drivingLicence),
          ),
          ListTile(
            title: const Text('Passport'),
            onTap: () => Navigator.pop(ctx, UkIdType.passport),
          ),
        ],
      ),
    );
    if (chosen == null) return;
    session.patchProfile((cur) => cur.copyWith(ukIdType: chosen));
    await AuthService().persistProfile(session);
  }

  Future<void> _uploadImage(
    BuildContext context, {
    required String label,
    required void Function(String url) apply,
  }) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final url = await IdentityUploadService().uploadIdentityImage(
        bytes: bytes,
        label: label,
      );
      apply(url);
      await AuthService().persistProfile(session);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Image saved to profile')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Upload failed: $e')),
        );
      }
    }
  }

  Future<void> _editField(
    BuildContext context, {
    required String label,
    required String initial,
    required Future<void> Function(String value) onSave,
    bool multiline = false,
  }) async {
    final controller = TextEditingController(text: initial);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(label),
        content: TextField(
          controller: controller,
          maxLines: multiline ? 4 : 1,
          decoration: InputDecoration(hintText: label),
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
    if (ok == true) await onSave(controller.text.trim());
  }
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.5)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _TrustStrip extends StatelessWidget {
  const _TrustStrip({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.primaryContainer.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.shield_outlined, color: scheme.primary, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'You are protected. We are a registered company in the UK and Nigeria.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onPrimaryContainer,
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditableTile extends StatelessWidget {
  const _EditableTile({
    required this.title,
    required this.value,
    this.onEdit,
  });

  final String title;
  final String value;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(value.isEmpty ? '—' : value),
      trailing: onEdit == null
          ? null
          : IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: onEdit,
            ),
    );
  }
}
