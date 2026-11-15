import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/guide_options.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/services/admin_access_service.dart';
import 'package:gudgide/features/settings/delete_account_screen.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';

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
                subtitle: Text(
                  'Change anytime — nationality, residence, corridor, pathway, Journey pin, readiness, and AI companion',
                ),
              ),
              if (session.needsPassportNationality)
                ListTile(
                  leading: Icon(
                    Icons.info_outline,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  title: const Text('Add passport nationality'),
                  subtitle: const Text(
                    'Required for accurate IELTS, TB, and visa guidance — we never guess from ID uploads',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _pickPassportNationality(context),
                ),
              ListTile(
                title: const Text('Passport nationality'),
                subtitle: Text(
                  IsoCountries.labelFor(session.passportNationality),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _pickPassportNationality(context),
              ),
              ListTile(
                title: const Text('Current residence'),
                subtitle: Text(
                  IsoCountries.labelFor(session.currentResidenceCountry),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _pickCurrentResidence(context),
              ),
              ListTile(
                title: const Text('Destination'),
                subtitle: Text(
                  IsoCountries.labelFor(
                    session.destinationCountry ?? kUkDestinationCountryCode,
                  ),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _confirmUkDestination(context),
              ),
              ListTile(
                title: const Text('Household now'),
                subtitle: Text(
                  session.householdStatus?.label ?? 'Not set',
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _pickHousehold(context),
              ),
              if (session.householdStatus == HouseholdStatus.solo)
                ListTile(
                  title: const Text('Future family sponsorship'),
                  subtitle: Text(
                    session.futureFamilySponsorship?.label ?? 'Not set',
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _pickFutureFamily(context),
                ),
              ListTile(
                title: const Text('Corridor (guide market)'),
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
                  onSelectionChanged: (s) async {
                    session.updateGuide(corridor: s.first);
                    await _persistGuide();
                  },
                ),
              ),
              ListTile(
                title: const Text('Pathway'),
                subtitle: Text(session.pathway?.label ?? 'Not set'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _pickPathway(context),
              ),
              ListTile(
                title: const Text('Journey pin'),
                subtitle: Text(
                  GuideOptions.labelForJourneyPin(session.journeyEntryStageId),
                ),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _pickJourneyPin(context),
              ),
              ListTile(
                title: const Text('Readiness stage'),
                subtitle: Text(session.readinessStage ?? 'Not set'),
                trailing: const Icon(Icons.edit_outlined),
                onTap: () => _pickReadiness(context),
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
                title: const Text('Ban strikes'),
                subtitle: Text(
                  '${session.banStrikes}/2 · banned=${session.banned}',
                ),
              ),
              const Divider(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                              icon: const Icon(Icons.logout),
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
                      icon: const Icon(Icons.delete_forever_outlined),
                      label: const Text('Delete account'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            Theme.of(context).colorScheme.error,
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

  bool get _accountBusy => _signingOut || _deletingAccount;

  /// Why: Auth + session clear alone leave Settings on the navigator; pop to
  /// root so AppShell can paint onboarding after `onboardingComplete` flips.
  Future<void> _signOut() async {
    if (_accountBusy) return;
    setState(() => _signingOut = true);
    try {
      await AuthService().signOut(session);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not sign out: $e')),
      );
    }
  }

  Future<void> _deleteAccount() async {
    if (_accountBusy) return;
    final scheduled = await DeleteAccountScreen.open(
      context,
      session: session,
    );
    if (!scheduled || !mounted) return;
    setState(() => _deletingAccount = true);
    try {
      await AuthService().signOut(session);
      if (!mounted) return;
      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deletingAccount = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Account scheduled, but sign-out failed: $e')),
      );
    }
  }

  Future<void> _pickPassportNationality(BuildContext context) async {
    final chosen = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Passport nationality',
      searchHint: 'Search country or code…',
      selected: session.passportNationality,
      options: IsoCountries.all
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
      suggested: IsoCountries.suggested
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
    );
    if (chosen == null) return;
    session.updateStructuredProfile(passportNationality: chosen);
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

  Future<void> _confirmUkDestination(BuildContext context) async {
    session.updateStructuredProfile(
      destinationCountry: kUkDestinationCountryCode,
    );
    await _persistGuide();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Destination set to United Kingdom (GB)'),
      ),
    );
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
    final chosen = await OptionPickerScreen.open<MigrationPathway>(
      context,
      title: 'Choose your pathway',
      selected: session.pathway,
      options: MigrationPathway.values
          .map((p) => PickerOption(value: p, label: p.label))
          .toList(),
    );
    if (chosen == null) return;
    session.updateGuide(pathway: chosen);
    final options = GuideOptions.readinessFor(chosen);
    if (session.readinessStage != null &&
        !options.contains(session.readinessStage)) {
      session.clearReadinessStage();
    }
    // Why: pathway change swaps Stage 1–3 task sets; preserve verified vault URLs.
    await JourneyService().reseedForPathwayChange(session);
    await _persistGuide();
  }

  Future<void> _pickJourneyPin(BuildContext context) async {
    final chosen = await OptionPickerScreen.open<String>(
      context,
      title: 'Where are you in Journey?',
      selected: session.journeyEntryStageId,
      options: GuideOptions.journeyPins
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
    final options = GuideOptions.readinessFor(session.pathway);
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
