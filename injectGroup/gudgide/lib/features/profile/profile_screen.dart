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
import 'package:gudgide/widgets/app_section_card.dart';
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
        final journey = session.journey;
        final completedStages = journey?.stageStatus.values
                .where((s) => s == JourneyStageUiStatus.completed)
                .length ??
            0;
        final badgeCount = (journey?.badges.length ?? 0) +
            p.reputationBadgeIds.length +
            p.pinnedBadgeIds.length;
        final planLabel = p.planTier == PlanTier.plus ? 'Plus' : 'Free';
        final corridorLabel = primaryIsUk ? 'United Kingdom' : 'Nigeria';
        final pathwayLabel = session.pathway?.label ?? 'Pathway not set';
        final readinessLabel =
            session.readinessStage ?? 'Readiness not set';
        final name = p.fullLegalName.trim().isEmpty
            ? 'Full legal name'
            : p.fullLegalName.trim();
        final bioParts = <String>[
          if (p.email.trim().isNotEmpty)
            p.emailVerified
                ? p.email.trim()
                : '${p.email.trim()} · not verified',
          readinessLabel,
        ];

        return ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            _ProfileHero(
              name: name,
              tagline: '$pathwayLabel · $corridorLabel',
              bio: bioParts.join('\n'),
              photoUrl: p.profilePhotoUrl,
              photoBytes: session.profilePhotoBytes,
              identityPercent: session.identityLevel,
              level: p.reputation.level,
              trustPercent: p.reputation.trustScore.round(),
              onOpenSettings: () => SettingsScreen.open(
                context,
                session: session,
                themeController: themeController,
              ),
              onFeedback: () =>
                  showMenuFeedback(context, session, 'Profile'),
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
              onChangePhoto: () => _uploadImage(
                context,
                label: 'profile_photo',
                apply: (url) => session.patchProfile(
                  (cur) => cur.copyWith(profilePhotoUrl: url),
                ),
              ),
              onShareDossier: () {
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
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: InlineNoticeHost(slotId: 'upload-profile_photo'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ProfileWorksSection(
                    cards: [
                      _WorkCardData(
                        title: primaryIsUk ? 'UK details' : 'NG details',
                        subtitle: complete
                            ? 'Identity complete'
                            : 'Identity ${session.identityLevel}%',
                        icon: Icons.badge_outlined,
                        onTap: () => SettingsScreen.open(
                          context,
                          session: session,
                          themeController: themeController,
                        ),
                      ),
                      _WorkCardData(
                        title: 'Journey',
                        subtitle: completedStages == 0
                            ? (session.readinessStage ?? 'Not started')
                            : '$completedStages stages done',
                        icon: Icons.route_outlined,
                        onTap: () => ShareDossierSheet.open(
                          context,
                          session: session,
                          progress: session.journey ??
                              JourneyProgress(
                                pathway: session.pathway,
                                corridor: session.corridor,
                                readinessStage: session.readinessStage,
                              ),
                        ),
                      ),
                      _WorkCardData(
                        title: 'Badges',
                        subtitle: badgeCount == 0
                            ? 'None pinned yet'
                            : '$badgeCount earned / pinned',
                        icon: Icons.military_tech_outlined,
                        onTap: () => PlayerCardSheet.open(
                          context,
                          session: session,
                          photoBytes: session.profilePhotoBytes,
                        ),
                      ),
                      _WorkCardData(
                        title: 'Plan',
                        subtitle:
                            '$planLabel · ${PaymentsService.label(gateway)}',
                        icon: Icons.workspace_premium_outlined,
                        onTap: () => PlanScreen.open(context, session),
                      ),
                    ],
                  ),
                  _ProfileQuickLinks(
                    links: [
                      _QuickLinkData(
                        icon: Icons.settings_outlined,
                        label: 'Settings',
                        onTap: () => SettingsScreen.open(
                          context,
                          session: session,
                          themeController: themeController,
                        ),
                      ),
                      _QuickLinkData(
                        icon: Icons.workspace_premium_outlined,
                        label: 'Plan · $planLabel',
                        onTap: () => PlanScreen.open(context, session),
                      ),
                      _QuickLinkData(
                        icon: Icons.support_agent_outlined,
                        label: 'Help',
                        onTap: () =>
                            HelpSupportScreen.open(context, session),
                      ),
                      _QuickLinkData(
                        icon: Icons.ios_share,
                        label: 'Dossiers',
                        onTap: () {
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
                      ),
                    ],
                  ),
                  AppSectionCard(
                    title: 'Profile completion progress',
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
                              'Identity ${session.identityLevel}% — complete '
                              'primary country details (phone, address, ID). '
                              'Secondary country is optional unless you live '
                              'there too.',
                              style: TextStyle(
                                color: scheme.onErrorContainer,
                              ),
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
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall,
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
                          '$corridorLabel primary · $pathwayLabel · '
                          '$readinessLabel',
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
                  // Why: country blocks hold phone + address + IDs together —
                  // not scattered across Contact / Identity.
                  AppSectionCard(
                    title: primaryIsUk
                        ? '🇬🇧 UK details · primary (required)'
                        : '🇳🇬 Nigeria details · primary (required)',
                    child: primaryIsUk
                        ? _ukDetails(context)
                        : _ngDetails(context),
                  ),
                  AppSectionCard(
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
                                ? 'Secondary details are required for 100% '
                                    'identity'
                                : 'Optional unless you live in this country '
                                    'too',
                          ),
                          value: p.secondaryResidenceRequired,
                          onChanged: (v) async {
                            session.patchProfile(
                              (cur) => cur.copyWith(
                                secondaryResidenceRequired: v,
                              ),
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
                  AppSectionCard(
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
                          leading:
                              const Icon(Icons.workspace_premium_outlined),
                          title: const Text('Plan & billing'),
                          subtitle: Text(
                            '$planLabel · ${PaymentsService.label(gateway)}',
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
                          leading:
                              const Icon(Icons.support_agent_outlined),
                          title: const Text('Help & Support'),
                          subtitle: const Text('FAQ, contact, legal'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              HelpSupportScreen.open(context, session),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _TrustStrip(scheme: scheme),
                ],
              ),
            ),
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
            subtitle:
                'Enter each digit of your National Identification Number.',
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
      // Why: only durable http(s) URLs survive hot restart / show in chat.
      if (ProfilePhotoAvatar.httpUrl(url) == null) {
        throw StateError('upload_missing_url');
      }
      apply(url);
      await AuthService().persistProfile(session);
      notices.success(slotId, 'Image uploaded and saved');
    } catch (e) {
      if (label == 'profile_photo') {
        // Why: drop the optimistic preview so a failed upload does not look saved.
        session.setProfilePhotoBytes(null);
      }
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

/// Sample-inspired hero: flat curved header, centered avatar, pills, stats.
class _ProfileHero extends StatelessWidget {
  const _ProfileHero({
    required this.name,
    required this.tagline,
    required this.bio,
    required this.photoUrl,
    required this.identityPercent,
    required this.level,
    required this.trustPercent,
    required this.onOpenSettings,
    required this.onFeedback,
    required this.onOpenPlayerCard,
    required this.onEditName,
    required this.onChangePhoto,
    required this.onShareDossier,
    this.photoBytes,
  });

  final String name;
  final String tagline;
  final String bio;
  final String photoUrl;
  final Uint8List? photoBytes;
  final int identityPercent;
  final int level;
  final int trustPercent;
  final VoidCallback onOpenSettings;
  final VoidCallback onFeedback;
  final VoidCallback onOpenPlayerCard;
  final VoidCallback onEditName;
  final VoidCallback onChangePhoto;
  final VoidCallback onShareDossier;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        SizedBox(
          height: 148,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              ClipPath(
                clipper: const _ProfileHeaderWaveClipper(),
                child: ColoredBox(
                  // Why: neutral surface — avoid warm/orange primaryContainer wash.
                  color: scheme.surfaceContainerHighest,
                  child: SizedBox(
                    width: double.infinity,
                    height: 120,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'Feedback',
                              onPressed: onFeedback,
                              icon: Icon(
                                Icons.rate_review_outlined,
                                color: scheme.onSurface,
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'PROFILE',
                                textAlign: TextAlign.center,
                                style: textTheme.titleSmall?.copyWith(
                                  letterSpacing: 1.4,
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurface,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Settings',
                              onPressed: onOpenSettings,
                              icon: Icon(
                                Icons.settings_outlined,
                                color: scheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: -44,
                child: Center(
                  child: Stack(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: onOpenPlayerCard,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: scheme.surface,
                            border: Border.all(
                              color: scheme.surface,
                              width: 3,
                            ),
                          ),
                          child: ProfilePhotoAvatar(
                            photoUrl: photoUrl,
                            photoBytes: photoBytes,
                            radius: 48,
                            shape: BoxShape.rectangle,
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 2,
                        bottom: 2,
                        child: Material(
                          color: scheme.primary,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onChangePhoto,
                            child: Padding(
                              padding: const EdgeInsets.all(7),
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
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 56),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              InkWell(
                onTap: onEditName,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                tagline,
                textAlign: TextAlign.center,
                style: textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                bio,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: onOpenPlayerCard,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Player Card'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: onShareDossier,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Share dossier'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: _StatColumn(
                      value: '$identityPercent%',
                      label: 'IDENTITY',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 36,
                    color: scheme.outlineVariant,
                  ),
                  Expanded(
                    child: _StatColumn(
                      value: '$level',
                      label: 'LEVEL',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 36,
                    color: scheme.outlineVariant,
                  ),
                  Expanded(
                    child: _StatColumn(
                      value: '$trustPercent%',
                      label: 'TRUST',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatColumn extends StatelessWidget {
  const _StatColumn({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      children: [
        Text(
          value,
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: textTheme.labelSmall?.copyWith(
            letterSpacing: 0.8,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _WorkCardData {
  const _WorkCardData({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
}

class _ProfileWorksSection extends StatelessWidget {
  const _ProfileWorksSection({required this.cards});

  final List<_WorkCardData> cards;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('My journey', style: textTheme.titleMedium),
          const SizedBox(height: 10),
          // Why: compact 2×2 grid stays in the first viewport (no wide carousel).
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cards.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisExtent: 72,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemBuilder: (context, index) {
              final card = cards[index];
              return Material(
                color: scheme.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: card.onTap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          card.icon,
                          color: scheme.onSecondaryContainer,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                card.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSecondaryContainer,
                                ),
                              ),
                              Text(
                                card.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSecondaryContainer
                                      .withValues(alpha: 0.85),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuickLinkData {
  const _QuickLinkData({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

class _ProfileQuickLinks extends StatelessWidget {
  const _ProfileQuickLinks({required this.links});

  final List<_QuickLinkData> links;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Shortcuts', style: textTheme.titleMedium),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: links.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisExtent: 48,
              crossAxisSpacing: 12,
              mainAxisSpacing: 10,
            ),
            itemBuilder: (context, index) {
              final link = links[index];
              return InkWell(
                onTap: link.onTap,
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  children: [
                    Icon(link.icon, size: 20, color: scheme.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        link.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Soft wave under the flat header band (layout only — no gradient fill).
class _ProfileHeaderWaveClipper extends CustomClipper<Path> {
  const _ProfileHeaderWaveClipper();

  @override
  Path getClip(Size size) {
    final path = Path()
      ..lineTo(0, size.height - 28)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height + 10,
        size.width,
        size.height - 28,
      )
      ..lineTo(size.width, 0)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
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
