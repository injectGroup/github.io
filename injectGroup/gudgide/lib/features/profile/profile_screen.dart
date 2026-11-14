import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/help/help_support_screen.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/share_dossier_sheet.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/features/settings/settings_screen.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/identity_upload.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/widgets/address_finder_screen.dart';
import 'package:gudgide/widgets/digit_code_edit_screen.dart';
import 'package:gudgide/widgets/edit_text_screen.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';
import 'package:gudgide/widgets/phone_edit_screen.dart';
import 'package:gudgide/widgets/profile_photo_avatar.dart';
import 'package:image_picker/image_picker.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.session,
    required this.themeController,
  });

  final SessionState session;
  final ThemeController themeController;

  static const int _ninLength = 11;
  static const int _passportLength = 9;
  static const int _ukIdLength = 16;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final p = session.profile;
        final gateway = PaymentsService.gatewayForRegion(session.paymentRegion);
        final complete = session.identityLevel >= 100;
        final scheme = Theme.of(context).colorScheme;
        final primaryIsUk = session.corridor == Corridor.uk;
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
                        'Identity ${session.identityLevel}% — complete primary '
                        'country details (phone, address, ID). Secondary country '
                        'is optional unless you live there too.',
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
                    '${primaryIsUk ? 'United Kingdom' : 'Nigeria'} primary'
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
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () {
                        final progress = session.journey ??
                            JourneyProgress(
                              pathway: session.pathway,
                              corridor: session.corridor,
                              readinessStage: session.readinessStage,
                            );
                        ShareDossierSheet.open(
                          context,
                          session: session,
                          progress: progress,
                        );
                      },
                      icon: const Icon(Icons.ios_share, size: 18),
                      label: const Text('Shared dossiers'),
                    ),
                  ),
                ],
              ),
            ),
            _IdCardAccount(
              profile: p,
              photoBytes: session.profilePhotoBytes,
              onOpenPlayerCard: () => PlayerCardSheet.open(
                context,
                session: session,
                photoBytes: session.profilePhotoBytes,
              ),
              onEditName: () => _editField(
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
              onEditEmail: p.emailVerified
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
              onChangePhoto: () => _uploadImage(
                context,
                label: 'profile_photo',
                apply: (url) => session.patchProfile(
                  (cur) => cur.copyWith(profilePhotoUrl: url),
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: InlineNoticeHost(slotId: 'upload-profile_photo'),
            ),
            // Why: country blocks hold phone + address + IDs together — not
            // scattered across Contact / Identity.
            _ProfileSection(
              title: primaryIsUk
                  ? '🇬🇧 UK details · primary (required)'
                  : '🇳🇬 Nigeria details · primary (required)',
              child: primaryIsUk
                  ? _ukDetails(context)
                  : _ngDetails(context),
            ),
            _ProfileSection(
              title: primaryIsUk
                  ? '🇳🇬 Nigeria details · secondary'
                  : '🇬🇧 UK details · secondary',
              child: Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('I also live / relocated here'),
                    subtitle: Text(
                      p.secondaryResidenceRequired
                          ? 'Secondary details are required for 100% identity'
                          : 'Optional unless you live in this country too',
                    ),
                    value: p.secondaryResidenceRequired,
                    onChanged: (v) async {
                      session.patchProfile(
                        (cur) =>
                            cur.copyWith(secondaryResidenceRequired: v),
                      );
                      await AuthService().persistProfile(session);
                    },
                  ),
                  if (primaryIsUk)
                    _ngDetails(context)
                  else
                    _ukDetails(context),
                ],
              ),
            ),
            _ProfileSection(
              title: 'App',
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.military_tech_outlined),
                    title: const Text('Community Player Card'),
                    subtitle: Text(
                      'Level ${p.reputation.level} · '
                      '${reputationTierLabel(p.reputation.tier)} · '
                      'Trust ${p.reputation.trustScore.toStringAsFixed(0)}%',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => PlayerCardSheet.open(
                      context,
                      session: session,
                      photoBytes: session.profilePhotoBytes,
                    ),
                  ),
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

  Widget _ukDetails(BuildContext context) {
    final p = session.profile;
    return Column(
      children: [
        _EditableTile(
          title: 'UK phone',
          value: p.resolvedPhoneUk(),
          onEdit: () => PhoneEditScreen.open(
            context,
            session: session,
            dial: PhoneDialCode.uk,
          ),
        ),
        _EditableTile(
          title: 'UK address',
          value: p.resolvedUkAddress(),
          onEdit: () => AddressFinderScreen.open(
            context,
            session: session,
            lockedCountry: AddressCountry.uk,
          ),
        ),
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
          onEdit: () => DigitCodeEditScreen.open(
            context,
            title: 'UK ID number',
            subtitle: 'Enter each character of your UK ID number.',
            length: _ukIdLength,
            initialValue: p.ukIdNumber,
            digitsOnly: false,
            helperText: 'Letters and numbers · without spaces',
            confirmSubjectLabel: 'ID number',
            noticeSlotId: 'uk-id-number',
            onSave: (v) async {
              session.patchProfile((cur) => cur.copyWith(ukIdNumber: v));
              await AuthService().persistProfile(session);
            },
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('ID image'),
          subtitle: Text(
            p.ukIdImageUrl.isEmpty ? 'Not uploaded' : 'Uploaded',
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
        const InlineNoticeHost(slotId: 'upload-uk_id'),
      ],
    );
  }

  Widget _ngDetails(BuildContext context) {
    final p = session.profile;
    return Column(
      children: [
        _EditableTile(
          title: 'Nigeria phone',
          value: p.resolvedPhoneNg(),
          onEdit: () => PhoneEditScreen.open(
            context,
            session: session,
            dial: PhoneDialCode.nigeria,
          ),
        ),
        _EditableTile(
          title: 'Nigeria address',
          value: p.resolvedNgAddress(),
          onEdit: () => AddressFinderScreen.open(
            context,
            session: session,
            lockedCountry: AddressCountry.nigeria,
          ),
        ),
        _EditableTile(
          title: 'NIN',
          value: p.nin,
          onEdit: () => DigitCodeEditScreen.open(
            context,
            title: 'NIN',
            subtitle: 'Enter each digit of your National Identification Number.',
            length: _ninLength,
            initialValue: p.nin,
            helperText: '11 digits',
            confirmSubjectLabel: 'NIN',
            noticeSlotId: 'ng-nin',
            onSave: (v) async {
              session.patchProfile((cur) => cur.copyWith(nin: v));
              await AuthService().persistProfile(session);
            },
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('NIN image'),
          subtitle: Text(
            p.ninImageUrl.isEmpty ? 'Not uploaded' : 'Uploaded',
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
        const InlineNoticeHost(slotId: 'upload-nin'),
        _EditableTile(
          title: 'Passport number',
          value: p.passportNumber,
          onEdit: () => DigitCodeEditScreen.open(
            context,
            title: 'Passport number',
            subtitle: 'Enter each character of your passport number.',
            length: _passportLength,
            initialValue: p.passportNumber,
            digitsOnly: false,
            helperText: 'Letters and numbers · without spaces',
            confirmSubjectLabel: 'passport number',
            noticeSlotId: 'ng-passport',
            onSave: (v) async {
              session.patchProfile((cur) => cur.copyWith(passportNumber: v));
              await AuthService().persistProfile(session);
            },
          ),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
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
        const InlineNoticeHost(slotId: 'upload-passport'),
      ],
    );
  }

  Future<void> _pickUkIdType(BuildContext context) async {
    final chosen = await OptionPickerScreen.open<UkIdType>(
      context,
      title: 'ID type',
      selected: session.profile.ukIdType,
      options: const [
        PickerOption(
          value: UkIdType.drivingLicence,
          label: 'Driving licence',
        ),
        PickerOption(
          value: UkIdType.passport,
          label: 'Passport',
        ),
      ],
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
    final slotId = 'upload-$label';
    final notices = InlineNoticeManager.instance;
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 75,
        maxWidth: 1600,
      );
      if (picked == null) return;
      notices.loading(slotId, 'Uploading image…');
      final bytes = await picked.readAsBytes();
      // Why: show the photo immediately — NetworkImage can fail on web CORS.
      if (label == 'profile_photo') {
        session.setProfilePhotoBytes(bytes);
      }
      final mime = (picked.mimeType ?? '').trim().toLowerCase();
      final contentType =
          mime.startsWith('image/') ? mime : 'image/jpeg';
      final url = await IdentityUploadService().uploadIdentityImage(
        bytes: bytes,
        label: label,
        contentType: contentType,
      );
      if (url.isEmpty) {
        throw StateError('upload_missing_url');
      }
      apply(url);
      await AuthService().persistProfile(session);
      notices.success(slotId, 'Image uploaded and saved');
    } catch (e) {
      final message = e.toString().contains('image_too_large')
          ? 'Image too large — try a smaller photo'
          : e.toString().contains('not_signed_in')
              ? 'Sign in again to upload'
              : 'Upload failed — try again';
      notices.error(slotId, message);
      debugPrint('profile_upload_failed label=$label error=$e');
    }
  }

  Future<void> _editField(
    BuildContext context, {
    required String label,
    required String initial,
    required Future<void> Function(String value) onSave,
    bool multiline = false,
  }) async {
    await EditTextScreen.open(
      context,
      title: label,
      initialValue: initial,
      hint: label,
      multiline: multiline,
      onAutoSave: onSave,
    );
  }
}

/// Account block styled like an ID card: photo, legal name, email.
class _IdCardAccount extends StatelessWidget {
  const _IdCardAccount({
    required this.profile,
    required this.onEditName,
    required this.onEditEmail,
    required this.onChangePhoto,
    required this.onOpenPlayerCard,
    this.photoBytes,
  });

  final UserProfile profile;
  final VoidCallback onEditName;
  final VoidCallback? onEditEmail;
  final VoidCallback onChangePhoto;
  final VoidCallback onOpenPlayerCard;
  final Uint8List? photoBytes;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final name = profile.fullLegalName.trim().isEmpty
        ? 'Full legal name'
        : profile.fullLegalName.trim();
    final email = profile.email.trim().isEmpty
        ? 'Email'
        : '${profile.email}${profile.emailVerified ? '' : ' · not verified'}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Account', style: textTheme.titleMedium),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Stack(
                    children: [
                      // Why: tap avatar opens Player Card; camera button stays
                      // for photo change so status UI is one gesture away.
                      InkWell(
                        customBorder: const CircleBorder(),
                        onTap: onOpenPlayerCard,
                        child: ProfilePhotoAvatar(
                          photoUrl: profile.profilePhotoUrl,
                          photoBytes: photoBytes,
                          radius: 40,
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
                              child: Icon(
                                Icons.photo_camera_outlined,
                                size: 16,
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
                        InkWell(
                          onTap: onEditName,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  name,
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.edit_outlined,
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: onEditEmail,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  email,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                              if (onEditEmail != null)
                                Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: scheme.onSurfaceVariant,
                                ),
                            ],
                          ),
                        ),
                        if (profile.emailVerified) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Verified',
                            style: textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Why: ListTiles paint ink on the nearest Material — a DecoratedBox color
    // above them hid splashes and tripped Flutter's ListTile assertion.
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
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
