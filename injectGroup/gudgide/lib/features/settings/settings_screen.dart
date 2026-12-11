import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/guide_options.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/notification_sounds.dart';
import 'package:gudgide/core/profile_change_policy.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/device_os_notifications.dart';
import 'package:gudgide/features/settings/change_email_screen.dart';
import 'package:gudgide/features/settings/change_password_screen.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/features/journey/journey_pathway_reroute.dart';
import 'package:gudgide/features/settings/delete_account_screen.dart';
import 'package:gudgide/features/settings/forget_device_dialog.dart';
import 'package:gudgide/features/settings/sign_out_dialog.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/destination_launch_service.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/notification_sound_service.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/services/strike_policy.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';
import 'package:gudgide/widgets/sign_in_security_method_section.dart';
import 'package:gudgide/widgets/top_notice.dart';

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
  bool _deletingAccount = false;
  bool _adminBusy = false;
  bool _signingOut = false;
  bool _forgettingDevice = false;
  late final RagClient _guide = RagClient();
  final _destinationLaunch = DestinationLaunchService();

  /// Null while the saved decision is still loading.
  bool? _aiGuideOn;

  SessionState get session => widget.session;
  ThemeController get themeController => widget.themeController;

  @override
  void initState() {
    super.initState();
    // Why: refresh claim/invite visibility whenever Settings opens.
    _adminAccess.refreshAccess(session);
    unawaited(_syncEmail());
    unawaited(_loadAiGuide());
    unawaited(_destinationLaunch.fetchLaunchedDestinations());
  }

  String _destinationSubtitle(SessionState session) {
    final code = session.destinationCountry ?? kUkDestinationCountryCode;
    final label = IsoCountries.labelFor(code);
    if (_destinationLaunch.isLaunched(code)) {
      return '$label · live';
    }
    return '$label · not launched yet — we will notify you';
  }

  Future<void> _loadAiGuide() async {
    final granted = await _guide.aiConsentGranted();
    if (mounted) setState(() => _aiGuideOn = granted);
  }

  /// Why: the switch is the way to withdraw AI consent as easily as it was
  /// given. A failed save reverts the switch so it never shows a false state.
  Future<void> _onAiGuideSwitch(bool enabled) async {
    setState(() => _aiGuideOn = enabled);
    try {
      await _guide.setAiConsent(granted: enabled);
    } catch (e) {
      debugPrint('settings_ai_consent_failed: ${e.runtimeType}');
      if (mounted) setState(() => _aiGuideOn = !enabled);
    }
  }

  /// Why: a verified email change completes in the user's inbox, outside the
  /// app — pull the new address in whenever Settings opens.
  Future<void> _syncEmail() async {
    try {
      await AuthService().syncEmailFromAuth(session);
    } catch (e) {
      debugPrint('settings_sync_email_failed: $e');
    }
  }

  Future<void> _onAdminSwitch(bool enabled) async {
    if (_adminBusy) return;
    setState(() => _adminBusy = true);
    final result = await _adminAccess.setAdminEnabled(
      session,
      enabled: enabled,
    );
    if (!mounted) return;
    setState(() => _adminBusy = false);
    if (!result.ok && result.message != null) {
      TopNoticeMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.message!)));
    } else if (enabled && session.roles.contains('superAdmin')) {
      TopNoticeMessenger.of(context).showSnackBar(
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
            icon: const AppIcon(GudgideIcon.feedback),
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

          // Why: titled AppSectionCards match Profile/Journey shells so Settings
          // is scannable by job (Guide · alerts · AI · security · account).
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              AppSectionIntro(
                title: 'Settings',
                storageKey: 'settings_intro',
                child: const Text(
                  'Change anytime — Guide, appearance, alerts, AI, sign-in, '
                  'and extra security.',
                ),
              ),
              AppSectionCard(
                title: 'Guide',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (session.guideIntakeIncomplete)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: AppIcon(
                          GudgideIcon.info,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        title: const Text('Finish your Guide details'),
                        subtitle: Text(
                          session.needsPassportNationality
                              ? 'Profile readiness can be 100% while Guide '
                                  'fields are still missing. Add nationalities, '
                                  'travel passports, residence, household, '
                                  'pathway, and readiness below.'
                              : 'Some Guide fields are missing (pathway, '
                                  'readiness, residence, or household). Profile '
                                  'readiness only covers identity — fill these '
                                  'so your Journey stays accurate.',
                        ),
                      ),
                    if (session.needsPassportNationality)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: AppIcon(
                          GudgideIcon.info,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        title: const Text('Add nationalities'),
                        subtitle: const Text(
                          'Select every nationality you hold, then each '
                          'passport you will travel with',
                        ),
                        trailing: const AppIcon(GudgideIcon.chevronRight),
                        onTap: () => _addTravelPassport(context),
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Nationalities held'),
                      subtitle: Text(
                        session.nationalities.isEmpty
                            ? 'Not set'
                            : session.nationalities
                                  .map(IsoCountries.labelFor)
                                  .join(', '),
                      ),
                      trailing: const AppIcon(GudgideIcon.add),
                      onTap: () => _addNationality(context),
                    ),
                    if (session.nationalities.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final code in session.nationalities)
                              InputChip(
                                label: Text(IsoCountries.labelFor(code)),
                                deleteIcon: const AppIcon(
                                  GudgideIcon.close,
                                  size: 18,
                                ),
                                deleteButtonTooltipMessage:
                                    'Remove ${IsoCountries.labelFor(code)}',
                                onDeleted: () =>
                                    _removeNationality(context, code),
                              ),
                          ],
                        ),
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Travel passports'),
                      subtitle: Text(
                        session.travelPassports.isEmpty
                            ? 'Not set'
                            : session.travelPassports
                                  .map(IsoCountries.labelFor)
                                  .join(', '),
                      ),
                      trailing: const AppIcon(GudgideIcon.add),
                      onTap: () => _addTravelPassport(context),
                    ),
                    if (session.travelPassports.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final code in session.travelPassports)
                              InputChip(
                                label: Text(IsoCountries.labelFor(code)),
                                deleteIcon: const AppIcon(
                                  GudgideIcon.close,
                                  size: 18,
                                ),
                                deleteButtonTooltipMessage:
                                    'Remove ${IsoCountries.labelFor(code)} '
                                    'passport',
                                onDeleted: () =>
                                    _removeTravelPassport(context, code),
                              ),
                          ],
                        ),
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Current residence'),
                      subtitle: Text(
                        IsoCountries.labelFor(session.currentResidenceCountry),
                      ),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => _pickCurrentResidence(context),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Destination'),
                      subtitle: Text(_destinationSubtitle(session)),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => _pickDestination(context),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Household now'),
                      subtitle: Text(
                        session.householdStatus?.label ?? 'Not set',
                      ),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => _pickHousehold(context),
                    ),
                    if (session.householdStatus == HouseholdStatus.solo)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Future family sponsorship'),
                        subtitle: Text(
                          session.futureFamilySponsorship?.label ?? 'Not set',
                        ),
                        trailing: const AppIcon(GudgideIcon.edit),
                        onTap: () => _pickFutureFamily(context),
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Corridor (guide market)'),
                      subtitle: Text(
                        session.corridor == Corridor.nigeria
                            ? 'Nigeria'
                            : 'United Kingdom',
                      ),
                      trailing: SegmentedButton<Corridor>(
                        segments: const [
                          ButtonSegment(
                            value: Corridor.nigeria,
                            label: Text('NG'),
                          ),
                          ButtonSegment(
                            value: Corridor.uk,
                            label: Text('UK'),
                          ),
                        ],
                        selected: {session.corridor},
                        onSelectionChanged: (s) async {
                          session.updateGuide(corridor: s.first);
                          await _persistGuide();
                        },
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Pathway'),
                      subtitle: Text(
                        session.pathway?.labelForDestination(
                              session.destinationCountry,
                            ) ??
                            'Not set',
                      ),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => _pickPathway(context),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Journey pin'),
                      subtitle: Text(
                        GuideOptions.labelForJourneyPin(
                          session.journeyEntryStageId,
                          destinationCountry: session.destinationCountry,
                        ),
                      ),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => _pickJourneyPin(context),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Readiness stage'),
                      subtitle: Text(session.readinessStage ?? 'Not set'),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => _pickReadiness(context),
                    ),
                  ],
                ),
              ),
              AppSectionCard(
                title: 'Appearance',
                child: ListenableBuilder(
                  listenable: themeController,
                  builder: (context, _) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: AppIcon(themeController.icon),
                      title: const Text('Theme'),
                      subtitle: Text(themeController.label),
                      trailing: FilledButton.tonal(
                        onPressed: themeController.cycle,
                        child: Text(themeController.label),
                      ),
                    );
                  },
                ),
              ),
              AppSectionCard(
                title: 'Notifications',
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('In-app notifications'),
                      subtitle: const Text(
                        'Inbox alerts (Profile bell) and Workspace reminders',
                      ),
                      value: session.profile.notificationsEnabled,
                      onChanged: (on) => _saveNotificationSwitch(
                        on,
                        previous: session.profile.notificationsEnabled,
                        apply: session.setNotificationsEnabled,
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Email notifications'),
                      subtitle: const Text(
                        'Updates by email. Sign-in codes and password resets '
                        'are always sent.',
                      ),
                      value: session.profile.emailNotificationsEnabled,
                      onChanged: (on) => _saveNotificationSwitch(
                        on,
                        previous: session.profile.emailNotificationsEnabled,
                        apply: session.setEmailNotificationsEnabled,
                      ),
                    ),
                    if (!kIsWeb)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Vibration & haptics'),
                        subtitle: const Text(
                          'Phone vibration for alerts, plus tactile feedback '
                          'in the app',
                        ),
                        value: session.profile.notificationVibrationEnabled,
                        onChanged: (on) => _saveVibrationSwitch(on),
                      ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Chat message sound'),
                      subtitle: Text(
                        GudgideNotificationSound.fromId(
                          session.profile.messageNotificationSoundId,
                          fallback: GudgideNotificationSound.messageDefault,
                        ).label,
                      ),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => _pickNotificationSound(
                        kind: _NotificationSoundKind.message,
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('System alert sound'),
                      subtitle: Text(
                        GudgideNotificationSound.fromId(
                          session.profile.systemNotificationSoundId,
                          fallback: GudgideNotificationSound.systemDefault,
                        ).label,
                      ),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => _pickNotificationSound(
                        kind: _NotificationSoundKind.system,
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Calendar alarm sound'),
                      subtitle: Text(
                        GudgideNotificationSound.fromId(
                          session.profile.alarmNotificationSoundId,
                          fallback: GudgideNotificationSound.alarmDefault,
                        ).label,
                      ),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => _pickNotificationSound(
                        kind: _NotificationSoundKind.alarm,
                      ),
                    ),
                    if (!kIsWeb)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Device notification settings'),
                        subtitle: const Text(
                          'Banners, badges, and channel sounds on this phone',
                        ),
                        trailing: const AppIcon(GudgideIcon.chevronRight),
                        onTap: _openDeviceNotificationSettings,
                      ),
                  ],
                ),
              ),
              AppSectionCard(
                title: 'AI companion',
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('AI guide'),
                      subtitle: const Text(
                        'Your messages go to Google Vertex AI so the gudgide '
                        'companion AI can reply. Off means the guide stays '
                        'silent.',
                      ),
                      value: _aiGuideOn ?? false,
                      onChanged: _aiGuideOn == null ? null : _onAiGuideSwitch,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('AI app help'),
                      subtitle: const Text(
                        'Let every AI guide act for you in the app — Journey, '
                        'Workspace, Profile, Discover, and more. Off means '
                        'guides only advise and open screens.',
                      ),
                      value: session.profile.aiAppAgencyEnabled,
                      onChanged: (on) => _saveAiAppAgencySwitch(on),
                    ),
                  ],
                ),
              ),
              if (session.canSeeAdminSwitch)
                AppSectionCard(
                  title: 'Staff access',
                  child: SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Staff / admin dashboard'),
                    subtitle: Text(adminSubtitle),
                    value: session.isAdmin,
                    onChanged: _adminBusy ? null : _onAdminSwitch,
                  ),
                ),
              AppSectionCard(
                title: 'Sign-in',
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Email'),
                      subtitle: Text(
                        session.profile.email.isEmpty
                            ? 'Not registered yet'
                            : '${session.profile.email} · '
                                  '${session.profile.emailVerified ? 'verified' : 'not verified'}',
                      ),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () =>
                          ChangeEmailScreen.open(context, session: session),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Password'),
                      subtitle: const Text('Change your sign-in password'),
                      trailing: const AppIcon(GudgideIcon.edit),
                      onTap: () => ChangePasswordScreen.open(
                        context,
                        session: session,
                      ),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Forget this device'),
                      subtitle: const Text(
                        'Stop remembering this account here, so sign-in '
                        'starts from scratch',
                      ),
                      trailing: _forgettingDevice
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const AppIcon(GudgideIcon.chevronRight),
                      onTap: _forgettingDevice ? null : _forgetThisDevice,
                    ),
                  ],
                ),
              ),
              AppSectionCard(
                title: 'Extra security',
                child: SignInSecurityMethodSection(session: session),
              ),
              AppSectionCard(
                title: 'Account',
                bottomPadding: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Full legal name'),
                      subtitle: Text(_nameStatus()),
                      trailing: const AppIcon(GudgideIcon.lock),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Community strikes'),
                      subtitle: Text(
                        session.banned
                            ? 'Chat access removed after $kMaxStrikes strikes'
                            : '${session.banStrikes}/$kMaxStrikes · Trust '
                                  '${communityTrustPercentLabel(
                                    trustScore:
                                        session.profile.reputation.trustScore,
                                    helpfulCount: session
                                        .profile.reputation.helpfulCount,
                                    aiVerifiedCount: session
                                        .profile.reputation.aiVerifiedCount,
                                  )}',
                      ),
                    ),
                    const SizedBox(height: 8),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: _signingOut
                          ? const SizedBox(
                              key: ValueKey('sign-out-busy'),
                              height: 48,
                              child: Center(
                                child: SizedBox(
                                  width: 24,
                                  height: 24,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                ),
                              ),
                            )
                          : FilledButton.icon(
                              key: const ValueKey('sign-out-ready'),
                              onPressed: _accountBusy ? null : _signOut,
                              icon: const AppIcon(GudgideIcon.logout),
                              label: const Text('Sign out'),
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    Theme.of(context).colorScheme.error,
                                foregroundColor:
                                    Theme.of(context).colorScheme.onError,
                                minimumSize: const Size.fromHeight(48),
                              ),
                            ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _accountBusy ? null : _deleteAccount,
                      icon: const AppIcon(GudgideIcon.delete),
                      label: const Text('Delete account'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// Name is the one profile field with a once-only correction.
  String _nameStatus() {
    final name = session.profile.fullLegalName.trim();
    final decision = ProfileChangePolicy.evaluate(
      ProfileField.fullLegalName,
      session.profile,
    );
    final shown = name.isEmpty ? 'Not set' : name;
    return decision.allowed
        ? '$shown · can be corrected once from Profile'
        : '$shown · locked — contact support to change';
  }

  bool get _accountBusy => _signingOut || _deletingAccount;

  /// Why: Auth + session clear alone leave Settings on the navigator; pop to
  /// root so AppShell can paint onboarding after `onboardingComplete` flips.
  /// Confirm first so an accidental tap does not end the session.
  Future<void> _signOut() async {
    if (_accountBusy) return;
    final confirmed = await confirmSignOut(context);
    if (!confirmed || !mounted) return;
    setState(() => _signingOut = true);
    try {
      await AuthService().signOut(session);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      TopNoticeMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Could not sign out: $e')));
    }
  }

  /// Why: the switch flips at once so it feels instant, but the Functions-side
  /// gate reads Firestore, so a failed save reverts it rather than showing a
  /// choice that was never stored. Permission prompts stay best-effort so an OS
  /// deny does not undo a preference that already saved.
  Future<void> _saveNotificationSwitch(
    bool enabled, {
    required bool previous,
    required void Function(bool) apply,
  }) async {
    apply(enabled);
    try {
      await AuthService().persistNotificationPrefs(session);
      if (enabled && !kIsWeb) {
        unawaited(DeviceOsNotifications.instance.requestPermissions());
      }
    } catch (e) {
      debugPrint('settings_notification_save_failed: ${e.runtimeType}');
      apply(previous);
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save your notification setting. Try again.'),
        ),
      );
    }
  }

  Future<void> _saveAiAppAgencySwitch(bool enabled) async {
    final previous = session.profile.aiAppAgencyEnabled;
    session.setAiAppAgencyEnabled(enabled);
    try {
      await AuthService().persistAiAppAgency(session);
    } catch (e) {
      debugPrint('settings_ai_app_agency_save_failed: ${e.runtimeType}');
      session.setAiAppAgencyEnabled(previous);
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save AI app help. Try again.'),
        ),
      );
    }
  }

  Future<void> _saveVibrationSwitch(bool enabled) async {
    final previous = session.profile.notificationVibrationEnabled;
    session.setNotificationVibrationEnabled(enabled);
    AppHaptics.enabled = enabled;
    if (enabled) await AppHaptics.selection();
    try {
      await AuthService().persistNotificationPrefs(session);
      unawaited(
        NotificationSoundService().ensureChannels(
          messageTone: GudgideNotificationSound.fromId(
            session.profile.messageNotificationSoundId,
            fallback: GudgideNotificationSound.messageDefault,
          ),
          systemTone: GudgideNotificationSound.fromId(
            session.profile.systemNotificationSoundId,
            fallback: GudgideNotificationSound.systemDefault,
          ),
          alarmTone: GudgideNotificationSound.fromId(
            session.profile.alarmNotificationSoundId,
            fallback: GudgideNotificationSound.alarmDefault,
          ),
          vibrationEnabled: enabled,
        ),
      );
    } catch (e) {
      debugPrint('settings_vibration_save_failed: ${e.runtimeType}');
      session.setNotificationVibrationEnabled(previous);
      AppHaptics.enabled = previous;
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save your vibration setting. Try again.'),
        ),
      );
    }
  }

  Future<void> _pickNotificationSound({
    required _NotificationSoundKind kind,
  }) async {
    final sounds = NotificationSoundService();
    final currentId = switch (kind) {
      _NotificationSoundKind.message =>
        session.profile.messageNotificationSoundId,
      _NotificationSoundKind.system =>
        session.profile.systemNotificationSoundId,
      _NotificationSoundKind.alarm => session.profile.alarmNotificationSoundId,
    };
    final current = GudgideNotificationSound.fromId(
      currentId,
      fallback: switch (kind) {
        _NotificationSoundKind.message =>
          GudgideNotificationSound.messageDefault,
        _NotificationSoundKind.system => GudgideNotificationSound.systemDefault,
        _NotificationSoundKind.alarm => GudgideNotificationSound.alarmDefault,
      },
    );
    final selectable = kind == _NotificationSoundKind.alarm
        ? GudgideNotificationSound.alarmSelectable
        : GudgideNotificationSound.softSelectable;
    final picked = await OptionPickerScreen.open<GudgideNotificationSound>(
      context,
      title: switch (kind) {
        _NotificationSoundKind.message => 'Chat message sound',
        _NotificationSoundKind.system => 'System alert sound',
        _NotificationSoundKind.alarm => 'Calendar alarm sound',
      },
      options: [
        for (final tone in selectable)
          PickerOption(
            value: tone,
            label: '${tone.label} — ${tone.subtitle}',
          ),
      ],
      selected: current,
    );
    if (!mounted || picked == null) {
      await sounds.dispose();
      return;
    }
    await sounds.play(picked, notificationsEnabled: true);
    final previous = currentId;
    switch (kind) {
      case _NotificationSoundKind.message:
        session.setMessageNotificationSoundId(picked.id);
      case _NotificationSoundKind.system:
        session.setSystemNotificationSoundId(picked.id);
      case _NotificationSoundKind.alarm:
        session.setAlarmNotificationSoundId(picked.id);
    }
    try {
      await AuthService().persistNotificationPrefs(session);
      unawaited(
        sounds.ensureChannels(
          messageTone: GudgideNotificationSound.fromId(
            session.profile.messageNotificationSoundId,
            fallback: GudgideNotificationSound.messageDefault,
          ),
          systemTone: GudgideNotificationSound.fromId(
            session.profile.systemNotificationSoundId,
            fallback: GudgideNotificationSound.systemDefault,
          ),
          alarmTone: GudgideNotificationSound.fromId(
            session.profile.alarmNotificationSoundId,
            fallback: GudgideNotificationSound.alarmDefault,
          ),
          vibrationEnabled: session.profile.notificationVibrationEnabled,
        ),
      );
    } catch (e) {
      debugPrint('settings_sound_save_failed: ${e.runtimeType}');
      switch (kind) {
        case _NotificationSoundKind.message:
          session.setMessageNotificationSoundId(previous);
        case _NotificationSoundKind.system:
          session.setSystemNotificationSoundId(previous);
        case _NotificationSoundKind.alarm:
          session.setAlarmNotificationSoundId(previous);
      }
      if (mounted) {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save your sound choice. Try again.'),
          ),
        );
      }
    } finally {
      await sounds.dispose();
    }
  }

  Future<void> _openDeviceNotificationSettings() async {
    try {
      await DeviceOsNotifications.instance.ensureInitialized(
        messageTone: GudgideNotificationSound.fromId(
          session.profile.messageNotificationSoundId,
          fallback: GudgideNotificationSound.messageDefault,
        ),
        systemTone: GudgideNotificationSound.fromId(
          session.profile.systemNotificationSoundId,
          fallback: GudgideNotificationSound.systemDefault,
        ),
        vibrationEnabled: session.profile.notificationVibrationEnabled,
      );
    } catch (e) {
      debugPrint('settings_os_notif_init_failed: ${e.runtimeType}');
    }
    final sounds = NotificationSoundService();
    final opened = await sounds.openDeviceNotificationSettings();
    await sounds.dispose();
    if (!opened && mounted) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not open device notification settings from here.',
          ),
        ),
      );
    }
  }

  Future<void> _forgetThisDevice() async {
    if (_forgettingDevice) return;
    final confirmed = await confirmForgetThisDevice(
      context,
      email: session.profile.email,
    );
    if (!confirmed || !mounted) return;
    setState(() => _forgettingDevice = true);
    try {
      await AuthService().forgetRememberedAccount();
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'This device no longer remembers your account. '
            'You are still signed in.',
          ),
        ),
      );
    } catch (e) {
      debugPrint('settings_forget_device_failed: ${e.runtimeType}');
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not forget this device. Nothing was changed. Try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _forgettingDevice = false);
    }
  }

  Future<void> _deleteAccount() async {
    if (_accountBusy) return;
    final scheduled = await DeleteAccountScreen.open(context, session: session);
    if (!scheduled || !mounted) return;
    setState(() => _deletingAccount = true);
    try {
      await AuthService().signOut(session);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deletingAccount = false);
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Account scheduled, but sign-out failed: $e')),
      );
    }
  }

  Future<void> _addNationality(BuildContext context) async {
    final chosen = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Add a nationality',
      searchHint: 'Search country or code…',
      selected: null,
      options: IsoCountries.all
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
      suggested: IsoCountries.suggested
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
    );
    if (chosen == null) return;
    final next = {
      ...session.nationalities,
      chosen.trim().toUpperCase(),
    }.toList()..sort();
    // Why: a sole nationality can only be the passport; with several, ask below.
    session.updateStructuredProfile(
      nationalities: next,
      travelPassports: next.length == 1 ? next : null,
    );
    await _persistGuide();
    if (!context.mounted) return;
    if (session.travelPassports.isEmpty) {
      await _addTravelPassport(context);
    }
  }

  Future<void> _removeNationality(BuildContext context, String code) async {
    final next = session.nationalities.where((c) => c != code).toList();
    // Why: Firestore rules refuse emptying a filled nationalities list (wipe
    // backstop). Keep at least one held nationality once set.
    if (next.isEmpty) {
      if (!context.mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Keep at least one nationality. Add another before removing this one.',
          ),
        ),
      );
      return;
    }
    // Why: the session drops the removed nationality's passport with it.
    session.updateStructuredProfile(
      nationalities: next,
      travelPassports: next.length == 1 ? next : null,
    );
    await _persistGuide();
    if (!context.mounted) return;
    if (session.travelPassports.isEmpty) {
      await _addTravelPassport(context);
    }
  }

  Future<void> _addTravelPassport(BuildContext context) async {
    // Why: same searchable list as nationalities. Listing only held
    // nationalities left this screen empty for most members.
    PickerOption<String> option(IsoCountry c) =>
        PickerOption<String>(value: c.code, label: c.label);
    bool notYetPassport(IsoCountry c) =>
        !session.travelPassports.contains(c.code);
    final chosen = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Add a travel passport',
      searchHint: 'Search country or code…',
      selected: null,
      options: IsoCountries.all
          .where(notYetPassport)
          .map(option)
          .toList(growable: false),
      suggested: IsoCountries.suggested
          .where(notYetPassport)
          .map(option)
          .toList(growable: false),
    );
    if (chosen == null) return;
    final code = chosen.trim().toUpperCase();
    // Why: holding a passport means holding that nationality.
    session.updateStructuredProfile(
      nationalities: [...session.nationalities, code],
      travelPassports: [...session.travelPassports, code],
    );
    await _persistGuide();
  }

  Future<void> _removeTravelPassport(
    BuildContext context,
    String code,
  ) async {
    final next = session.travelPassports
        .where((c) => c != code)
        .toList(growable: false);
    // Why: rules refuse emptying travelPassportNationalities once filled.
    if (next.isEmpty) {
      if (!context.mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Keep at least one travel passport. Add another before removing this one.',
          ),
        ),
      );
      return;
    }
    session.updateStructuredProfile(travelPassports: next);
    await _persistGuide();
  }

  Future<void> _pickCurrentResidence(BuildContext context) async {
    final chosen = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Current residence',
      searchHint: 'Search country or code…',
      selected: session.currentResidenceCountry,
      options: IsoCountries.all
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
      suggested: IsoCountries.suggested
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
    );
    if (chosen == null) return;
    session.updateStructuredProfile(currentResidenceCountry: chosen);
    await _persistGuide();
  }

  Future<void> _pickDestination(BuildContext context) async {
    await _destinationLaunch.fetchLaunchedDestinations();
    if (!context.mounted) return;
    final chosen = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Destination country',
      searchHint: 'Search country or code…',
      selected: session.destinationCountry ?? kUkDestinationCountryCode,
      options: IsoCountries.all
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
      suggested: IsoCountries.suggested
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
    );
    if (chosen == null) return;
    final code = chosen.trim().toUpperCase();
    final previous = session.destinationCountry;
    final destinationFlipped = destinationCountryChanged(previous, code);
    session.updateStructuredProfile(destinationCountry: code);
    final pathwayCleared = _clearIncompatiblePathwayForDestination(code);
    await _persistGuide();
    // Why: GB↔NG must rebuild Journey even when pathway stays compatible —
    // otherwise the in-memory UKVI spine (e.g. FX / Middlesex) stays on screen.
    if (destinationFlipped) {
      await JourneyService().reseedForDestinationChange(
        session,
        fromDestination: previous,
      );
    } else if (pathwayCleared) {
      await JourneyService().reseedForPathwayChange(session);
    }
    if (!context.mounted) return;
    if (!_destinationLaunch.isLaunched(code)) {
      final email = session.profile.email.trim();
      if (email.contains('@')) {
        await _destinationLaunch.optIn(
          email: email,
          destinationCountry: code,
          source: 'settings',
        );
      }
      if (!context.mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${IsoCountries.labelFor(code)} is not live yet. '
            'We will notify you when it launches.'
            '${pathwayCleared ? ' Choose a pathway that fits this destination.' : ''}',
          ),
        ),
      );
      return;
    }
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          pathwayCleared
              ? 'Destination set to ${IsoCountries.labelFor(code)}. '
                  'Your previous pathway did not fit — pick a new pathway.'
              : destinationFlipped
                  ? 'Destination set to ${IsoCountries.labelFor(code)}. '
                      'Your Journey steps were updated for this destination.'
                  : 'Destination set to ${IsoCountries.labelFor(code)}',
        ),
      ),
    );
  }

  /// Clears pathway/readiness when the destination no longer allows them.
  bool _clearIncompatiblePathwayForDestination(String destinationIso) {
    final pathway = session.pathway;
    if (pathway == null) return false;
    final allowed = pathwayAllowedForProfile(
      pathway: pathway,
      nationalities: session.nationalities,
      destinationCountry: destinationIso,
    );
    if (allowed) {
      final options = GuideOptions.readinessFor(
        pathway,
        destinationCountry: destinationIso,
      );
      if (session.readinessStage != null &&
          !options.contains(session.readinessStage)) {
        session.clearReadinessStage();
      }
      return false;
    }
    session.clearPathwaySelection();
    return true;
  }

  Future<void> _pickHousehold(BuildContext context) async {
    final chosen = await OptionPickerScreen.open<HouseholdStatus>(
      context,
      title: 'Household now',
      selected: session.householdStatus,
      options: HouseholdStatus.values
          .map((h) => PickerOption(value: h, label: h.label))
          .toList(),
    );
    if (chosen == null) return;
    session.updateStructuredProfile(
      householdStatus: chosen,
      clearFutureFamilySponsorship: chosen != HouseholdStatus.solo,
    );
    await _persistGuide();
  }

  Future<void> _pickFutureFamily(BuildContext context) async {
    final chosen = await OptionPickerScreen.open<FutureFamilySponsorship>(
      context,
      title: 'Future family sponsorship',
      selected: session.futureFamilySponsorship,
      options: FutureFamilySponsorship.values
          .map((v) => PickerOption(value: v, label: v.label))
          .toList(),
    );
    if (chosen == null) return;
    session.updateStructuredProfile(futureFamilySponsorship: chosen);
    await _persistGuide();
  }

  Future<void> _pickPathway(BuildContext context) async {
    final pathways = pathwaysForProfile(
      nationalities: session.nationalities,
      destinationCountry: session.destinationCountry,
    );
    final chosen = await OptionPickerScreen.open<MigrationPathway>(
      context,
      title: 'Choose your pathway',
      selected: session.pathway,
      options: pathways
          .map(
            (p) => PickerOption(
              value: p,
              label: p.labelForDestination(session.destinationCountry),
            ),
          )
          .toList(),
    );
    if (chosen == null) return;
    final previous = session.pathway;
    session.updateGuide(pathway: chosen);
    final options = GuideOptions.readinessFor(
      chosen,
      destinationCountry: session.destinationCountry,
    );
    if (session.readinessStage != null &&
        !options.contains(session.readinessStage)) {
      session.clearReadinessStage();
    }
    // Why: pathway change swaps Stage 1–3 task sets; preserve verified vault URLs.
    final progress = await JourneyService().reseedForPathwayChange(session);
    await _persistGuide();
    if (!context.mounted) return;
    final summary = progress.lastRerouteSummary?.trim();
    if (summary != null &&
        summary.isNotEmpty &&
        previous != null &&
        previous != chosen) {
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text(summary)),
      );
    }
  }

  Future<void> _pickJourneyPin(BuildContext context) async {
    final chosen = await OptionPickerScreen.open<String>(
      context,
      title: 'Where are you in Journey?',
      selected: session.journeyEntryStageId,
      options: GuideOptions.journeyPinsFor(session.destinationCountry)
          .map((p) => PickerOption(value: p.id, label: p.label))
          .toList(),
    );
    if (chosen == null) return;
    session.setJourneyEntryStageId(chosen);
    // Why: rebuild active / skipped-unverified stages from the new pin.
    await JourneyService().reseedForPathwayChange(session);
    await _persistGuide();
  }

  Future<void> _pickReadiness(BuildContext context) async {
    final options = GuideOptions.readinessFor(
      session.pathway,
      destinationCountry: session.destinationCountry,
    );
    final chosen = await OptionPickerScreen.open<String>(
      context,
      title: 'Readiness stage',
      selected: session.readinessStage,
      options: options.map((r) => PickerOption(value: r, label: r)).toList(),
    );
    if (chosen == null) return;
    session.updateGuide(readinessStage: chosen);
    await _persistGuide();
  }

  Future<void> _persistGuide() async {
    try {
      await AuthService().persistProfile(session);
    } catch (e) {
      debugPrint('settings_persist_guide_failed: $e');
    }
  }
}

enum _NotificationSoundKind { message, system, alarm }
