import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/help/help_support_screen.dart';
import 'package:gudgide/features/legal/legal_document_screen.dart';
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
        return ListView(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
              child: Row(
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
            ),
            if (!complete)
              Material(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    'Identity ${session.identityLevel}% — finish registration in Chat '
                    'or edit the required fields below to continue.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ),
            const _SectionHeader('Full profile details'),
            _EditableTile(
              title: 'Full legal name',
              value: p.fullLegalName,
              onEdit: () => _editField(
                context,
                label: 'Full legal name',
                initial: p.fullLegalName,
                onSave: (v) async {
                  session.patchProfile((cur) => cur.copyWith(fullLegalName: v));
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
                          session.patchProfile((cur) => cur.copyWith(email: v));
                          await AuthService().persistProfile(session);
                        },
                      ),
            ),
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
                  session.patchProfile((cur) => cur.copyWith(fullAddress: v));
                  await AuthService().persistProfile(session);
                },
              ),
            ),
            ListTile(
              title: const Text('Corridor / guide'),
              subtitle: Text(
                '${session.corridor == Corridor.nigeria ? 'Nigeria' : 'United Kingdom'}'
                ' · ${session.pathway?.label ?? 'Pathway not set'}'
                ' · ${session.readinessStage ?? 'Readiness not set'}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => SettingsScreen.open(
                context,
                session: session,
                themeController: themeController,
              ),
            ),
            ListTile(
              title: const Text('Identity level'),
              subtitle: Text('${session.identityLevel}% confirmed'),
              trailing: complete
                  ? const Icon(Icons.verified, color: Colors.green)
                  : TextButton(
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Complete Chat registration or fill ID fields below.',
                            ),
                          ),
                        );
                      },
                      child: const Text('Continue'),
                    ),
            ),
            if (session.corridor == Corridor.uk) ...[
              const _SectionHeader('UK identity'),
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
                    session.patchProfile((cur) => cur.copyWith(ukIdNumber: v));
                    await AuthService().persistProfile(session);
                  },
                ),
              ),
              ListTile(
                title: const Text('ID image'),
                subtitle: Text(
                  p.ukIdImageUrl.isEmpty ? 'Not uploaded' : 'Uploaded',
                ),
                trailing: TextButton(
                  onPressed: () => _uploadImage(
                    context,
                    label: 'uk_id',
                    apply: (url) => session
                        .patchProfile((cur) => cur.copyWith(ukIdImageUrl: url)),
                  ),
                  child: const Text('Upload'),
                ),
              ),
            ] else ...[
              const _SectionHeader('Nigeria identity'),
              _EditableTile(
                title: 'NIN',
                value: p.nin,
                onEdit: () => _editField(
                  context,
                  label: 'NIN',
                  initial: p.nin,
                  onSave: (v) async {
                    session.patchProfile((cur) => cur.copyWith(nin: v));
                    await AuthService().persistProfile(session);
                  },
                ),
              ),
              ListTile(
                title: const Text('NIN image'),
                subtitle: Text(
                  p.ninImageUrl.isEmpty ? 'Not uploaded' : 'Uploaded',
                ),
                trailing: TextButton(
                  onPressed: () => _uploadImage(
                    context,
                    label: 'nin',
                    apply: (url) => session
                        .patchProfile((cur) => cur.copyWith(ninImageUrl: url)),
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
                    session
                        .patchProfile((cur) => cur.copyWith(passportNumber: v));
                    await AuthService().persistProfile(session);
                  },
                ),
              ),
              ListTile(
                title: const Text('Passport image'),
                subtitle: Text(
                  p.passportImageUrl.isEmpty ? 'Not uploaded' : 'Uploaded',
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
            const _SectionHeader('Plan'),
            ListTile(
              leading: const Icon(Icons.workspace_premium_outlined),
              title: const Text('Plan & billing'),
              subtitle: Text(
                '${p.planTier == PlanTier.plus ? 'Plus' : 'Free'} · '
                '${PaymentsService.label(gateway)}',
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => PlanScreen.open(context, session),
            ),
            const _SectionHeader('Settings'),
            ListTile(
              leading: const Icon(Icons.settings_outlined),
              title: const Text('Settings'),
              subtitle: const Text('Guide, appearance, notifications, account'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => SettingsScreen.open(
                context,
                session: session,
                themeController: themeController,
              ),
            ),
            const _SectionHeader('Help & Support'),
            ListTile(
              leading: const Icon(Icons.support_agent_outlined),
              title: const Text('Help & Support'),
              subtitle: const Text('FAQ, contact, legal'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => HelpSupportScreen.open(context, session),
            ),
            const Divider(height: 24),
            ListTile(
              title: const Text('Terms and Conditions'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  LegalDocumentScreen.open(context, LegalDocKind.terms),
            ),
            ListTile(
              title: const Text('Customer Protection'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => LegalDocumentScreen.open(
                context,
                LegalDocKind.customerProtection,
              ),
            ),
            ListTile(
              title: Text(
                session.corridor == Corridor.nigeria
                    ? 'Nigeria registration'
                    : 'United Kingdom registration',
              ),
              subtitle: Text(
                session.corridor == Corridor.nigeria
                    ? '${GudGideLegal.ngCompanyName} · RC ${GudGideLegal.ngRcNumber}\n${GudGideLegal.ngRegisteredAddress}'
                    : '${GudGideLegal.ukCompanyName} · No. ${GudGideLegal.ukCompanyNumber}\n${GudGideLegal.ukAddress}',
              ),
              isThreeLine: true,
            ),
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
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
