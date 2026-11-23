import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/app_nav_scope.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/core/phone_dial.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/coach_marks/coach_tour.dart';
import 'package:gudgide/features/help/help_support_screen.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/journey/share_dossier_sheet.dart';
import 'package:gudgide/features/notifications/notifications_screen.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/features/profile/profile_photo_editor.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/features/settings/settings_screen.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/destination_launch_service.dart';
import 'package:gudgide/services/identity_upload.dart';
import 'package:gudgide/services/notification_service.dart';
import 'package:gudgide/services/payments.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/features/notifications/notification_models.dart';
import 'package:gudgide/widgets/address_finder_screen.dart';
import 'package:gudgide/widgets/digit_code_edit_screen.dart';
import 'package:gudgide/widgets/edit_text_screen.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';
import 'package:gudgide/widgets/phone_edit_screen.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/change_locked_sheet.dart';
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
        final badgeCount = honourBadgeIds(
          journeyBadges: journey?.badges ?? const [],
          reputationBadgeIds: p.reputationBadgeIds,
        ).length;
        final planLabel = isPlusMember(p) ? 'Plus' : 'Free';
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

        return RefreshIndicator(
          onRefresh: () async {
            await AuthService().loadProfileInto(session);
            final uid = session.profile.uid;
            if (uid != null && uid.isNotEmpty) {
              PublicProfileService.invalidate(uid);
            }
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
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
              trustLabel: () {
                final raw = formatTrustDisplay(
                  trustScore: p.reputation.trustScore,
                  helpfulCount: p.reputation.helpfulCount,
                  aiVerifiedCount: p.reputation.aiVerifiedCount,
                );
                return trustDisplayIsBuilding(raw) ? 'Building' : '$raw%';
              }(),
              onNotifications: () => NotificationsScreen.open(context),
              onFeedback: () =>
                  showMenuFeedback(context, session, 'Profile'),
              onOpenPlayerCard: () => PlayerCardSheet.open(
                context,
                session: session,
                photoBytes: session.profilePhotoBytes,
              ),
              onEditName: () => _guardedEdit(
                context,
                field: ProfileField.fullLegalName,
                title: 'Full legal name',
                open: () => _editName(context),
              ),
              onOpenPhoto: () =>
                  ProfilePhotoEditor.openCurrent(context, session),
              onChangePhoto: () =>
                  ProfilePhotoEditor.pickAndUpload(context, session),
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
              child: InlineNoticeHost(
                slotId: ProfilePhotoEditor.noticeSlotId,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: _DestinationLaunchBanner(
                session: session,
                themeController: themeController,
              ),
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
                            ? 'Profile readiness complete'
                            : 'Profile readiness ${session.identityLevel}%',
                        icon: GudgideIcon.badge,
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
                        icon: GudgideIcon.route,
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
                            ? 'Badges of honour · Progress Card'
                            : '$badgeCount Badges of honour',
                        icon: GudgideIcon.badge,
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
                        icon: GudgideIcon.premium,
                        onTap: () => PlanScreen.open(context, session),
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
                              _identityBannerText(session, primaryIsUk),
                              style: TextStyle(
                                color: scheme.onErrorContainer,
                              ),
                            ),
                          )
                        else
                          Row(
                            children: [
                              AppIcon(GudgideIcon.verified, color: scheme.primary),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Profile readiness 100% confirmed',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall,
                                ),
                              ),
                            ],
                          ),
                        if (session.needsPassportNationality) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Add the nationalities you hold (and the passports '
                              'you will travel with) in Settings so Journey and '
                              'AI guidance stay accurate — especially for dual '
                              'citizens.',
                              style: TextStyle(
                                color: scheme.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ],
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
                          child: Wrap(
                            spacing: 4,
                            children: [
                              TextButton(
                                onPressed: () => SettingsScreen.open(
                                  context,
                                  session: session,
                                  themeController: themeController,
                                ),
                                child: const Text('Edit corridor / guide'),
                              ),
                              if (!complete)
                                // Why: opens the private setup chat, which can
                                // fill in these details with the member.
                                TextButton(
                                  onPressed: () =>
                                      openAppNavTarget(context, 'chat.home'),
                                  child: const Text('Ask AI to help me finish'),
                                ),
                            ],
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
                  _ProfileQuickLinks(
                    links: [
                      _QuickLinkData(
                        icon: GudgideIcon.settings,
                        label: 'Settings',
                        onTap: () => SettingsScreen.open(
                          context,
                          session: session,
                          themeController: themeController,
                        ),
                      ),
                      _QuickLinkData(
                        icon: GudgideIcon.premium,
                        label: 'Plan · $planLabel',
                        onTap: () => PlanScreen.open(context, session),
                      ),
                      _QuickLinkData(
                        key: CoachTourTargets.profileHelp,
                        icon: GudgideIcon.supportAgent,
                        label: 'Help',
                        onTap: () =>
                            HelpSupportScreen.open(context, session),
                      ),
                      _QuickLinkData(
                        icon: GudgideIcon.share,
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
                  const SizedBox(height: 8),
                  _TrustStrip(scheme: scheme),
                ],
              ),
            ),
          ],
          ),
        );
      },
    );
  }

  /// Banner copy for an incomplete identity: names the primary country and
  /// what is still missing, and explains when the other country was filled.
  String _identityBannerText(SessionState session, bool primaryIsUk) {
    final p = session.profile;
    final gap = p.identityGapSentence(session.corridor);
    final otherCountry = primaryIsUk ? 'Nigeria' : 'the UK';
    final otherFilled = primaryIsUk
        ? p.resolvedPhoneNg().trim().isNotEmpty ||
            p.resolvedNgAddress().trim().isNotEmpty
        : p.resolvedPhoneUk().trim().isNotEmpty ||
            p.resolvedUkAddress().trim().isNotEmpty;
    final otherHint = otherFilled
        ? ' Details for $otherCountry are saved but only count once you '
            'switch your primary country (Edit corridor / guide).'
        : '';
    final reviewHint = session.identityLevel < 100
        ? ' Community Lounge (report and block) unlocks at 100%. '
            'App Store reviewers: open UK/NG details, add any test phone and '
            'address, then any ID type/number plus any photo — we do not check '
            'government databases in this build.'
        : '';
    return 'Profile readiness ${session.identityLevel}%. ${gap ?? ''}$otherHint$reviewHint';
  }

  Widget _ukDetails(BuildContext context) {
    final p = session.profile;
    return Column(
      children: [
        _EditableTile(
          title: 'UK phone',
          value: p.resolvedPhoneUk(),
          decision: _decision(ProfileField.phoneUk),
          onEdit: () => _guardedEdit(
            context,
            field: ProfileField.phoneUk,
            title: 'UK phone',
            open: () => PhoneEditScreen.open(
              context,
              session: session,
              dial: PhoneDialCode.uk,
            ),
          ),
        ),
        _EditableTile(
          title: 'UK address',
          value: p.resolvedUkAddress(),
          decision: _decision(ProfileField.addressUk),
          onEdit: () => _guardedEdit(
            context,
            field: ProfileField.addressUk,
            title: 'UK address',
            open: () => AddressFinderScreen.open(
              context,
              session: session,
              lockedCountry: AddressCountry.uk,
            ),
          ),
        ),
        _EditableTile(
          title: 'ID type',
          value: p.ukIdType == UkIdType.drivingLicence
              ? 'Driving licence'
              : p.ukIdType == UkIdType.passport
                  ? 'Passport'
                  : '—',
          // Why: the type decides the number format, so it locks with the number.
          decision: _decision(ProfileField.ukIdNumber),
          onEdit: () => _guardedEdit(
            context,
            field: ProfileField.ukIdNumber,
            title: 'UK ID type',
            open: () => _pickUkIdType(context),
          ),
        ),
        _EditableTile(
          title: 'ID number',
          value: p.ukIdNumber,
          decision: _decision(ProfileField.ukIdNumber),
          onEdit: () => _guardedEdit(
            context,
            field: ProfileField.ukIdNumber,
            title: 'UK ID number',
            open: () => _editUkIdNumber(context),
          ),
        ),
        _UploadTile(
          title: 'ID image',
          uploaded: p.ukIdImageUrl.isNotEmpty,
          decision: _decision(ProfileField.ukIdImage),
          onUpload: () => _guardedEdit(
            context,
            field: ProfileField.ukIdImage,
            title: 'UK ID image',
            open: () => _uploadImage(
              context,
              label: 'uk_id',
              noun: 'ID image',
              stampField: ProfileField.ukIdImage,
              apply: (url) => session.patchProfile(
                (cur) => cur.copyWith(ukIdImageUrl: url),
              ),
            ),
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
          decision: _decision(ProfileField.phoneNg),
          onEdit: () => _guardedEdit(
            context,
            field: ProfileField.phoneNg,
            title: 'Nigeria phone',
            open: () => PhoneEditScreen.open(
              context,
              session: session,
              dial: PhoneDialCode.nigeria,
            ),
          ),
        ),
        _EditableTile(
          title: 'Nigeria address',
          value: p.resolvedNgAddress(),
          decision: _decision(ProfileField.addressNg),
          onEdit: () => _guardedEdit(
            context,
            field: ProfileField.addressNg,
            title: 'Nigeria address',
            open: () => AddressFinderScreen.open(
              context,
              session: session,
              lockedCountry: AddressCountry.nigeria,
            ),
          ),
        ),
        _EditableTile(
          title: 'NIN',
          value: p.nin,
          decision: _decision(ProfileField.nin),
          onEdit: () => _guardedEdit(
            context,
            field: ProfileField.nin,
            title: 'NIN',
            open: () => DigitCodeEditScreen.open(
              context,
              title: 'NIN',
              subtitle:
                  'Enter each digit of your National Identification Number.',
              length: InputValidators.ninLength,
              initialValue: p.nin,
              helperText: '11 digits',
              confirmSubjectLabel: 'NIN',
              noticeSlotId: 'ng-nin',
              validator: InputValidators.nin,
              policyField: ProfileField.nin,
              confirmedValue: _confirmedValue(ProfileField.nin, p.nin),
              onSave: (v) async {
                session.patchProfile((cur) => cur.copyWith(nin: v));
                await AuthService().persistProfile(
                  session,
                  stampFields: [ProfileField.nin],
                );
              },
            ),
          ),
        ),
        _UploadTile(
          title: 'NIN slip',
          uploaded: p.ninImageUrl.isNotEmpty,
          decision: _decision(ProfileField.ninSlip),
          onUpload: () => _guardedEdit(
            context,
            field: ProfileField.ninSlip,
            title: 'NIN slip',
            open: () => _uploadImage(
              context,
              label: 'nin',
              noun: 'NIN slip',
              stampField: ProfileField.ninSlip,
              apply: (url) => session.patchProfile(
                (cur) => cur.copyWith(ninImageUrl: url),
              ),
            ),
          ),
        ),
        const InlineNoticeHost(slotId: 'upload-nin'),
        _EditableTile(
          title: 'Passport number',
          value: p.passportNumber,
          decision: _decision(ProfileField.passportNumber),
          onEdit: () => _guardedEdit(
            context,
            field: ProfileField.passportNumber,
            title: 'Passport number',
            open: () => DigitCodeEditScreen.open(
              context,
              title: 'Passport number',
              subtitle: 'Enter each character of your passport number.',
              length: InputValidators.ngPassportLength,
              initialValue: p.passportNumber,
              digitsOnly: false,
              helperText: 'One letter then 8 digits · without spaces',
              confirmSubjectLabel: 'passport number',
              noticeSlotId: 'ng-passport',
              validator: InputValidators.ngPassport,
              policyField: ProfileField.passportNumber,
              confirmedValue: _confirmedValue(
                ProfileField.passportNumber,
                p.passportNumber,
              ),
              onSave: (v) async {
                session.patchProfile((cur) => cur.copyWith(passportNumber: v));
                await AuthService().persistProfile(
                  session,
                  stampFields: [ProfileField.passportNumber],
                );
              },
            ),
          ),
        ),
        _UploadTile(
          title: 'Intl passport image',
          uploaded: p.passportImageUrl.isNotEmpty,
          decision: _decision(ProfileField.passportImage),
          onUpload: () => _guardedEdit(
            context,
            field: ProfileField.passportImage,
            title: 'Intl passport image',
            open: () => _uploadImage(
              context,
              label: 'passport',
              noun: 'Intl passport image',
              stampField: ProfileField.passportImage,
              apply: (url) => session.patchProfile(
                (cur) => cur.copyWith(passportImageUrl: url),
              ),
            ),
          ),
        ),
        const InlineNoticeHost(slotId: 'upload-passport'),
      ],
    );
  }

  ChangeDecision _decision(String field) =>
      ProfileChangePolicy.evaluate(field, session.profile);

  /// The stored value counts as "already confirmed" only with a server stamp.
  String? _confirmedValue(String field, String value) =>
      session.profile.metaFor(field).confirmedAt != null ? value : null;

  /// Opens the editor, or explains the lock / cooldown when the field is closed.
  void _guardedEdit(
    BuildContext context, {
    required String field,
    required String title,
    required VoidCallback open,
  }) {
    final decision = _decision(field);
    if (decision.allowed) {
      open();
      return;
    }
    showChangeLockedSheet(
      context,
      title: title,
      decision: decision,
      onContactSupport: () => HelpSupportScreen.open(context, session),
    );
  }

  Future<void> _editName(BuildContext context) async {
    await EditTextScreen.open(
      context,
      title: 'Full legal name',
      initialValue: session.profile.fullLegalName,
      hint: 'First and last name',
      validator: InputValidators.fullLegalName,
      policyField: ProfileField.fullLegalName,
      textCapitalization: TextCapitalization.words,
      autofillHints: const [AutofillHints.name],
      onSave: (v) async {
        session.patchProfile((cur) => cur.copyWith(fullLegalName: v));
        await AuthService().persistProfile(
          session,
          stampFields: [ProfileField.fullLegalName],
        );
      },
    );
  }

  Future<void> _editUkIdNumber(BuildContext context) async {
    var type = session.profile.ukIdType;
    // Why: the number format depends on the type, so ask for it first.
    if (type == null) {
      await _pickUkIdType(context);
      type = session.profile.ukIdType;
      if (type == null || !context.mounted) return;
    }
    final isPassport = type == UkIdType.passport;
    final current = session.profile.ukIdNumber;
    await DigitCodeEditScreen.open(
      context,
      title: 'UK ID number',
      subtitle: isPassport
          ? 'Enter each digit of your UK passport number.'
          : 'Enter each character of your driving licence number.',
      length: InputValidators.ukIdLengthFor(type),
      initialValue: current.length == InputValidators.ukIdLengthFor(type)
          ? current
          : '',
      digitsOnly: isPassport,
      helperText: isPassport
          ? '9 digits'
          : 'Letters and numbers · 16 characters · without spaces',
      confirmSubjectLabel: 'ID number',
      noticeSlotId: 'uk-id-number',
      validator: (v) => InputValidators.ukIdNumber(v, type),
      policyField: ProfileField.ukIdNumber,
      confirmedValue: _confirmedValue(ProfileField.ukIdNumber, current),
      onSave: (v) async {
        session.patchProfile((cur) => cur.copyWith(ukIdNumber: v));
        await AuthService().persistProfile(
          session,
          stampFields: [ProfileField.ukIdNumber],
        );
      },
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
    required String noun,
    required void Function(String url) apply,
    String? stampField,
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
      notices.loading(slotId, 'Uploading ${noun.toLowerCase()}…');
      final bytes = await picked.readAsBytes();
      final mime = (picked.mimeType ?? '').trim().toLowerCase();
      final contentType = mime.startsWith('image/') ? mime : 'image/jpeg';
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
      await AuthService().persistProfile(
        session,
        stampFields: stampField == null ? const [] : [stampField],
      );
      notices.success(slotId, '$noun uploaded and saved');
    } catch (e) {
      final message = e.toString().contains('image_too_large')
          ? '$noun is too large — try a smaller photo'
          : e.toString().contains('not_signed_in')
              ? 'Sign in again to upload'
              : '$noun upload failed — try again';
      notices.error(slotId, message);
      debugPrint('profile_upload_failed label=$label error=$e');
    }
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
    required this.trustLabel,
    required this.onNotifications,
    required this.onFeedback,
    required this.onOpenPlayerCard,
    required this.onEditName,
    required this.onOpenPhoto,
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
  /// "Building" or "N%" — never a fake 50% floor.
  final String trustLabel;
  final VoidCallback onNotifications;
  final VoidCallback onFeedback;
  final VoidCallback onOpenPlayerCard;
  final VoidCallback onEditName;
  final VoidCallback onOpenPhoto;
  final VoidCallback onChangePhoto;
  final VoidCallback onShareDossier;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // Why: flush with scaffold — no page title; avatar/name carry identity.
    final pageBg = Theme.of(context).scaffoldBackgroundColor;

    return Column(
      children: [
        // Why: the avatar and camera badge must sit inside this Stack's bounds
        // (148 header + 44 overhang). Children painted outside with
        // Clip.none are not hit-tested, which made the camera button dead.
        SizedBox(
          height: 192,
          child: Stack(
            children: [
              ClipPath(
                clipper: const _ProfileHeaderWaveClipper(),
                child: ColoredBox(
                  color: pageBg,
                  child: SizedBox(
                    width: double.infinity,
                    height: 120,
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            StreamBuilder<NotificationMeta>(
                              stream: NotificationService().watchMeta(),
                              builder: (context, snap) {
                                final unread = snap.data?.unreadCount ?? 0;
                                return IconButton(
                                  tooltip: unread > 0
                                      ? 'Notifications ($unread unread)'
                                      : 'Notifications',
                                  onPressed: onNotifications,
                                  icon: Badge(
                                    isLabelVisible: unread > 0,
                                    label: Text(
                                      unread > 99 ? '99+' : '$unread',
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                    // Why: actionable chrome — default IconTheme color, not muted GudGideChromeText.
                                    child: const AppIcon(
                                      GudgideIcon.notifications,
                                      size: 28,
                                    ),
                                  ),
                                );
                              },
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: 'Feedback',
                              onPressed: onFeedback,
                              // Why: match Discover/Chat feedback — actionable, not near-background chrome tint.
                              icon: const AppIcon(GudgideIcon.feedback),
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
                bottom: 0,
                child: Center(
                  child: Stack(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: onOpenPhoto,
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
                              child: AppIcon(GudgideIcon.camera, size: 16, color: scheme.onPrimary),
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
        const SizedBox(height: 12),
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
                style: GudGideChromeText.description(context)?.copyWith(
                  fontSize: textTheme.titleSmall?.fontSize,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                bio,
                textAlign: TextAlign.center,
                style: GudGideChromeText.body(context),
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
                      child: const Text('Progress Card'),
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
                      label: 'READINESS',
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
                      value: trustLabel,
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
  final GudgideIcon icon;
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
                        AppIcon(card.icon, size: 22, color: scheme.onSecondaryContainer),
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
    this.key,
  });

  final GudgideIcon icon;
  final String label;
  final VoidCallback onTap;
  final Key? key;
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
                key: link.key,
                onTap: link.onTap,
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  children: [
                    AppIcon(link.icon, size: 20, color: scheme.primary),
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
            AppIcon(GudgideIcon.shield, size: 28, color: scheme.primary),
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
    this.decision,
  });

  final String title;
  final String value;
  final VoidCallback? onEdit;

  /// When blocked, the trailing icon is a lock and the reason shows below.
  final ChangeDecision? decision;

  @override
  Widget build(BuildContext context) {
    final blocked = decision != null && !decision!.allowed;
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value.isEmpty ? '—' : value),
          if (blocked)
            Text(
              decision!.needsSupport
                  ? 'Locked · contact support to change'
                  : 'Editable from ${_unlockLabel(decision!)}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
        ],
      ),
      trailing: onEdit == null
          ? null
          : IconButton(
              tooltip: blocked ? 'Why is this locked?' : 'Edit $title',
              icon: AppIcon(blocked ? GudgideIcon.lock : GudgideIcon.edit),
              onPressed: onEdit,
            ),
    );
  }

  static String _unlockLabel(ChangeDecision decision) {
    final at = decision.unlockAt;
    return at == null ? 'later' : ProfileChangePolicy.formatDate(at);
  }
}

/// Document upload row; locks once the document is saved (one upload each).
class _UploadTile extends StatelessWidget {
  const _UploadTile({
    required this.title,
    required this.uploaded,
    required this.decision,
    required this.onUpload,
  });

  final String title;
  final bool uploaded;
  final ChangeDecision decision;
  final VoidCallback onUpload;

  @override
  Widget build(BuildContext context) {
    final blocked = !decision.allowed;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(
        !uploaded
            ? 'Not uploaded'
            : blocked
                ? 'Uploaded · locked'
                : 'Uploaded',
      ),
      trailing: blocked
          ? IconButton(
              tooltip: 'Why is this locked?',
              icon: const AppIcon(GudgideIcon.lock),
              onPressed: onUpload,
            )
          : TextButton(
              onPressed: onUpload,
              child: Text(uploaded ? 'Replace' : 'Upload'),
            ),
    );
  }
}

/// Soft reminder when the member's destination is not in launchedDestinations.
class _DestinationLaunchBanner extends StatefulWidget {
  const _DestinationLaunchBanner({
    required this.session,
    required this.themeController,
  });

  final SessionState session;
  final ThemeController themeController;

  @override
  State<_DestinationLaunchBanner> createState() =>
      _DestinationLaunchBannerState();
}

class _DestinationLaunchBannerState extends State<_DestinationLaunchBanner> {
  final _service = DestinationLaunchService();
  bool _ready = false;
  bool _optingIn = false;

  @override
  void initState() {
    super.initState();
    _service.fetchLaunchedDestinations().then((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  Future<void> _notify() async {
    final code = widget.session.destinationCountry?.trim().toUpperCase();
    final email = widget.session.profile.email.trim();
    if (code == null || code.length != 2 || !email.contains('@')) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Add an email on your account to get launch notify.'),
        ),
      );
      return;
    }
    setState(() => _optingIn = true);
    final ok = await _service.optIn(
      email: email,
      destinationCountry: code,
      source: 'home',
    );
    if (!mounted) return;
    setState(() => _optingIn = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'We’ll email you when ${IsoCountries.labelFor(code)} launches.'
              : 'Could not save notify preference. Try again later.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const SizedBox.shrink();
    final code = widget.session.destinationCountry?.trim().toUpperCase();
    if (code == null || code.length != 2 || _service.isLaunched(code)) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    final label = IsoCountries.labelFor(code);
    return AppSectionCard(
      title: 'Destination not live yet',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            DestinationLaunchCopy.softGateMessage,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            'Your destination: $label. Keep your account open — we’ll notify you.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton(
                onPressed: _optingIn ? null : _notify,
                child: _optingIn
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Notify me by email'),
              ),
              OutlinedButton(
                onPressed: () => SettingsScreen.open(
                  context,
                  session: widget.session,
                  themeController: widget.themeController,
                ),
                child: const Text('Change destination'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
