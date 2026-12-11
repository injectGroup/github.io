import 'package:gudgide/core/input_validators.dart';
import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/core/auth_guidance.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/guide_options.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/services/destination_launch_service.dart';
import 'package:gudgide/core/onboarding_actions.dart';
import 'package:gudgide/core/onboarding_conflicts.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/services/admin_mfa_service.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/location_gate.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/remembered_account_store.dart';
import 'package:gudgide/services/vpn_risk_client.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/bot_presence.dart';
import 'package:gudgide/widgets/brand_mark.dart';
import 'package:gudgide/widgets/chat_send_button.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/legal_footer.dart';
import 'package:gudgide/widgets/mfa_challenge_dialog.dart';
import 'package:gudgide/widgets/obscuring_text_controller.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:url_launcher/url_launcher.dart';

enum _RevealPhase { typing, text, image }

/// Sequential hard gate, structured profile, pathway, then account.
/// Why: passport nationality is an explicit declaration; confirmation email
/// is pathway-aware.
/// Order: AI permission → location → age → VPN → nationality → residence →
/// destination → corridor → pathway → readiness → journey pin → household →
/// account → OTP.
///
/// Login may collect email/password first; after auth succeeds, any open
/// access-gate steps (location / 18+ / VPN) run before Start exploring.
enum _AccessGateStage {
  /// Asked once right after the welcome, before any guide turn. Why: the first
  /// guide turn used to be the location clarification, so the permission prompt
  /// replaced it mid-step. Skipped when consent is already on this device.
  aiConsent,
  location,
  age,
  vpn,
  nationalities,
  travelPassport,
  currentResidence,
  destinationConfirm,
  /// Destination ISO not in launchedDestinations — keep account or email notify.
  destinationSoftGate,
  destinationNotifyEmail,
  corridor,
  /// Pause after a structured tap that conflicts with GPS / earlier answers.
  clarifyProfile,
  household,
  futureFamily,
  firstName,
  lastName,
  email,
  /// Read-back of name + email before the irreversible password step.
  confirmDetails,
  password,
  /// Email already registered; user retries password or switches email.
  existingAccount,
  /// Returning user on a remembered device: email known, password asked.
  signIn,
  /// Returning user signing in with a different email than the remembered one.
  signInEmail,
  awaitOtp,
  blocked,
}

class _ChatTurn {
  const _ChatTurn({
    required this.fromAi,
    required this.text,
    this.imageAsset,
    this.links = const [],
    this.phase = _RevealPhase.text,
  });

  final bool fromAi;
  final String text;
  final String? imageAsset;
  final List<GudGideRegistryLink> links;
  final _RevealPhase phase;

  _ChatTurn copyWith({_RevealPhase? phase}) {
    return _ChatTurn(
      fromAi: fromAi,
      text: text,
      imageAsset: imageAsset,
      links: links,
      phase: phase ?? this.phase,
    );
  }
}

class _WelcomeBeat {
  const _WelcomeBeat({
    required this.text,
    this.imageAsset,
    this.links = const [],
  });

  final String text;
  final String? imageAsset;
  final List<GudGideRegistryLink> links;
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.session,
    required this.themeController,
    this.locationGate,
    this.vpnRiskClient,
    this.accountAuth,
    this.ragClient,
    this.startInSignIn = false,
  });

  final SessionState session;
  final ThemeController themeController;
  final LocationGateClient? locationGate;
  final VpnRiskClient? vpnRiskClient;
  final AccountAuthClient? accountAuth;

  /// Injected in widget tests so the guide can be scripted.
  final RagClient? ragClient;

  /// True when the welcome's Log in button was tapped: skip the welcome and
  /// ask for the sign-in email.
  final bool startInSignIn;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  /// Access gate + structured profile + pathway + readiness/pin/household + handoff.
  static const _intakeSteps = 6;
  static const _welcomeBeats = <_WelcomeBeat>[
    _WelcomeBeat(
      text:
          'Hey — welcome to gudgide. I’m your AI guide for travel and life abroad.',
    ),
    _WelcomeBeat(
      text:
          'You’re not doing this alone. Your gudgide community stays with you — clear next steps, real advice, and support that helps you succeed.',
      imageAsset: 'assets/onboarding/welcome_journey_sunset.jpg',
    ),
    _WelcomeBeat(
      text:
          'Join the community. Chat with people on the same path and pick up free tips that save you time and stress.',
      imageAsset: 'assets/onboarding/welcome_community_chat.jpg',
    ),
    _WelcomeBeat(
      text:
          'Discover places that feel like home — stores, places of worship, and relevant activities relating to your community.',
      imageAsset: 'assets/onboarding/welcome_discover_services.jpg',
    ),
    _WelcomeBeat(
      text:
          'Follow a clear step-by-step Journey — from planning your move to settling in and thriving abroad.',
      imageAsset: 'assets/onboarding/welcome_journey_steps.jpg',
    ),
  ];

  /// -1 = AI welcome sequence; 0..3 = access gate → pathway → readiness → handoff.
  int step = -1;
  Corridor corridor = Corridor.nigeria;
  MigrationPathway? pathway;
  String? readiness;
  String? journeyEntryStageId;
  bool _selectingJourneyPin = false;
  /// British / dual nationals: primary then secondary life-help focus.
  bool _selectingCitizenHelpPrimary = false;
  bool _selectingCitizenHelpSecondary = false;
  final scrollController = ScrollController();
  final messages = <_ChatTurn>[];
  bool welcomeBusy = true;
  bool _welcomeDone = false;
  int _welcomeIndex = 0;
  /// Index in [messages] for the beat currently revealing (phase updates).
  int _revealingMessageIndex = -1;
  Timer? _welcomeTimer;
  _AccessGateStage _gateStage = _AccessGateStage.location;

  /// True once the member agreed to the current notice version on this device.
  bool _aiConsentOnFile = false;
  bool _consentBusy = false;
  bool _locationBusy = false;
  /// Why location last failed — drives “Open location settings” + copy.
  LocationAccessBlock? _locationBlock;
  bool _accountBusy = false;
  /// Bumped on each composer submit and on early unlock after Auth failure so
  /// a stale `finally` cannot clear busy for a newer in-flight attempt.
  int _composerSubmitGen = 0;
  /// Remounts the account TextField. Flutter web and iOS can keep a caret on
  /// an obscure input that no longer accepts keystrokes after clear/submit or
  /// after switching into a masked password step.
  int _composerFieldEpoch = 0;
  String _firstName = '';
  String _lastName = '';
  final _destinationLaunch = DestinationLaunchService();
  String? _pendingDestinationCode;
  bool _destinationBusy = false;

  /// True once the user said "yes, that's right" to the name + email read-back.
  /// Any later edit resets it so the password is never set on unchecked details.
  bool _detailsConfirmed = false;

  /// True when the visitor chose Login (launch or in-chat) rather than sign-up.
  /// Why: AI consent refusal must not block sign-in the way it blocks registration.
  bool _loginPath = false;

  /// Login → “I’m new” finished the access gate and should open account create
  /// next (names/email), not nationality intake. Full welcome sign-up still
  /// runs structured profile before account.
  bool _accountAfterAccessGate = false;

  /// True after Firebase Auth holds the account (register or sign-in).
  bool _accountCreated = false;

  /// True when awaitOtp is a login email confirmation (not registration verify).
  bool _awaitingLoginOtp = false;

  /// Password / existing-account stages are secret inputs; this switches the
  /// composer to plain chat so the user can ask for a change.
  bool _chatMode = false;

  /// Reveals the typed password on secret stages so symbols can be checked.
  bool _showSecret = false;

  /// Non-secret device hint (email + first name) written after a sign-in or
  /// sign-up on this device; sign-out keeps it so the user can sign back in.
  final RememberedAccountStore _remembered = RememberedAccountStore();

  static const _rememberedLookupLimit = Duration(seconds: 2);

  /// Longest the guide may take to narrate a sign-in / reset outcome.
  static const _authNarrationLimit = Duration(seconds: 6);

  /// Set while the returning-user fast path is active. Why: such an account
  /// already passed the access gate and intake when it was created, so the
  /// location / 18+ / VPN / intake steps are not repeated.
  RememberedAccount? _returning;

  /// Email a reset link was last sent to; switches the button to "send again".
  String? _resetRequestedFor;

  /// Text of a turn the guide could not process; drives the Retry button.
  String? _failedGuideText;
  OnboardingConflict? _activeConflict;
  _AccessGateStage? _clarifyReturnStage;
  String? _pendingClarifyValue;
  final Set<String> _selectedNationalities = {};
  final Set<String> _selectedTravelPassports = {};
  // Why / DO NOT REGRESS: soft-mask on phones (native + mobile web) so the OS
  // never gets a password InputType that hides the symbols pane. Never switch
  // this back to platform obscureText on phones — see
  // preferSoftPasswordObscure() and .cursor/rules/gudgide-password-keyboard.mdc.
  final _composer = ObscuringTextController();
  final _composerFocus = FocusNode(debugLabel: 'onboardingComposer');
  LocationFix? _locationFix;
  late final LocationGateClient _locationGate =
      widget.locationGate ?? GeolocatorLocationGate();
  late final VpnRiskClient _vpnRisk =
      widget.vpnRiskClient ?? CallableVpnRiskClient();
  late final AccountAuthClient _auth =
      widget.accountAuth ?? AuthService();
  late final RagClient _rag = widget.ragClient ?? RagClient();
  bool _vpnCheckBusy = false;

  static const _accessGatePrompt =
      'Quick check before we start. We’ll ask to use your location to suggest Nigeria or UK guidance (you can choose your country yourself). The same permission can later help Discover show amenities near you and fill your address with Find me. Then a yes that you’re 18+, and a yes that you’re not on a VPN. Then we’ll ask you to declare your passport nationality and where you live.';

  bool get _needsAccountComposer =>
      _gateStage == _AccessGateStage.firstName ||
      _gateStage == _AccessGateStage.lastName ||
      _gateStage == _AccessGateStage.email ||
      _gateStage == _AccessGateStage.destinationNotifyEmail ||
      _gateStage == _AccessGateStage.confirmDetails ||
      _gateStage == _AccessGateStage.password ||
      _gateStage == _AccessGateStage.existingAccount ||
      _gateStage == _AccessGateStage.signIn ||
      _gateStage == _AccessGateStage.signInEmail ||
      _gateStage == _AccessGateStage.awaitOtp;

  /// Stages whose input is an email or a secret: no autocorrect/suggestions.
  bool get _isCredentialStage =>
      _gateStage == _AccessGateStage.email ||
      _gateStage == _AccessGateStage.destinationNotifyEmail ||
      _gateStage == _AccessGateStage.password ||
      _gateStage == _AccessGateStage.existingAccount ||
      _gateStage == _AccessGateStage.signIn ||
      _gateStage == _AccessGateStage.signInEmail;

  /// Password entry steps. `existingAccount` is the retry after a wrong
  /// password; it also accepts a different email, so it shares the plain text
  /// keyboard (an email keyboard hides most symbols) and the Show/Hide toggle.
  bool get _isSecretStage => _stageIsSecret(_gateStage);

  static bool _stageIsSecret(_AccessGateStage stage) =>
      stage == _AccessGateStage.password ||
      stage == _AccessGateStage.signIn ||
      stage == _AccessGateStage.existingAccount;

  /// Soft keyboard for the account composer.
  ///
  /// Why / DO NOT REGRESS: never [TextInputType.name]. On iOS that maps to
  /// `UIKeyboardTypeNamePhonePad` (dialer with letters under digits). Build 85
  /// still showed that pad on the email step because name→email changed
  /// `keyboardType` without remounting. Prefer [TextInputType.text] for names
  /// and [TextInputType.emailAddress] for email; password steps stay text +
  /// soft-obscure (see `.cursor/rules/gudgide-password-keyboard.mdc`).
  TextInputType _composerKeyboardType({
    _AccessGateStage? stage,
    bool? chatMode,
  }) {
    final s = stage ?? _gateStage;
    final chat = chatMode ?? _chatMode;
    if (chat || _stageIsSecret(s) || s == _AccessGateStage.awaitOtp) {
      return TextInputType.text;
    }
    if (s == _AccessGateStage.email ||
        s == _AccessGateStage.signInEmail ||
        s == _AccessGateStage.destinationNotifyEmail) {
      return TextInputType.emailAddress;
    }
    return TextInputType.text;
  }

  /// Assign [_gateStage]. Remount the composer when the soft-keyboard family
  /// changes (or when entering a password step) so iOS cannot keep
  /// NamePhonePad / email layouts stuck across steps. Call only from `setState`.
  void _applyGateStage(_AccessGateStage next) {
    // Why: callers usually clear chatMode in the same setState after this;
    // compare the stage's intended keyboard, not a stale chat overlay.
    final prevKeyboard = _composerKeyboardType(chatMode: false);
    final nextKeyboard =
        _composerKeyboardType(stage: next, chatMode: false);
    final enteringSecret =
        _stageIsSecret(next) && !_stageIsSecret(_gateStage);
    final keyboardChanged = prevKeyboard != nextKeyboard;
    _gateStage = next;
    if (enteringSecret) {
      _showSecret = false;
    }
    if (enteringSecret || keyboardChanged) {
      _composerFieldEpoch++;
    }
  }

  void _focusComposerAfterFrame() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _composerFocus.requestFocus();
    });
  }

  bool get _needsClarifyComposer =>
      _gateStage == _AccessGateStage.clarifyProfile;

  bool get _needsComposer => _needsAccountComposer || _needsClarifyComposer;

  String? get _gpsIso =>
      OnboardingConflicts.isoFromCorridor(_locationFix?.inferredCorridor);

  List<String> get readinessOptions => GuideOptions.readinessFor(
        pathway,
        destinationCountry: widget.session.destinationCountry,
      );

  bool get _destinationIsNg =>
      isNgDestination(widget.session.destinationCountry);

  /// Citizen/returnee help when destination matches a held citizenship.
  bool get _needsCitizenHelp => _destinationIsNg
      ? widget.session.holdsNigerianCitizenship
      : widget.session.holdsBritishCitizenship;

  String get _citizenHelpPrimaryPrompt => _destinationIsNg
      ? 'Holding Nigerian citizenship (or dual nationality) doesn’t mean you’re sorted — '
          'you might still need a job, a home, or help settling in Nigeria. '
          'What do you most need help with first?'
      : 'Holding British citizenship (or dual nationality) doesn’t mean you’re sorted — '
          'you might still need a job, a home, or help settling. What do you most need help with first?';

  static const _citizenHelpSecondaryPrompt =
      'Got it. Is there a second priority we should keep in mind, or is that your main focus for now?';

  bool get _inWelcome => step < 0;

  int get _displayStepNumber =>
      _inWelcome ? (_welcomeIndex + 1) : (step + 1);

  int get _displayStepTotal =>
      _inWelcome ? _welcomeBeats.length : _intakeSteps;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _welcomeDone || !_inWelcome) return;
      _beginOnboarding();
    });
  }

  /// A remembered account skips the welcome sequence and goes straight to
  /// sign-in; anyone else gets the normal welcome.
  Future<void> _beginOnboarding() async {
    // Why: remount while Email OTP is pending (shell flash race) must reopen
    // the code composer — never remembered sign-in or “what email?”.
    if (widget.session.loginOtpPending) {
      await _resumePendingLoginOtpHold();
      return;
    }
    // Why: cold start with Auth still signed in but onboardingComplete false
    // (Cynthia-class) — resume location / 18+ / VPN instead of the welcome.
    if ((widget.session.profile.uid ?? '').isNotEmpty &&
        !widget.session.onboardingComplete) {
      setState(() {
        _welcomeDone = true;
        welcomeBusy = false;
        _accountCreated = true;
        _aiConsentOnFile = true;
      });
      _resumeAfterAuth(
        lead: 'Welcome back — let’s finish the quick safety check so you can '
            'start exploring.',
      );
      return;
    }
    if (widget.startInSignIn) {
      _beginSignInFromLaunch();
      return;
    }
    // Why: a slow or stuck storage read must never leave the user on a blank
    // screen — past the limit they simply get the normal welcome.
    final remembered = await _remembered
        .load()
        .timeout(_rememberedLookupLimit, onTimeout: () => null);
    if (!mounted || _welcomeDone || !_inWelcome) return;
    final consentOnFile = await _rag
        .aiConsentGranted()
        .timeout(_rememberedLookupLimit, onTimeout: () => false);
    if (!mounted || _welcomeDone || !_inWelcome) return;
    _aiConsentOnFile = consentOnFile;
    if (remembered == null) {
      _scheduleWelcomeBeat(0);
      return;
    }
    _enterSignIn(remembered);
  }

  /// Resume the login Email OTP composer after an AppShell remount.
  ///
  /// Why: if complete flipped true before loginOtpPending for even one frame,
  /// onboarding was unmounted; remount must not restart at email collection.
  Future<void> _resumePendingLoginOtpHold() async {
    if (!mounted || !widget.session.loginOtpPending) return;
    final email = widget.session.profile.email.trim();
    setState(() {
      _welcomeDone = true;
      welcomeBusy = false;
      _accountCreated = true;
      _awaitingLoginOtp = true;
      _chatMode = false;
      _loginPath = true;
      _gateStage = _AccessGateStage.awaitOtp;
    });
    _unlockAccountComposer();
    final preAuthPending =
        (widget.session.pendingLoginOtpPassword ?? '').isNotEmpty;
    String? debugCode;
    try {
      debugCode = preAuthPending
          ? widget.session.pendingDebugOtp
          : await _auth.sendLoginOtp(widget.session);
    } catch (e, st) {
      debugPrint('resume_login_otp_send_failed: $e\n$st');
    }
    if (!mounted) return;
    final base = email.isEmpty
        ? 'Welcome back — password accepted. Enter the confirmation number '
            'from your email to finish signing in.'
        : 'Welcome back — password accepted. We emailed a sign-in confirmation '
            'number to $email. Type or paste it here to finish signing in.';
    _pushAi(
      debugCode == null ? base : '$base (Dev preview code: $debugCode)',
    );
  }

  /// Log in tapped on the welcome: no welcome beats, no sign-up steps.
  ///
  /// Why: launch Login used to skip AI consent entirely. Ask first when nothing
  /// is on file; a refusal still continues to sign-in (AI stays off in-app).
  Future<void> _beginSignInFromLaunch() async {
    if (!mounted || _welcomeDone) return;
    final consentOnFile = await _rag
        .aiConsentGranted()
        .timeout(_rememberedLookupLimit, onTimeout: () => false);
    if (!mounted || _welcomeDone) return;
    _aiConsentOnFile = consentOnFile;
    _loginPath = true;
    setState(() {
      _welcomeDone = true;
      welcomeBusy = false;
      step = 0;
      _applyGateStage(
        consentOnFile
            ? _AccessGateStage.signInEmail
            : _AccessGateStage.aiConsent,
      );
    });
    if (consentOnFile) {
      _focusComposerAfterFrame();
      _pushAi(
        'Of course. What email do you sign in with? I’ll ask for your password next.',
      );
    } else {
      _pushAi(AiConsentCopy.onboardingPrompt);
    }
  }

  void _enterSignIn(RememberedAccount account) {
    widget.session.patchProfile((p) => p.copyWith(email: account.email));
    setState(() {
      _returning = account;
      _welcomeDone = true;
      welcomeBusy = false;
      step = 0;
      _applyGateStage(
        _aiConsentOnFile ? _AccessGateStage.signIn : _AccessGateStage.aiConsent,
      );
    });
    if (_aiConsentOnFile) _focusComposerAfterFrame();
    final greeting = account.firstName.isEmpty
        ? 'Welcome back.'
        : 'Welcome back, ${account.firstName}.';
    _pushAi(
      _aiConsentOnFile
          ? '$greeting ${_signInPrompt(account)}'
          : '$greeting ${AiConsentCopy.onboardingPrompt}',
    );
  }

  String _signInPrompt(RememberedAccount account) =>
      'Enter your password to sign in as ${account.email}.';

  /// Agree / Don't agree buttons on the permission step.
  ///
  /// Why: a returning member or launch-Login visitor can sign in without the
  /// guide, so a refusal lets them on; a new member's registration is chat with
  /// the guide, so a refusal keeps the choice open instead of a dead end.
  Future<void> _answerAiConsent({required bool granted}) async {
    if (_gateStage != _AccessGateStage.aiConsent || _consentBusy) return;
    setState(() => _consentBusy = true);
    _pushUser(granted ? 'I agree' : 'I don’t agree');
    try {
      await _rag.setAiConsent(granted: granted);
    } catch (e, st) {
      debugPrint('AI consent save failed: $e\n$st');
      if (!mounted) return;
      _pushAi('I couldn’t save your choice just now. Please try again.');
      setState(() => _consentBusy = false);
      return;
    }
    if (!mounted) return;
    final returning = _returning;
    final loginPath = _loginPath || returning != null;
    if (!granted && !loginPath) {
      _pushAi(AiConsentCopy.onboardingDeclined);
      setState(() => _consentBusy = false);
      return;
    }
    setState(() {
      _consentBusy = false;
      _aiConsentOnFile = granted;
      if (returning != null) {
        _applyGateStage(_AccessGateStage.signIn);
      } else if (loginPath) {
        _applyGateStage(_AccessGateStage.signInEmail);
      } else {
        _applyGateStage(_AccessGateStage.location);
      }
    });
    if (loginPath) _focusComposerAfterFrame();
    final lead = granted
        ? 'Thank you, I am on now.'
        : 'No problem, the companion AI stays off.';
    final nextPrompt = returning != null
        ? _signInPrompt(returning)
        : loginPath
            ? 'What email do you sign in with? I’ll ask for your password next.'
            : _accessGatePrompt;
    _pushAi('$lead $nextPrompt');
  }

  /// "Not you?" — forget this device, wipe the transcript (it shows someone's
  /// name and email) and run the normal onboarding for a new person/account.
  Future<void> _startFresh() async {
    if (_accountBusy) return;
    setState(() => _accountBusy = true);
    try {
      await _remembered.forget();
    } catch (e, st) {
      // Why: never claim the device is cleared when it is not.
      debugPrint('Forget remembered account failed: $e\n$st');
      if (mounted) {
        _pushAi('I couldn’t clear this device just now. Please try again.');
        setState(() => _accountBusy = false);
      }
      return;
    }
    if (!mounted) return;
    widget.session.patchProfile((p) => p.copyWith(email: ''));
    _composer.clear();
    setState(() {
      _returning = null;
      _resetRequestedFor = null;
      _chatMode = false;
      _failedGuideText = null;
      _accountBusy = false;
      messages.clear();
      _gateStage = _AccessGateStage.location;
      step = -1;
      _welcomeDone = false;
      welcomeBusy = true;
      _welcomeIndex = 0;
      _revealingMessageIndex = -1;
    });
    _scheduleWelcomeBeat(0);
  }

  @override
  void dispose() {
    _welcomeTimer?.cancel();
    _composerFocus.dispose();
    _composer.dispose();
    scrollController.dispose();
    super.dispose();
  }

  bool get _reduceMotion =>
      !mounted || MediaQuery.disableAnimationsOf(context);

  Duration _d(int ms) =>
      _reduceMotion ? Duration.zero : Duration(milliseconds: ms);

  int _wordCount(String text) => text
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .length;

  /// Typing indicator: long enough to feel human, not a flash.
  Duration _typingDuration(String text) {
    final words = _wordCount(text);
    return _d((1100 + words * 55).clamp(1400, 2800));
  }

  /// Hold after text appears so the user can finish reading.
  Duration _readDwell(String text, {required bool hasImage}) {
    final words = _wordCount(text);
    // ~280ms/word ≈ human chat reading; extra beat when a photo is shown.
    final ms = 2000 + words * 280 + (hasImage ? 1400 : 0);
    return _d(ms.clamp(3200, 10000));
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!scrollController.hasClients) return;
      final target = scrollController.position.maxScrollExtent;
      // Why: web CanvasKit + many decoded welcome images — jump avoids an
      // extra animation frame storm right after gate taps.
      if (kIsWeb || _reduceMotion) {
        scrollController.jumpTo(target);
        return;
      }
      scrollController.animateTo(
        target,
        duration: _d(280),
        curve: Curves.easeOut,
      );
    });
  }

  void _reactToCommunication(String text) {
    BotPresence.maybeOf(context)?.setMoodFromText(text);
  }

  void _pushUser(String text) {
    _reactToCommunication(text);
    setState(() {
      messages.add(_ChatTurn(fromAi: false, text: text));
    });
    _scrollToEnd();
  }

  void _pushAi(String text) {
    _reactToCommunication(text);
    setState(() {
      messages.add(_ChatTurn(fromAi: true, text: text));
    });
    _scrollToEnd();
  }

  String _onboardingBlockerMessage(OnboardingBlocker blocker) {
    return switch (blocker) {
      OnboardingBlocker.location =>
        'Almost there. Share your location or choose your country below.',
      OnboardingBlocker.legalAge =>
        'Almost there. Confirm you are 18 or older below.',
      OnboardingBlocker.vpnCheck =>
        'We could not finish the network check. Turn off any VPN, proxy or private relay, then confirm below.',
      OnboardingBlocker.emailVerification =>
        'Almost there. Enter the code we emailed you to confirm your email.',
    };
  }

  /// First open access-gate stage, or null when location / 18+ / VPN are done.
  _AccessGateStage? get _pendingAccessGateStage {
    if (!widget.session.locationGranted) return _AccessGateStage.location;
    if (!widget.session.legalAgeConfirmed) return _AccessGateStage.age;
    if (!widget.session.vpnAttestedClear || widget.session.vpnLocked) {
      return _AccessGateStage.vpn;
    }
    return null;
  }

  /// Opens the matching gate controls (step 0) so the user is not stuck on a
  /// Start exploring message with no way to finish the missing step.
  void _enterAccessGateStage(_AccessGateStage stage, {required String lead}) {
    setState(() {
      step = 0;
      _applyGateStage(stage);
      _chatMode = false;
    });
    final prompt = switch (stage) {
      _AccessGateStage.location => _accessGatePrompt,
      _AccessGateStage.age =>
        'Confirm you’re 18 or older. We can’t continue without that.',
      _AccessGateStage.vpn => widget.session.vpnLocked
          ? 'We spotted a VPN — turn it off, then confirm below.'
          : 'Confirm you’re not on a VPN so we can trust your connection.',
      _ => _accessGatePrompt,
    };
    final text = lead.trim().isEmpty ? prompt : '$lead $prompt';
    _pushAi(text);
  }

  /// Pull pathway / readiness / corridor saved on the profile during a prior
  /// stuck attempt so login can continue instead of starting intake over.
  void _hydrateIntakeFromSession() {
    pathway ??= widget.session.pathway;
    readiness ??= widget.session.readinessStage;
    corridor = widget.session.corridor;
    if (widget.session.journeyEntryStageId != null) {
      journeyEntryStageId ??= widget.session.journeyEntryStageId;
    }
  }

  /// Persist location / 18+ / VPN so the next login resumes the same progress.
  Future<void> _persistAccessGateProgress() async {
    final auth = _auth;
    if (auth is! AuthService) return;
    if ((widget.session.profile.uid ?? '').isEmpty) return;
    try {
      // Why: lean flags only — full persistProfile could wipe unhydrated guide
      // fields or fail on locked identity stamps mid-registration.
      await auth.persistAccessGateFlags(widget.session);
    } catch (e, st) {
      debugPrint('persist_access_gate_failed: $e\n$st');
    }
  }

  /// After sign-in or email confirm: finish the access gate before handoff.
  ///
  /// Why: login and login→register used to jump straight to Start exploring
  /// while location / 18+ / VPN were still open, which trapped people in a
  /// “finish the location step” loop with no gate buttons on screen.
  void _resumeAfterAuth({required String lead}) {
    if (!SessionState.shouldResumeGuideIntake(
      onboardingComplete: widget.session.onboardingComplete,
      loginOtpPending: widget.session.loginOtpPending,
    )) {
      return;
    }
    _hydrateIntakeFromSession();
    final gate = _pendingAccessGateStage;
    if (gate != null) {
      final resumeLead = lead.trim().isEmpty
          ? 'Welcome back — let’s finish the quick safety check before you explore.'
          : lead;
      _enterAccessGateStage(gate, lead: resumeLead);
      return;
    }
    _continueAfterAccessGate(lead: lead);
  }

  /// Next step once location / 18+ / VPN are satisfied.
  void _continueAfterAccessGate({String? lead}) {
    if (!SessionState.shouldResumeGuideIntake(
      onboardingComplete: widget.session.onboardingComplete,
      loginOtpPending: widget.session.loginOtpPending,
    )) {
      return;
    }

    final prefix = (lead ?? '').trim();

    void say(String body) {
      _pushAi(prefix.isEmpty ? body : '$prefix $body');
    }

    // Why: Login → I’m new only owed the compliance gate before collecting
    // name/email; nationality intake still runs after OTP via _resumeAfterAuth.
    if (_accountAfterAccessGate && !_accountCreated) {
      _accountAfterAccessGate = false;
      _continueToAccount(
        prefix.isEmpty ? 'Thanks.' : prefix,
      );
      return;
    }

    final needsNationalities = widget.session.nationalities.isEmpty;
    final needsTravelPassport = widget.session.travelPassports.isEmpty;
    if (needsNationalities || needsTravelPassport) {
      setState(() {
        step = 0;
        _selectedNationalities
          ..clear()
          ..addAll(widget.session.nationalities);
        _selectedTravelPassports
          ..clear()
          ..addAll(widget.session.travelPassports);
        _gateStage = needsNationalities
            ? _AccessGateStage.nationalities
            : _AccessGateStage.travelPassport;
      });
      say(
        needsNationalities
            ? 'Got it. What nationalities do you currently hold? '
                'Select all that apply — dual citizens included.'
            : 'Thanks. Which passports will you use to travel for this journey? '
                'Select all that apply.',
      );
      return;
    }

    if (widget.session.currentResidenceCountry == null ||
        widget.session.currentResidenceCountry!.trim().isEmpty) {
      setState(() {
        step = 0;
        _gateStage = _AccessGateStage.currentResidence;
      });
      say('Which country are you currently living in?');
      return;
    }

    if (widget.session.destinationCountry == null ||
        widget.session.destinationCountry!.trim().isEmpty) {
      setState(() {
        step = 0;
        _gateStage = _AccessGateStage.destinationConfirm;
      });
      say('Where are you heading — Nigeria or the United Kingdom?');
      return;
    }

    if (!widget.session.profile.emailVerified) {
      setState(() {
        step = 0;
        _accountCreated = true;
        _chatMode = false;
        _gateStage = _AccessGateStage.awaitOtp;
      });
      say(
        'Next, enter the confirmation number from your email so we can verify '
        'this account.',
      );
      unawaited(() async {
        try {
          final debugCode = await _auth.sendRegistrationOtp(widget.session);
          if (!mounted || debugCode == null) return;
          _pushAi('(Dev preview code: $debugCode)');
        } catch (e, st) {
          debugPrint('resume_otp_send_failed: $e\n$st');
        }
      }());
      return;
    }

    final localPathway = pathway ?? widget.session.pathway;
    final localReadiness = readiness ?? widget.session.readinessStage;
    if (localPathway != null) pathway = localPathway;
    if (localReadiness != null) readiness = localReadiness;

    if (pathway != null && readiness != null) {
      final pin = (journeyEntryStageId ?? widget.session.journeyEntryStageId)
          ?.trim();
      // Why: skipping the pin left entry null → seed stage-1, but resume paths
      // that already had a stale later pin could mark Stage 1 as jumped ahead
      // without the member seeing the pin UI on this run.
      if (pin == null || pin.isEmpty) {
        setState(() {
          step = 2;
          _selectingJourneyPin = true;
          _gateStage = _AccessGateStage.corridor;
        });
        say(
          corridor == Corridor.uk
              ? 'Where are you in your Journey right now? Start at Stage 1 unless you are already further along — if you jump ahead we will mark earlier stages as ones you skipped.'
              : 'Where are you in your Journey right now? Start at Stage 1 or jump to the stage that matches your progress.',
        );
        return;
      }
      _enterHandoff(lead: prefix);
      return;
    }

    setState(() {
      step = pathway == null ? 1 : 2;
      _gateStage = _AccessGateStage.corridor;
    });
    say(_aiPromptForStep);
  }

  /// Final “Start exploring” step once intake + email are ready.
  void _enterHandoff({String? lead}) {
    setState(() {
      step = 3;
      _gateStage = _AccessGateStage.corridor;
    });
    final handoff = _aiPromptForStep;
    final prefix = (lead ?? '').trim();
    _pushAi(prefix.isEmpty ? handoff : '$prefix $handoff');
  }

  /// Show the missing step’s controls without another AI prompt (message already
  /// posted by the Start exploring handler).
  void _recoverFromOnboardingBlocker(OnboardingBlocker blocker) {
    final stage = switch (blocker) {
      OnboardingBlocker.location => _AccessGateStage.location,
      OnboardingBlocker.legalAge => _AccessGateStage.age,
      OnboardingBlocker.vpnCheck => _AccessGateStage.vpn,
      OnboardingBlocker.emailVerification => _AccessGateStage.awaitOtp,
    };
    setState(() {
      step = 0;
      _applyGateStage(stage);
      _chatMode = false;
    });
  }

  void _after(Duration delay, VoidCallback action) {
    _welcomeTimer?.cancel();
    if (_welcomeDone || !mounted) return;
    if (delay == Duration.zero) {
      action();
      return;
    }
    _welcomeTimer = Timer(delay, () {
      if (!mounted || _welcomeDone) return;
      action();
    });
  }

  void _setRevealPhase(_RevealPhase phase) {
    final i = _revealingMessageIndex;
    if (i < 0 || i >= messages.length) return;
    setState(() {
      messages[i] = messages[i].copyWith(phase: phase);
    });
    _scrollToEnd();
  }

  void _scheduleWelcomeBeat(int index) {
    if (!mounted || _welcomeDone) return;
    if (index >= _welcomeBeats.length) {
      _finishWelcome();
      return;
    }

    final beat = _welcomeBeats[index];
    _reactToCommunication(beat.text);
    setState(() {
      welcomeBusy = true;
      _welcomeIndex = index;
      messages.add(
        _ChatTurn(
          fromAi: true,
          text: beat.text,
          imageAsset: beat.imageAsset,
          links: beat.links,
          // Why: typing first; image shares then caption under the photo.
          phase: _reduceMotion ? _RevealPhase.text : _RevealPhase.typing,
        ),
      );
      _revealingMessageIndex = messages.length - 1;
    });
    _scrollToEnd();

    if (_reduceMotion) {
      _after(Duration.zero, () => _scheduleWelcomeBeat(index + 1));
      return;
    }

    _after(_typingDuration(beat.text), () {
      if (beat.imageAsset != null) {
        // Why: show the photo first, then caption, then give reading time.
        _setRevealPhase(_RevealPhase.image);
        _after(_d(1100), () {
          _setRevealPhase(_RevealPhase.text);
          _after(
            _readDwell(beat.text, hasImage: true),
            () => _scheduleWelcomeBeat(index + 1),
          );
        });
      } else {
        _setRevealPhase(_RevealPhase.text);
        _after(
          _readDwell(beat.text, hasImage: false),
          () => _scheduleWelcomeBeat(index + 1),
        );
      }
    });
  }

  void _finishWelcome() {
    _welcomeTimer?.cancel();
    if (!mounted || _welcomeDone) return;
    setState(() {
      _welcomeDone = true;
      welcomeBusy = false;
      step = 0;
      _gateStage = _aiConsentOnFile
          ? _AccessGateStage.location
          : _AccessGateStage.aiConsent;
      final nextPrompt =
          _aiConsentOnFile ? _accessGatePrompt : AiConsentCopy.onboardingPrompt;
      if (messages.isEmpty || messages.last.text != nextPrompt) {
        messages.add(
          _ChatTurn(
            fromAi: true,
            text: nextPrompt,
            phase: _RevealPhase.text,
          ),
        );
      }
    });
    _scrollToEnd();
  }

  String get _aiPromptForStep => switch (step) {
        1 => _destinationIsNg
            ? (widget.session.holdsNigerianCitizenship
                ? 'Nice. You hold Nigerian citizenship — returning or relocating home is often the fit, but pick another route if that still applies. Either way, we’ll ask what you need help with next.'
                : 'Nice. I’m your gudgide AI companion. Which path into Nigeria are you aiming for?')
            : (widget.session.holdsBritishCitizenship
                ? 'Nice. You hold British citizenship — citizen relocation is often the fit, but pick a visa route if that still applies. Either way, we’ll ask what you need help with next.'
                : 'Nice. I’m your gudgide AI companion. Which UK path are you aiming for?'),
        2 => _selectingCitizenHelpPrimary
            ? _citizenHelpPrimaryPrompt
            : _selectingCitizenHelpSecondary
                ? _citizenHelpSecondaryPrompt
                : pathway == MigrationPathway.students
                    ? 'Where are you in your student journey right now?'
                    : pathway == MigrationPathway.workers
                        ? 'Where are you in your work journey right now?'
                        : pathway == MigrationPathway.britishCitizen ||
                                pathway == MigrationPathway.nigerianCitizen
                            ? 'Where are you in this move right now?'
                            : 'What’s your main next step?',
        3 =>
          'You’re ready. Finish phone and address on Profile to unlock Private AI. '
              'Government ID is only needed when you join community chat with other people — then explore Journey and Discover.',
        _ => _accessGatePrompt,
      };

  String _locationBlockMessage(LocationAccessBlock block) {
    switch (block) {
      case LocationAccessBlock.servicesDisabled:
        return 'Location Services is off on this device. You can turn it on in Settings and try again, or choose your country below.';
      case LocationAccessBlock.permissionDeniedForever:
        return 'Location access for gudgide is off. You can allow it in Settings → gudgide → Location, or choose your country below.';
      case LocationAccessBlock.permissionDenied:
        return 'No problem. You can tap Share my location to try again, or choose your country below.';
      case LocationAccessBlock.timedOut:
        return 'We couldn’t get a location fix in time. You can try again, or choose your country below.';
      case LocationAccessBlock.unavailable:
        return 'We couldn’t read your location. You can try again, or choose your country below.';
    }
  }

  Future<void> _openLocationSettings() async {
    // Why: keep Settings available even while Share my location is waiting so
    // the user is not stuck if the system sheet never appears.
    if (_gateStage != _AccessGateStage.location) return;
    _pushUser('Open location settings');
    try {
      final opened = await _locationGate.openDeviceLocationSettings(
        block: _locationBlock,
      );
      if (!mounted) return;
      _pushAi(
        opened
            ? 'Opened Settings. For permission: gudgide → Location → While Using. For the master switch: Privacy & Security → Location Services. Then come back and tap Share my location.'
            : 'Open Settings → gudgide → Location (or Privacy & Security → Location Services), allow access, then come back and tap Share my location.',
      );
    } catch (e, st) {
      debugPrint('Open location settings failed: $e\n$st');
      if (!mounted) return;
      _pushAi(
        'We couldn’t open Settings automatically. Open Settings → gudgide → Location manually, then try Share my location again.',
      );
    }
  }

  Future<void> _requestLocation() async {
    if (_locationBusy || _gateStage != _AccessGateStage.location) return;
    setState(() => _locationBusy = true);
    _pushUser('Share my location');
    try {
      final result = await _locationGate.requestLocationDetailed();
      if (!mounted) return;
      if (!result.isSuccess) {
        final block = result.block ?? LocationAccessBlock.unavailable;
        _pushAi(_locationBlockMessage(block));
        setState(() {
          _locationBlock = block;
          _locationBusy = false;
        });
        return;
      }
      final fix = result.fix!;
      widget.session.markLocationGranted();
      unawaited(_persistAccessGateProgress());
      setState(() {
        _locationFix = fix;
        _locationBlock = null;
        corridor = fix.inferredCorridor ?? Corridor.nigeria;
        _gateStage = _AccessGateStage.age;
        _locationBusy = false;
      });
      _pushAi(
        'Got it — you look like you’re in ${fix.regionLabel}. Next: confirm you’re 18 or older. We can’t continue without that.',
      );
    } catch (e, st) {
      debugPrint('Location gate failed: $e\n$st');
      if (!mounted) return;
      _pushAi(_locationBlockMessage(LocationAccessBlock.unavailable));
      setState(() {
        _locationBlock = LocationAccessBlock.unavailable;
        _locationBusy = false;
      });
    }
  }

  /// Why: App Review guideline 5.1.1(iv) — declining location must not block
  /// the app, so people can say where they are instead. The 18+ and VPN steps
  /// still follow; without a GPS fix the VPN check uses the connection alone.
  void _chooseCountryManually(Corridor chosen, String label) {
    if (_locationBusy || _gateStage != _AccessGateStage.location) return;
    widget.session.markLocationGranted();
    unawaited(_persistAccessGateProgress());
    setState(() {
      _locationFix = null;
      _locationBlock = null;
      corridor = chosen;
      _gateStage = _AccessGateStage.age;
    });
    _pushUser(label);
    _pushAi(
      'Thanks — I’ll start with ${chosen == Corridor.uk ? 'the United Kingdom' : 'Nigeria'}. You can change this later. Next: confirm you’re 18 or older. We can’t continue without that.',
    );
  }

  void _confirmLegalAge() {
    // Why: keep Yes available after under-18 so users can correct a mistap.
    if (_gateStage != _AccessGateStage.age &&
        _gateStage != _AccessGateStage.blocked) {
      return;
    }
    widget.session.markLegalAgeConfirmed();
    unawaited(_persistAccessGateProgress());
    final nextPrompt = widget.session.vpnLocked
        ? 'Thanks. We spotted a VPN — turn it off, then confirm below.'
        : 'Thanks. Confirm you’re not on a VPN so we can trust your connection.';
    // Why: one setState for user bubble + stage + AI reply — fewer web rasters
    // than chained _pushUser/_pushAi around the age tap that was blanking Chrome.
    _reactToCommunication(nextPrompt);
    setState(() {
      messages.add(const _ChatTurn(fromAi: false, text: 'Yes — I’m 18 or older'));
      _gateStage = _AccessGateStage.vpn;
      messages.add(_ChatTurn(fromAi: true, text: nextPrompt));
    });
    _scrollToEnd();
  }

  Future<void> _submitAccountComposer() async {
    final text = _composer.text.trim();
    if (text.isEmpty || _accountBusy || !_needsComposer) return;
    final stage = _gateStage;
    // Why: chat mode on a secret stage sends plain text to the guide, so it
    // must be shown (and handled) as chat, never masked as a password.
    final isSecretInput = !_chatMode &&
        (stage == _AccessGateStage.password ||
            stage == _AccessGateStage.signIn ||
            (stage == _AccessGateStage.existingAccount &&
                !_looksLikeEmail(text)));
    final display = isSecretInput ? '••••••••' : text;
    final submitGen = ++_composerSubmitGen;
    _composer.clear();
    // Why: clearing an obscure web input in place can leave a focused caret
    // that ignores keys; remount the field for the empty retry box.
    if (isSecretInput) _composerFieldEpoch++;
    setState(() {
      messages.add(_ChatTurn(fromAi: false, text: display));
      _accountBusy = true;
      _failedGuideText = null;
    });
    _scrollToEnd();

    try {
      // Why: explicit ifs — never fall through stages; every free-text turn
      // either reaches the guide or fails visibly with Retry.
      if (stage == _AccessGateStage.clarifyProfile) {
        await _onClarifyReply(text);
      } else if (stage == _AccessGateStage.destinationNotifyEmail) {
        await _submitDestinationNotifyEmail(text, alreadyBubbled: true);
      } else if (stage == _AccessGateStage.firstName ||
          stage == _AccessGateStage.lastName ||
          stage == _AccessGateStage.email ||
          stage == _AccessGateStage.confirmDetails) {
        await _onGuideTurn(text);
      } else if (stage == _AccessGateStage.password) {
        if (_chatMode) {
          await _onGuideTurn(text);
        } else {
          await _onPassword(text);
        }
      } else if (stage == _AccessGateStage.existingAccount) {
        if (_chatMode) {
          await _onGuideTurn(text);
        } else {
          await _onExistingAccountInput(text);
        }
      } else if (stage == _AccessGateStage.signIn) {
        if (_chatMode) {
          await _onGuideTurn(text);
        } else {
          await _onSignInInput(text);
        }
      } else if (stage == _AccessGateStage.signInEmail) {
        await _onSignInEmailInput(text);
      } else if (stage == _AccessGateStage.awaitOtp) {
        await _onOtp(text);
      }
    } on RagLimitReachedException catch (e) {
      _showGuideLimitReached(e);
    } on RagUnavailableException {
      _showGuideUnavailable(text);
    } catch (e, st) {
      debugPrint('Onboarding turn failed at ${stage.name}: $e\n$st');
      if (mounted) {
        setState(() {
          if (_isSecretStage) _chatMode = true;
        });
        _pushAi(
          'Something went wrong on my side, so I haven’t saved that. '
          '${AuthGuidance.replyToRetryHint}',
        );
      }
    } finally {
      if (mounted && submitGen == _composerSubmitGen) {
        setState(() => _accountBusy = false);
      }
    }
  }

  /// Honest failure: no scripted chat. Nothing was advanced or saved; Retry
  /// replays the same text. On a secret stage, open chat so a typed reply is
  /// not swallowed as another password attempt.
  void _showGuideUnavailable(String text) {
    if (!mounted) return;
    setState(() {
      _failedGuideText = text;
      if (_isSecretStage) _chatMode = true;
    });
    _pushAi(
      'I can’t reach the guide right now, so I haven’t saved that. '
      'Reply here or tap Retry — your message is kept.',
    );
  }

  /// A per-session or per-device limit: retrying cannot help, so say so and
  /// do not offer Retry.
  void _showGuideLimitReached(RagLimitReachedException e) {
    if (!mounted) return;
    setState(() => _failedGuideText = null);
    _pushAi(
      e.userMessage.isNotEmpty
          ? e.userMessage
          : 'You have reached the limit for registration messages from this '
              'device today. Please try again tomorrow, or contact support.',
    );
  }

  Future<void> _retryFailedGuideTurn() async {
    final text = _failedGuideText;
    if (text == null || _accountBusy) return;
    final stage = _gateStage;
    setState(() {
      _accountBusy = true;
      _failedGuideText = null;
    });
    try {
      if (stage == _AccessGateStage.clarifyProfile) {
        await _onClarifyReply(text);
      } else if (stage == _AccessGateStage.awaitOtp) {
        await _onOtp(text);
      } else {
        await _onGuideTurn(text);
      }
    } on RagLimitReachedException catch (e) {
      _showGuideLimitReached(e);
    } on RagUnavailableException {
      if (!mounted) return;
      setState(() {
        _failedGuideText = text;
        if (_isSecretStage) _chatMode = true;
      });
      _pushAi(
        'Still can’t reach the guide — your message is kept. '
        'Reply here or tap Retry again in a moment.',
      );
    } catch (e, st) {
      debugPrint('Onboarding retry failed at ${stage.name}: $e\n$st');
      if (mounted) {
        setState(() {
          if (_isSecretStage) _chatMode = true;
        });
        _pushAi(
          'Something went wrong on my side, so I haven’t saved that. '
          '${AuthGuidance.replyToRetryHint}',
        );
      }
    } finally {
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  List<Map<String, String>> get _onboardingHistory {
    return messages
        .where((m) => m.text.trim().isNotEmpty)
        .toList()
        .reversed
        .take(10)
        .toList()
        .reversed
        .map(
          (m) => <String, String>{
            'role': m.fromAi ? 'model' : 'user',
            'text': m.text,
          },
        )
        .toList();
  }

  Future<RagReply> _askOnboarding(
    String message,
    String stage, {
    Map<String, String>? authEvent,
  }) {
    return _rag.ask(
      message,
      context: RagAskContext(
        surface: 'onboarding',
        stage: stage,
        corridor: widget.session.corridor == Corridor.uk ? 'UK' : 'NG',
        pathway: pathway?.name ?? widget.session.pathway?.name,
        readinessStage: readiness ?? widget.session.readinessStage,
        journeyEntryStageId:
            journeyEntryStageId ?? widget.session.journeyEntryStageId,
        passportNationality: widget.session.travelPassportNationality,
        nationalities: widget.session.nationalities,
        travelPassportNationality: widget.session.travelPassportNationality,
        travelPassportNationalities: widget.session.travelPassports,
        currentResidenceCountry: widget.session.currentResidenceCountry,
        destinationCountry: widget.session.destinationCountry,
        householdStatus: widget.session.householdStatus?.name,
        futureFamilySponsorship:
            widget.session.futureFamilySponsorship?.name,
        locationContextNote: widget.session.locationContextNote,
        history: _onboardingHistory,
        authEvent: authEvent,
        onboardingState: _snapshot().toMap(),
      ),
    );
  }

  OnboardingSnapshot _snapshot() {
    return OnboardingSnapshot(
      stage: _gateStage.name,
      firstName: _firstName,
      lastName: _lastName,
      email: widget.session.profile.email.trim(),
      accountCreated: _accountCreated,
      emailVerified: widget.session.profile.emailVerified,
      detailsConfirmed: _detailsConfirmed,
    );
  }

  Future<void> _beginClarify(OnboardingConflict conflict) async {
    setState(() {
      _activeConflict = conflict;
      _gateStage = _AccessGateStage.clarifyProfile;
    });
    final promptMessage =
        'PROFILE CONFLICT JSON:\n${conflict.summary}\n'
        'Field=${conflict.field}; chosen=${conflict.chosenValue}; '
        'gps=${_gpsIso ?? "unknown"}; vpnAttested=${widget.session.vpnAttestedClear}. '
        'Ask one short clarifying question now.';
    setState(() => _accountBusy = true);
    try {
      final reply = await _askOnboarding(promptMessage, 'clarifyProfile');
      if (!mounted) return;
      final text = reply.text.trim();
      _pushAi(
        text.isNotEmpty
            ? text
            : 'Your device location and that answer don’t quite match. '
                'Can you tell me what’s going on — holiday travel, helping '
                'someone else, a mistap, or something else?',
      );
    } catch (_) {
      if (!mounted) return;
      _pushAi(
        'Your device location and that answer don’t quite match. '
        'Can you tell me what’s going on — holiday travel, helping '
        'someone else, a mistap, or something else?',
      );
    } finally {
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  Future<void> _onClarifyReply(String text) async {
    final conflict = _activeConflict;
    if (conflict == null) return;
    final reply = await _askOnboarding(
      'User clarification for ${conflict.field} (chosen ${conflict.chosenValue}): $text',
      'clarifyProfile',
    );
    if (!mounted) return;
    final intent = (reply.extract?['intent'] ?? '').toLowerCase();
    final note = reply.extract?['note']?.trim();
    final aiText = reply.text.trim();
    if (aiText.isNotEmpty) _pushAi(aiText);

    if (intent == 'change' || intent == 'changefield') {
      _clarifyChangeAnswer();
      return;
    }
    if (reply.stageComplete ||
        intent == 'confirm' ||
        intent == 'explained' ||
        intent == 'continue') {
      await _clarifyConfirm(
        note: (note != null && note.isNotEmpty) ? note : text,
      );
      return;
    }
    // Why: model asked another follow-up — stay in clarify with chips.
  }

  Future<void> _clarifyConfirm({String? note}) async {
    final conflict = _activeConflict;
    final value = _pendingClarifyValue;
    final returnStage = _clarifyReturnStage;
    if (conflict == null || value == null || returnStage == null) return;

    final resolvedNote = (note != null && note.trim().isNotEmpty)
        ? note.trim()
        : 'Confirmed ${conflict.field}=$value despite GPS ${_gpsIso ?? "n/a"}';

    if (conflict.field == 'travelPassportNationality') {
      // Why: the pending value carries every chosen passport, comma-joined.
      widget.session.updateStructuredProfile(
        travelPassports: value.split(','),
        locationContextNote: resolvedNote,
      );
      setState(() {
        _activeConflict = null;
        _pendingClarifyValue = null;
        _clarifyReturnStage = null;
      });
      _goToResidenceAfterNationality();
      return;
    }

    if (conflict.field == 'currentResidenceCountry') {
      widget.session.updateStructuredProfile(
        currentResidenceCountry: value,
        locationContextNote: resolvedNote,
      );
      setState(() {
        _activeConflict = null;
        _pendingClarifyValue = null;
        _clarifyReturnStage = null;
        _gateStage = _AccessGateStage.destinationConfirm;
      });
      _pushAi(
        'Thanks for clarifying. Which country are you relocating to? '
        'United Kingdom is live today — pick another if you want to be notified when we launch there.',
      );
      return;
    }

    if (conflict.field == 'corridor') {
      final corridorValue = value == Corridor.uk.name
          ? Corridor.uk
          : Corridor.nigeria;
      widget.session.updateStructuredProfile(
        locationContextNote: resolvedNote,
      );
      widget.session.updateGuide(corridor: corridorValue);
      setState(() {
        corridor = corridorValue;
        _activeConflict = null;
        _pendingClarifyValue = null;
        _clarifyReturnStage = null;
        step = 1;
        _gateStage = _AccessGateStage.corridor;
      });
      _pushAi(_aiPromptForStep);
      return;
    }

    // Fallback: return to the staged field without advancing wrongly.
    setState(() {
      _activeConflict = null;
      _pendingClarifyValue = null;
      _gateStage = returnStage;
      _clarifyReturnStage = null;
    });
  }

  void _clarifyChangeAnswer() {
    final returnStage = _clarifyReturnStage ?? _AccessGateStage.currentResidence;
    setState(() {
      _activeConflict = null;
      _pendingClarifyValue = null;
      _clarifyReturnStage = null;
      _gateStage = returnStage;
      if (returnStage == _AccessGateStage.currentResidence) {
        // Why: clear mistapped residence so they re-declare cleanly.
        widget.session.currentResidenceCountry = null;
      }
      if (returnStage == _AccessGateStage.travelPassport) {
        widget.session.travelPassports = [];
        _selectedTravelPassports.clear();
      }
    });
    if (returnStage == _AccessGateStage.currentResidence) {
      _pushAi(
        'No problem — which country are you currently living in? '
        'Pick again below.',
      );
    } else if (returnStage == _AccessGateStage.corridor) {
      _pushAi(
        'No problem — which guide market should we use for content and '
        'payments, Nigeria or the United Kingdom?',
      );
    } else if (returnStage == _AccessGateStage.travelPassport) {
      _pushAi(
        'No problem — which passports will you travel with? If you hold '
        'British citizenship, include United Kingdom (GB) when you can.',
      );
    } else if (returnStage == _AccessGateStage.nationalities) {
      _pushAi(
        'No problem — select all nationalities you hold, then continue.',
      );
    } else {
      _pushAi('No problem — please choose again.');
    }
  }

  /// LLM narrates Auth outcomes; password values are never included.
  Future<String> _narrateAuth({
    required String stage,
    required String guidanceMessage,
    required Map<String, String> authEvent,
    required String fallback,
  }) async {
    // Why: sign-in outcomes are facts the app already knows. Without consent the
    // guide would answer with its permission copy, so use the fixed fallback.
    if (!_aiConsentOnFile) return fallback;
    final RagReply reply;
    try {
      // Why: the composer stays disabled (`_accountBusy`) until this returns,
      // and the guide's own limit is 40s — a failed sign-in must not lock the
      // password box for that long.
      reply = await _askOnboarding(
        guidanceMessage,
        stage,
        authEvent: authEvent,
      ).timeout(_authNarrationLimit);
    } on RagUnavailableException {
      // Why: Auth outcomes are facts the client already knows; the templated
      // fallback states them truthfully without pretending to be the guide.
      return fallback;
    } on TimeoutException {
      return fallback;
    }
    final text = reply.text.trim();
    // Why: never surface the offline generic stub for Auth outcomes — the
    // structured fallback keeps OTP / sign-in narration on-rails.
    final isGenericHelp = text.toLowerCase().contains(
          'tell me how i can help with this step',
        );
    if (text.isEmpty || isGenericHelp) return fallback;
    return text;
  }

  bool _isWrongPasswordCode(String code) =>
      code == 'wrong-password' ||
      code == 'invalid-credential' ||
      code == 'invalid-login-credentials';

  static const _passwordPrompt =
      'Create a password (at least 8 characters). Your details are secure.';

  /// Why: when the typed password matches an existing account we sign in
  /// instead of creating one. Fixed copy, not guide narration, so the user is
  /// always told even when the guide is offline or AI consent is not on file.
  static const _signedInToExistingAccountNotice =
      'This email already has a gudgide account, so I signed you in to it instead of creating a new one.';

  /// Email-first routing: a registered address takes the login path instead of
  /// the sign-up read-back and a "create a password" prompt. Returns true when
  /// it did, so the caller stops. Why false on an unknown answer: when the check
  /// is down or throttled, sign-up continues and the register-then-sign-in
  /// fallback in [_onPassword] still catches an existing account.
  Future<bool> _routeRegisteredEmailToLogin() async {
    final email = InputValidators.normalizeEmail(widget.session.profile.email);
    if (email.isEmpty) return false;
    final registered = await _auth.emailHasAccount(email);
    if (!mounted) return true;
    if (registered != true) return false;
    setState(() {
      _detailsConfirmed = false;
      _chatMode = false;
      _applyGateStage(_AccessGateStage.existingAccount);
    });
    _focusComposerAfterFrame();
    // Why: fixed copy, not guide narration — this is the one place we state that
    // an account exists, so it must read the same with the guide offline.
    _pushAi(
      '$email already has a gudgide account. Enter its password to sign in, '
      'or type a different email to sign up with that one.',
    );
    return true;
  }

  String _readBackText() {
    final email = widget.session.profile.email.trim();
    return 'Before you set a password, please check these are right:\n'
        'Name: $_firstName $_lastName\n'
        'Email: $email\n'
        'Tap “Yes, that’s right”, or tell me what to change.';
  }

  /// One free-text turn on an account stage. The guide proposes actions; the
  /// policy gate validates them against the user's own words; only then do we
  /// touch state. Why: the model can fix "my first name" at any stage without
  /// a per-stage handler, and a hallucinated value can never be saved.
  Future<void> _onGuideTurn(String text) async {
    final stage = _gateStage;
    if (!_accountCreated &&
        OnboardingPolicy.canSwitchToSignIn(stage.name) &&
        OnboardingPolicy.claimsExistingAccount(text)) {
      _startSignInFromChat(text);
      return;
    }
    final snapshot = _snapshot();
    var reply = await _askOnboarding(text, stage.name);
    var review = OnboardingPolicy.review(
      reply.onboardingActions,
      snapshot,
      userMessage: text,
    );

    if (review.rejected.isNotEmpty) {
      // Why: give the guide one chance to correct itself with the exact reasons.
      reply = await _askOnboarding(
        'The app rejected some proposed actions (${review.rejectionSummary}). '
        'Re-read the user message, then reply again with only valid actions, '
        'or ask the user to retype the value. User message: $text',
        stage.name,
      );
      review = OnboardingPolicy.review(
        reply.onboardingActions,
        snapshot,
        userMessage: text,
      );
    }
    if (!mounted) return;

    if (review.accepted.isEmpty && review.rejected.isNotEmpty) {
      _pushAi(
        'I couldn’t apply that yet. Could you type the name or email again, '
        'exactly as it should appear?',
      );
      return;
    }
    await _applyOnboardingActions(review.accepted, reply.text.trim());
  }

  void _writeAccountField(String field, String value) {
    switch (field) {
      case 'firstName':
        _firstName = value;
      case 'lastName':
        _lastName = value;
      case 'email':
        widget.session.patchProfile((p) => p.copyWith(email: value));
    }
    _detailsConfirmed = false;
  }

  Future<void> _applyOnboardingActions(
    List<OnboardingAction> actions,
    String aiText,
  ) async {
    final changesState =
        actions.any((a) => a.type != OnboardingActionType.none);
    // Why: a pure question keeps the user exactly where they were (including
    // chat mode on a secret stage).
    if (!changesState) {
      if (aiText.isNotEmpty) _pushAi(aiText);
      return;
    }

    final previousStage = _gateStage;
    var fieldsChanged = false;
    var namesChanged = false;
    var emailChanged = false;
    for (final action in actions) {
      switch (action.type) {
        case OnboardingActionType.setField:
          _writeAccountField(action.field!, action.value!);
          fieldsChanged = true;
          namesChanged = namesChanged || action.field != 'email';
          emailChanged = emailChanged || action.field == 'email';
        case OnboardingActionType.clearField:
          _writeAccountField(action.field!, '');
          fieldsChanged = true;
          namesChanged = namesChanged || action.field != 'email';
          emailChanged = emailChanged || action.field == 'email';
        case OnboardingActionType.confirmDetails:
          _detailsConfirmed = true;
        case OnboardingActionType.gotoStage:
          _reopenStage(action.stage!, aiText);
          return;
        case OnboardingActionType.resendOtp:
          await _resendOtp(aiText);
          return;
        case OnboardingActionType.changeEmail:
          if (_returning != null) {
            // Why: this account was made on an earlier visit. Re-running
            // sign-up would delete it and ask for details we never collected.
            _pushAi(
              'This account was created earlier, so I can’t change its email '
              'here. Tap “Not you? Start fresh” to sign up with a different '
              'address.',
            );
            return;
          }
          await _restartSignupWithEmail(action.value!, aiText);
          return;
        case OnboardingActionType.requestReset:
          // Why: the guide's own wording is dropped — a reset reply must be
          // identical for every address, which only the fixed text guarantees.
          await _requestPasswordReset();
          return;
        case OnboardingActionType.switchSignInEmail:
          _useSignInEmail(action.value!, aiText);
          return;
        case OnboardingActionType.block:
          _enterUnder18Block(userBubble: false);
          return;
        case OnboardingActionType.none:
          break;
      }
    }

    if (namesChanged) {
      widget.session.patchProfile(
        (p) => p.copyWith(fullLegalName: '$_firstName $_lastName'.trim()),
      );
    }

    if (_accountCreated) {
      // Why: Auth already holds this account — fix the stored name in place and
      // stay on the confirmation step.
      if (namesChanged) await _persistNameAfterRegistration();
      if (!mounted) return;
      if (aiText.isNotEmpty) _pushAi(aiText);
      return;
    }

    final next = _AccessGateStage.values.byName(
      OnboardingPolicy.nextAccountStage(
        firstName: _firstName,
        lastName: _lastName,
        email: widget.session.profile.email,
        detailsConfirmed: _detailsConfirmed,
      ),
    );
    // Why: ask before the read-back, not after the password. Also covers an
    // email typed earlier while the names were still missing.
    final emailNeedsCheck = next == _AccessGateStage.confirmDetails &&
        (emailChanged || previousStage != _AccessGateStage.confirmDetails);
    if (emailNeedsCheck && await _routeRegisteredEmailToLogin()) return;
    if (!mounted) return;
    setState(() {
      _applyGateStage(next);
      _chatMode = false;
    });
    if (_stageIsSecret(next)) _focusComposerAfterFrame();
    String? suffix;
    if (next == _AccessGateStage.confirmDetails &&
        (fieldsChanged || previousStage != _AccessGateStage.confirmDetails)) {
      suffix = _readBackText();
    } else if (next == _AccessGateStage.password &&
        previousStage != _AccessGateStage.password) {
      suffix = _passwordPrompt;
    }
    _pushAi([aiText, ?suffix].where((s) => s.isNotEmpty).join('\n\n'));
  }

  Future<void> _persistNameAfterRegistration() async {
    final auth = _auth;
    if (auth is! AuthService) return;
    try {
      await auth.persistProfile(widget.session);
      await auth.currentUser?.updateDisplayName(
        widget.session.profile.fullLegalName,
      );
    } catch (e, st) {
      debugPrint('Persist corrected name failed: $e\n$st');
    }
  }

  Future<void> _resendOtp(String aiText) async {
    try {
      final String? debugCode;
      if (_awaitingLoginOtp) {
        // Why: pre-auth Email OTP keeps MFA factors enrolled — no Auth user
        // yet, so sendLoginOtp (requires signed-in) fails with not_signed_in.
        final preAuthPassword =
            (widget.session.pendingLoginOtpPassword ?? '').isNotEmpty;
        debugCode = preAuthPassword
            ? await _auth.resendPreAuthLoginOtp(widget.session)
            : await _auth.sendLoginOtp(widget.session);
      } else {
        debugCode = await _auth.sendRegistrationOtp(widget.session);
      }
      if (!mounted) return;
      final base = aiText.isNotEmpty
          ? aiText
          : 'I’ve sent a new confirmation number to '
              '${widget.session.profile.email}.';
      _pushAi(
        debugCode != null && !base.contains(debugCode)
            ? '$base (Dev preview code: $debugCode)'
            : base,
      );
    } catch (e, st) {
      debugPrint('resend_otp_failed: $e\n$st');
      if (!mounted) return;
      _pushAi(
        'I couldn’t resend the confirmation number just now. Wait a moment '
        'and ask me to resend, or try the latest code from your inbox.',
      );
    }
  }

  /// The sign-up address was wrong: drop the unconfirmed account and re-ask for
  /// a password on the corrected address after a fresh read-back.
  Future<void> _restartSignupWithEmail(String email, String aiText) async {
    await _auth.discardUnverifiedAccount(widget.session);
    if (!mounted) return;
    widget.session.patchProfile((p) => p.copyWith(email: email));
    setState(() {
      _accountCreated = false;
      _detailsConfirmed = false;
      _chatMode = false;
      _gateStage = _AccessGateStage.confirmDetails;
    });
    _pushAi([aiText, _readBackText()].where((s) => s.isNotEmpty).join('\n\n'));
  }

  /// Reopen an earlier step the user said was wrong. Structured steps re-run
  /// the tap flow from there; account fields stay saved so nothing is re-typed.
  void _reopenStage(String target, String aiText) {
    String say(String fallback) => aiText.isNotEmpty ? aiText : fallback;

    switch (target) {
      case OnboardingStageIds.firstName ||
            OnboardingStageIds.lastName ||
            OnboardingStageIds.email:
        setState(() {
          _gateStage = _AccessGateStage.values.byName(target);
          _chatMode = false;
          _detailsConfirmed = false;
        });
        _pushAi(
          say(
            switch (target) {
              OnboardingStageIds.firstName => 'No problem — what’s your first name?',
              OnboardingStageIds.lastName => 'No problem — what’s your last name?',
              _ => 'No problem — what email should we use?',
            },
          ),
        );
      case OnboardingStageIds.nationalities:
        _restartStructuredFrom(_AccessGateStage.nationalities);
        setState(() {
          _selectedNationalities
            ..clear()
            ..addAll(widget.session.nationalities);
        });
        _pushAi(
          say('No problem — select all nationalities you hold, then continue.'),
        );
      case OnboardingStageIds.currentResidence:
        widget.session.currentResidenceCountry = null;
        _restartStructuredFrom(_AccessGateStage.currentResidence);
        _pushAi(
          say('No problem — which country are you currently living in? Pick again below.'),
        );
      case OnboardingStageIds.corridor:
        _restartStructuredFrom(_AccessGateStage.corridor);
        _pushAi(
          say('No problem. Which place should we guide you for — Nigeria or the United Kingdom?'),
        );
      case OnboardingStageIds.household:
        setState(() {
          step = 2;
          _gateStage = _AccessGateStage.household;
          _chatMode = false;
          _detailsConfirmed = false;
        });
        _pushAi(
          say('No problem — are you relocating with family members right now?'),
        );
    }
  }

  void _restartStructuredFrom(_AccessGateStage stage) {
    widget.session.clearPathwaySelection();
    setState(() {
      step = 0;
      _gateStage = stage;
      _chatMode = false;
      _detailsConfirmed = false;
      pathway = null;
      readiness = null;
      _selectingCitizenHelpPrimary = false;
      _selectingCitizenHelpSecondary = false;
      _selectingJourneyPin = false;
    });
  }

  /// Continue to whichever account step is still missing (e.g. after the
  /// household answer, including when the user reopened an earlier step).
  void _continueToAccount(String lead) {
    // Why: post-auth intake (login→register finished email first) already has
    // Auth — skip create-password and go to pathway / Start exploring.
    if (_accountCreated && widget.session.profile.emailVerified) {
      _continueAfterAccessGate(lead: lead);
      return;
    }
    final next = _AccessGateStage.values.byName(
      OnboardingPolicy.nextAccountStage(
        firstName: _firstName,
        lastName: _lastName,
        email: widget.session.profile.email,
        detailsConfirmed: _detailsConfirmed,
      ),
    );
    setState(() => _applyGateStage(next));
    if (_stageIsSecret(next)) _focusComposerAfterFrame();
    switch (next) {
      case _AccessGateStage.firstName:
        _pushAi('$lead Let’s create your account. What’s your first name?');
      case _AccessGateStage.lastName:
        _pushAi('$lead What’s your last name?');
      case _AccessGateStage.email:
        _pushAi('$lead What email should we use?');
      default:
        _pushAi('$lead\n\n${_readBackText()}');
    }
  }

  Future<void> _onPassword(String password) async {
    final email = InputValidators.normalizeEmail(widget.session.profile.email);
    final passwordCheck = InputValidators.newPassword(password, email: email);
    if (!passwordCheck.isOk) {
      // Why: same as sign-in — unlock/remount before any chat so a refused
      // create-password attempt cannot leave the iOS/web obscure box dead.
      _unlockAccountComposer();
      _pushAi(passwordCheck.message ?? 'Choose a stronger password.');
      return;
    }
    try {
      await _auth.registerWithEmailPassword(
        session: widget.session,
        email: email,
        password: password,
        fullLegalName: widget.session.profile.fullLegalName,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        await _trySignInOrRecover(email: email, password: password);
        return;
      }
      // Why: unlock before guide narrate — a stalled callable must not lock
      // the create-password box (parity with _pushSignInFailure).
      // Auth create failed → nothing in Firebase for this email.
      _unlockAccountComposer();
      final fallback = switch (e.code) {
        'invalid-email' =>
          'That email does not look valid. What’s the email we should use?',
        'weak-password' =>
          'Please choose a stronger password (at least 8 characters).',
        'operation-not-allowed' || 'configuration-not-found' =>
          'Email sign-up is not available right now. Please try again shortly.',
        _ => AuthGuidance.registerNothingSaved.message,
      };
      final text = await _narrateAuth(
        stage: 'password',
        guidanceMessage: AuthGuidance.registerNothingSaved.instruction,
        authEvent: {
          'outcome': AuthGuidance.registerNothingSaved.outcome,
          'code': e.code,
          'email': email,
        },
        fallback: fallback,
      );
      if (!mounted) return;
      if (e.code == 'invalid-email') {
        setState(() => _applyGateStage(_AccessGateStage.email));
      }
      _pushAi(text);
      return;
    } catch (e) {
      _unlockAccountComposer();
      _pushAi(AuthGuidance.registerNothingSaved.message);
      return;
    }
    if (!mounted) return;
    // Why: Auth already holds email+password. OTP/mail hiccups must not look
    // like “signup failed / nothing saved” — recovery and resend still work.
    try {
      await _afterRegisteredAccount();
    } catch (e, st) {
      debugPrint('after_register_otp_failed: $e\n$st');
      if (!mounted) return;
      setState(() {
        _accountCreated = true;
        _chatMode = false;
        _gateStage = _AccessGateStage.awaitOtp;
      });
      _unlockAccountComposer();
      _pushAi(
        'Your account was saved. We could not email the confirmation code yet — '
        'ask me to resend it, or tap “Forgot password?” if you need a new password.',
      );
    }
  }

  /// Password sign-in that opens the MFA dialog when Auth demands a factor.
  ///
  /// [mfaContextMessage] clarifies signup→existing-account paths so a staff
  /// authenticator prompt is not mistaken for a brand-new customer account.
  Future<void> _signInHandlingMfa({
    required String email,
    required String password,
    String? mfaContextMessage,
  }) async {
    try {
      await _auth.signInWithEmailPassword(
        session: widget.session,
        email: email,
        password: password,
      );
    } on AdminMfaChallengeException catch (challenge) {
      if (!mounted) rethrow;
      // Why: unlock the composer before the modal so Cancel / wrong code cannot
      // leave the password box dead under a stalled busy flag.
      _unlockAccountComposer();
      final ok = await showMfaChallengeDialog(
        context: context,
        session: widget.session,
        challenge: challenge,
        auth: _auth,
        contextMessage: mfaContextMessage,
      );
      if (!ok) {
        throw FirebaseAuthException(code: 'mfa-cancelled');
      }
    }
  }

  Future<void> _trySignInOrRecover({
    required String email,
    required String password,
  }) async {
    // Why: a verified sign-in restores the completed account, so AppShell
    // replaces this screen while the await is still running and the chat can
    // no longer show anything. The app-level messenger outlives this screen.
    final messenger = TopNoticeMessenger.of(context);
    try {
      await _signInHandlingMfa(
        email: email,
        password: password,
        mfaContextMessage:
            'This email already has a gudgide account with two-factor sign-in. '
            'Enter the authenticator code for $email — or Cancel and use a '
            'different email to create a new customer account.',
      );
      messenger.showSnackBar(
        const SnackBar(
          content: Text(_signedInToExistingAccountNotice),
          duration: Duration(seconds: 8),
        ),
      );
      if (!mounted) return;
      await _afterSignedInExistingAccount();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() => _applyGateStage(_AccessGateStage.existingAccount));
      if (_isWrongPasswordCode(e.code)) {
        await _pushSignInFailure(
          AuthGuidance.credentialsRejected,
          email,
          code: e.code,
        );
        return;
      }
      await _pushSignInFailure(
        AuthGuidance.forSignInError(e.code),
        email,
        code: e.code,
      );
    } catch (e) {
      if (!mounted) return;
      _unlockAccountComposer();
      setState(() {
        _applyGateStage(_AccessGateStage.existingAccount);
        _chatMode = true;
      });
      final raw = e.toString();
      if (raw.contains('email_login_otp_begin_failed')) {
        _pushAi(
          'Password looked right, but we could not start the email sign-in '
          'code. Wait a moment. ${AuthGuidance.replyToRetryHint} '
          'We will email a 6-digit code instead of asking for your '
          'authenticator.',
        );
        return;
      }
      _pushAi(
        'I couldn’t sign you in just now. '
        '${AuthGuidance.replyToRetryHint} '
        'Or use a different email to create a new account.',
      );
    }
  }

  Future<void> _onExistingAccountInput(String text) async {
    final email = widget.session.profile.email.trim().toLowerCase();

    // New email → re-confirm the details, then they set a password for it.
    // Why: an email-shaped input is unambiguous, so the switch still works when
    // the guide is unreachable; the guide only adds optional narration.
    if (_looksLikeEmail(text)) {
      final nextEmail = text.trim().toLowerCase();
      if (nextEmail == email) {
        _pushAi(
          'That’s the same email that’s already registered. Enter the '
          'correct password, or a different email to create a new account.',
        );
        return;
      }
      widget.session.patchProfile((p) => p.copyWith(email: nextEmail));
      // Why: the new address may also be registered; stay on the login path.
      if (await _routeRegisteredEmailToLogin()) return;
      if (!mounted) return;
      setState(() {
        _detailsConfirmed = false;
        _gateStage = _AccessGateStage.confirmDetails;
      });
      _pushAi('Got it — we’ll use $nextEmail.\n\n${_readBackText()}');
      return;
    }

    // Password retry — never send the secret to the LLM. Too-short input is
    // refused locally (same path as returning-user sign-in) so a stalled guide
    // cannot lock the box.
    if (text.length < 8) {
      await _pushSignInFailure(AuthGuidance.passwordTooShort, email);
      return;
    }

    try {
      await _signInHandlingMfa(email: email, password: text);
      if (!mounted) return;
      await _afterSignedInExistingAccount();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      await _pushSignInFailure(
        AuthGuidance.forSignInError(e.code),
        email,
        code: e.code,
      );
    } catch (e) {
      _unlockAccountComposer();
      if (mounted) setState(() => _chatMode = true);
      _pushAi(
        'I couldn’t sign you in just now. '
        '${AuthGuidance.replyToRetryHint} '
        'Or try a different email.',
      );
    }
  }

  /// Narrates an [AuthGuidance] outcome; the structured text is the fallback.
  Future<String> _narrateGuidance(
    AuthGuidance guidance, {
    required String email,
    String? code,
  }) {
    return _narrateAuth(
      stage: _gateStage.name,
      guidanceMessage: guidance.instruction,
      authEvent: guidance.toAuthEvent(email: email, code: code),
      fallback: guidance.message,
    );
  }

  /// Why: Auth already failed (or was refused locally). Unlock before any guide
  /// call so a stalled / slow narrate cannot leave the password box dead —
  /// on Flutter web and iOS, a cleared obscure TextField can keep a caret that
  /// ignores keys. Remounts the field and restores focus.
  /// Bumps [_composerSubmitGen] so the submit's stale `finally` cannot clear a
  /// later attempt's busy flag.
  void _unlockAccountComposer() {
    if (!mounted || !_accountBusy) return;
    _composerSubmitGen++;
    _composerFieldEpoch++;
    setState(() => _accountBusy = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _composerFocus.requestFocus();
    });
  }

  Future<void> _pushSignInFailure(
    AuthGuidance guidance,
    String email, {
    String? code,
  }) async {
    _unlockAccountComposer();
    // Why: transient / help outcomes ask for a chat reply — leave password
    // mode so "try again" is not treated as another secret.
    if (guidance.opensHelpChat && mounted) {
      setState(() => _chatMode = true);
    }
    final text = await _narrateGuidance(guidance, email: email, code: code);
    if (!mounted) return;
    _pushAi(text);
  }

  /// Password step of the returning-user fast path.
  Future<void> _onSignInInput(String text) async {
    final email = widget.session.profile.email.trim().toLowerCase();
    // Why: the box is masked, so an email typed here is a misplaced switch —
    // not a password to try against Auth.
    if (_looksLikeEmail(text)) {
      _pushAi(
        'That looks like an email address. To sign in with a different email, '
        'tap “Use a different email”; otherwise type your password.',
      );
      return;
    }
    // Why: sign-up enforces 8+, so a shorter entry is certainly wrong and
    // would only burn one of the few attempts Auth allows.
    if (text.length < 8) {
      await _pushSignInFailure(AuthGuidance.passwordTooShort, email);
      return;
    }
    try {
      await _signInHandlingMfa(email: email, password: text);
    } on FirebaseAuthException catch (e) {
      await _pushSignInFailure(
        AuthGuidance.forSignInError(e.code),
        email,
        code: e.code,
      );
      return;
    }
    if (!mounted) return;
    await _afterReturningSignIn();
  }

  Future<void> _afterReturningSignIn() async {
    TextInput.finishAutofillContext(shouldSave: true);
    // Why: Email OTP hold sets onboardingComplete true with loginOtpPending in
    // the same notify so AppShell keeps this OnboardingScreen mounted (same
    // key — no remount / no _resumePendingLoginOtpHold). Early-returning on
    // complete alone skipped sendLoginOtp and left the password composer.
    if (widget.session.loginOtpPending) {
      await _afterSignedInExistingAccount();
      return;
    }
    // Why: sign-in already restored a completed account, so AppShell is
    // replacing this screen with the app; nothing more to say here.
    if (widget.session.onboardingComplete) return;
    // Why: email verified ≠ access gate + intake done. Incomplete accounts
    // must finish location / 18+ / VPN (and any missing intake) here.
    await _afterSignedInExistingAccount();
  }

  Future<void> _onSignInEmailInput(String text) async {
    if (_looksLikeEmail(text)) {
      _useSignInEmail(text.trim().toLowerCase(), '');
      return;
    }
    await _onGuideTurn(text);
  }

  /// Point sign-in at [email] (an existing account, not a new sign-up).
  void _useSignInEmail(String email, String aiText) {
    widget.session.patchProfile((p) => p.copyWith(email: email));
    setState(() {
      _applyGateStage(_AccessGateStage.signIn);
      _chatMode = false;
      _resetRequestedFor = null;
    });
    _focusComposerAfterFrame();
    _pushAi(
      [aiText, 'Enter the password for $email.']
          .where((s) => s.isNotEmpty)
          .join('\n\n'),
    );
  }

  /// The visitor said they already have an account. Why: there is no sign-in
  /// button on the sign-up path, so the chat itself asks for the email and then
  /// the password. An email typed in the same message skips the first question.
  void _startSignInFromChat(String text) {
    _loginPath = true;
    // Why: signup-path visitors already passed AI consent; if they somehow
    // skipped it, ask again before collecting a sign-in email.
    if (!_aiConsentOnFile) {
      setState(() {
        _applyGateStage(_AccessGateStage.aiConsent);
        _chatMode = false;
        _detailsConfirmed = false;
      });
      _pushAi(AiConsentCopy.onboardingPrompt);
      return;
    }
    final typedEmail = OnboardingPolicy.emailIn(text);
    if (typedEmail != null) {
      _useSignInEmail(typedEmail, '');
      return;
    }
    setState(() {
      _applyGateStage(_AccessGateStage.signInEmail);
      _chatMode = false;
      _detailsConfirmed = false;
    });
    _pushAi(
      'Of course. What email do you sign in with? I’ll ask for your password next.',
    );
  }

  /// Escape from a chat-started sign-in back to creating a new account.
  void _backToSignUp() {
    _pushUser('I’m new here');
    setState(() {
      _resetRequestedFor = null;
      // Why: launch Login skipped location; switching to sign-up must not keep
      // that skip or Start exploring will block with no gate controls.
      _loginPath = false;
      _accountAfterAccessGate = true;
    });
    final gate = _pendingAccessGateStage;
    if (gate != null) {
      _enterAccessGateStage(
        gate,
        lead:
            'No problem — let’s set up your new account. First, a quick check.',
      );
      return;
    }
    _accountAfterAccessGate = false;
    _reopenStage(
      OnboardingStageIds.email,
      'No problem. What email should we use for your new account?',
    );
  }

  void _chooseDifferentSignInEmail() {
    _pushUser('Use a different email');
    setState(() {
      _applyGateStage(_AccessGateStage.signInEmail);
      _chatMode = false;
    });
    _pushAi('Which email do you sign in with?');
  }

  Future<void> _onForgotPasswordTap() async {
    if (_accountBusy) return;
    _pushUser(
      _resetRequestedFor == null ? 'Forgot password?' : 'Send the reset link again',
    );
    setState(() => _accountBusy = true);
    try {
      await _requestPasswordReset();
    } finally {
      if (mounted) setState(() => _accountBusy = false);
    }
  }

  /// Emails a reset link to the address on screen.
  ///
  /// On returning-user sign-in the success reply stays identical for every
  /// address (enumeration-safe). On mid create-password, if Auth has no user
  /// yet we tell the truth: nothing was saved — finish signup instead of
  /// pretending a recovery email went out (hello.haldu@gmail.com case).
  Future<void> _requestPasswordReset() async {
    // Why: prefer the onboarding address; fall back to the signed-in Auth
    // email when a partial signup left Auth holding the account but the
    // session profile email was cleared or never re-applied.
    var email = InputValidators.normalizeEmail(widget.session.profile.email);
    if (email.isEmpty) {
      final authClient = _auth;
      final signedIn =
          authClient is AuthService ? authClient.currentUser?.email : null;
      email = InputValidators.normalizeEmail(signedIn ?? '');
    }
    if (!InputValidators.looksLikeEmail(email)) {
      if (!mounted) return;
      final text = await _narrateGuidance(
        AuthGuidance.forPasswordResetError('invalid-email'),
        email: email,
        code: 'invalid-email',
      );
      if (!mounted) return;
      _pushAi(text);
      return;
    }
    if (widget.session.profile.email.trim().isEmpty) {
      widget.session.patchProfile((p) => p.copyWith(email: email));
    }

    final midCreatePassword = !_accountCreated &&
        _gateStage == _AccessGateStage.password;
    if (midCreatePassword) {
      final exists = await _auth.emailHasAccount(email);
      if (!mounted) return;
      if (exists == false) {
        final text = await _narrateGuidance(
          AuthGuidance.signupNothingSaved,
          email: email,
        );
        if (!mounted) return;
        _pushAi(text);
        return;
      }
    }

    String? failureCode;
    try {
      await _auth.sendPasswordResetEmail(email);
    } on FirebaseAuthException catch (e) {
      failureCode = e.code;
    } catch (e, st) {
      debugPrint('Password reset request failed: $e\n$st');
      failureCode = 'unknown';
    }
    if (!mounted) return;
    if (failureCode != null) {
      final guidance = AuthGuidance.forPasswordResetError(failureCode);
      if (guidance.opensHelpChat) {
        setState(() => _chatMode = true);
      }
      final text = await _narrateGuidance(
        guidance,
        email: email,
        code: failureCode,
      );
      if (!mounted) return;
      _pushAi(text);
      return;
    }
    setState(() {
      _resetRequestedFor = email;
      _chatMode = false;
    });
    _pushAi(AuthGuidance.passwordResetRequested.message);
  }

  Future<void> _afterRegisteredAccount() async {
    // Why: commit the new email+password pair so the browser does not keep
    // offering the previous origin credential (often the staff MFA account).
    TextInput.finishAutofillContext(shouldSave: true);
    // Why: re-sync local onboarding pathway onto session before OTP so a
    // go-back mistap cannot leave a stale Student pathway on the email.
    if (pathway != null) {
      widget.session.updateGuide(
        corridor: corridor,
        pathway: pathway,
        readinessStage: readiness,
      );
    } else {
      widget.session.clearPathwaySelection();
    }
    final email = widget.session.profile.email;
    final debugCode = await _auth.sendRegistrationOtp(widget.session);
    if (!mounted) return;
    setState(() {
      _accountCreated = true;
      _chatMode = false;
      _gateStage = _AccessGateStage.awaitOtp;
    });
    // Why: OTP entry must not wait on guide narrate — same lock risk as
    // password retry after Auth already succeeded.
    _unlockAccountComposer();
    final fallback = debugCode == null
        ? 'Account created. Check your inbox for a confirmation number, then type it here.'
        : 'Account created. We emailed a confirmation number to $email. '
            'Type that code here to confirm. '
            '(Dev preview code: $debugCode)';
    final text = await _narrateAuth(
      stage: 'accountAuth',
      guidanceMessage:
          'New account registered successfully. Tell the user to enter the email confirmation number next. Do not invent the code.',
      authEvent: {
        'outcome': 'registered',
        'email': email,
        if (debugCode != null) 'debugCodeHint': 'available_in_client_only',
      },
      fallback: fallback,
    );
    if (!mounted) return;
    // Why: keep the local debug preview when SMTP is unset in MVP.
    _pushAi(
      debugCode != null && !text.contains(debugCode)
          ? '$text (Dev preview code: $debugCode)'
          : text,
    );
  }

  Future<void> _afterSignedInExistingAccount() async {
    final email = widget.session.profile.email;
    final verified = widget.session.profile.emailVerified;
    final loginOtpRequired = widget.session.loginOtpPending ||
        (verified && widget.session.profile.wantsLoginEmailOtp);
    if (widget.session.deletionCancelledThisSession && mounted) {
      widget.session.deletionCancelledThisSession = false;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account deletion cancelled. Your account stays active.',
          ),
        ),
      );
    }

    // Why: open the code step and unlock before guide narrate / mail — same
    // lock risk as register. Returning Log in used to await narrate first and
    // look stuck on the password box when Email OTP was already pending.
    if (loginOtpRequired && verified) {
      if (!widget.session.loginOtpPending) {
        widget.session.beginLoginOtpChallenge();
      }
      setState(() {
        _awaitingLoginOtp = true;
        _accountCreated = true;
        _chatMode = false;
        _gateStage = _AccessGateStage.awaitOtp;
      });
      _unlockAccountComposer();
      // Why: pre-auth Email OTP path already emailed a code while Auth MFA
      // factors remain enrolled — do not call sendLoginOtp (needs a session).
      final preAuthPending =
          (widget.session.pendingLoginOtpPassword ?? '').isNotEmpty;
      String? debugCode;
      try {
        debugCode = preAuthPending
            ? widget.session.pendingDebugOtp
            : await _auth.sendLoginOtp(widget.session);
      } catch (e, st) {
        debugPrint('login_otp_send_failed: $e\n$st');
      }
      if (!mounted) return;
      final fallback =
          'Welcome back — password accepted. We emailed a sign-in confirmation '
          'number to $email. Type or paste it here to finish signing in.';
      final text = await _narrateAuth(
        stage: 'accountAuth',
        guidanceMessage:
            'User signed in with password; they enabled email sign-in codes. '
            'Tell them to enter the confirmation number we email next.',
        authEvent: {
          'outcome': 'signed_in',
          'email': email,
          'emailVerified': 'true',
          'loginOtp': 'required',
        },
        fallback: fallback,
      );
      if (!mounted) return;
      _pushAi(
        debugCode == null ? text : '$text (Dev preview code: $debugCode)',
      );
      return;
    }

    final text = await _narrateAuth(
      stage: 'accountAuth',
      guidanceMessage: !verified
          ? 'User signed in successfully but email is not verified yet. '
              'Tell them they are signed in and must enter the email confirmation number.'
          : 'User signed in successfully to an existing verified account. '
              'Tell them they are signed in and we continue onboarding.',
      authEvent: {
        'outcome': 'signed_in',
        'email': email,
        'emailVerified': verified ? 'true' : 'false',
      },
      fallback: !verified
          ? 'Welcome back — you’re signed in. Enter the confirmation number from your email next.'
          : 'Welcome back — you’re signed in. Let’s keep going with your guide.',
    );
    if (!mounted) return;

    if (verified) {
      _resumeAfterAuth(lead: text);
      return;
    }

    final debugCode = await _auth.sendRegistrationOtp(widget.session);
    if (!mounted) return;
    setState(() {
      _awaitingLoginOtp = false;
      _accountCreated = true;
      _chatMode = false;
      _gateStage = _AccessGateStage.awaitOtp;
    });
    _unlockAccountComposer();
    _pushAi(
      debugCode == null
          ? text
          : '$text (Dev preview code: $debugCode)',
    );
  }

  Future<void> _onOtp(String code) async {
    final normalized = normalizeRegistrationOtp(code);
    if (normalized == null) {
      // Why: anything that is not a code goes to the guide with the account
      // snapshot — "didn't get it", "wrong email", a name typo, a question.
      // A real 6-digit code never leaves this method.
      await _onGuideTurn(code);
      return;
    }

    final ok = _awaitingLoginOtp
        ? await _auth.verifyLoginOtp(
            session: widget.session,
            code: normalized,
          )
        : await _auth.verifyRegistrationOtp(
            session: widget.session,
            code: normalized,
          );
    if (!ok) {
      final text = await _narrateAuth(
        stage: 'awaitOtp',
        guidanceMessage:
            'The confirmation code did not match. Ask them to check the email and try again.',
        authEvent: {
          'outcome': 'otp_failed',
          'email': widget.session.profile.email,
        },
        fallback:
            'That code did not match. Please check your email and try the '
            '6-digit confirmation number again.',
      );
      if (!mounted) return;
      _pushAi(text);
      return;
    }
    if (_awaitingLoginOtp) {
      setState(() => _awaitingLoginOtp = false);
      // Why: verifyLoginOtp already restored the shell for finished accounts.
      if (widget.session.onboardingComplete) return;
      final text = await _narrateAuth(
        stage: 'accountAuth',
        guidanceMessage:
            'Sign-in confirmation succeeded. Congratulate them and continue.',
        authEvent: {
          'outcome': 'otp_verified',
          'email': widget.session.profile.email,
          'loginOtp': 'ok',
        },
        fallback: 'Sign-in confirmed — that code matched. You’re in.',
      );
      if (!mounted) return;
      _resumeAfterAuth(lead: text);
      return;
    }
    if (_returning != null) {
      // Why: a returning account finished the access gate and intake when it
      // was created, so confirming its email completes onboarding.
      widget.session.restoreCompletedOnboarding();
      return;
    }
    final text = await _narrateAuth(
      stage: 'accountAuth',
      guidanceMessage:
          'Email confirmation succeeded — the code was correct. Congratulate '
          'them and continue onboarding handoff.',
      authEvent: {
        'outcome': 'otp_verified',
        'email': widget.session.profile.email,
      },
      fallback:
          'Email confirmed — that code matched. You’re verified.',
    );
    if (!mounted) return;
    // Why: login / login→register may still owe location / 18+ / VPN even after
    // the email code succeeds — never jump to Start exploring while gated.
    _resumeAfterAuth(lead: text);
  }

  bool _looksLikeEmail(String value) => InputValidators.looksLikeEmail(value);

  /// Email currently bound to password / OTP steps — shown next to the composer
  /// so a remembered staff account cannot be mistaken for a customer signup.
  String get _activeAccountEmail =>
      InputValidators.normalizeEmail(widget.session.profile.email);

  String get _composerHint {
    final email = _activeAccountEmail;
    final passwordFor = email.isEmpty
        ? 'Type your password…'
        : 'Password for $email…';
    return switch (_gateStage) {
      _AccessGateStage.clarifyProfile =>
        'Explain the mismatch, or ask a question…',
      _AccessGateStage.firstName => 'Type your first name…',
      _AccessGateStage.lastName => 'Type your last name…',
      _AccessGateStage.email => 'Type your email…',
      _AccessGateStage.destinationNotifyEmail =>
        'Type the email for launch notify…',
      _AccessGateStage.confirmDetails => 'Tell me what to change…',
      _AccessGateStage.password =>
        _chatMode ? 'Tell me what to change…' : passwordFor,
      _AccessGateStage.existingAccount => _chatMode
          ? 'Tell me what to change…'
          : (email.isEmpty
              ? 'Correct password, or a different email…'
              : 'Password for $email, or a different email…'),
      _AccessGateStage.signIn =>
        _chatMode ? 'Tell me what’s going wrong…' : passwordFor,
      _AccessGateStage.signInEmail => 'Type the email you sign in with…',
      _AccessGateStage.awaitOtp => 'Type the email code, or ask me…',
      _ => 'Type your reply…',
    };
  }

  bool get _showAccountEmailChip {
    if (_chatMode) return false;
    final email = _activeAccountEmail;
    if (email.isEmpty) return false;
    // Why: password / sign-in hints already say "Password for {email}…".
    // OTP hint does not name the address — keep a chip only there.
    return _gateStage == _AccessGateStage.awaitOtp;
  }

  /// Create-password vs sign-in autofill — wrong hint lets the browser inject
  /// the last origin credential (often the staff account on a shared device).
  List<String>? get _passwordAutofillHints {
    if (_chatMode || !_isSecretStage) return null;
    if (_gateStage == _AccessGateStage.password) {
      return const [AutofillHints.newPassword];
    }
    return const [AutofillHints.password];
  }

  void _rejectLegalAge() {
    if (_gateStage != _AccessGateStage.age &&
        _gateStage != _AccessGateStage.blocked) {
      return;
    }
    _enterUnder18Block(userBubble: true);
  }

  /// Shared by the No-button and the guide's `block` action, so telling the
  /// guide "I'm 16" stops onboarding exactly like tapping the button.
  void _enterUnder18Block({required bool userBubble}) {
    widget.session.markLegalAgeRejected();
    const blockedText =
        'Thanks for being honest. gudgide is only for people 18 or older. '
        'If you chose that by mistake, tap “Yes — I’m 18 or older” below to continue.';
    // Why: age block is a hard stop — force sad lips even without keyword hits.
    BotPresence.maybeOf(context)?.setMood(BotMood.sad);
    setState(() {
      if (userBubble) {
        messages.add(const _ChatTurn(fromAi: false, text: 'No — I’m under 18'));
      }
      _chatMode = false;
      _gateStage = _AccessGateStage.blocked;
      messages.add(
        const _ChatTurn(
          fromAi: true,
          text: blockedText,
        ),
      );
    });
    _scrollToEnd();
  }

  Future<void> _confirmNoVpn() async {
    if (_gateStage != _AccessGateStage.vpn || _vpnCheckBusy) return;
    final wasLocked = widget.session.vpnLocked;
    _pushUser(wasLocked ? 'I turned off my VPN' : 'Yes — I’m not using a VPN');
    setState(() => _vpnCheckBusy = true);
    _pushAi('Checking your network for a VPN or proxy…');
    final risk = await _vpnRisk.assess(
      gpsCountryIso: _locationFix?.gpsCountryIso,
    );
    if (!mounted) return;
    setState(() => _vpnCheckBusy = false);
    if (risk.vpnSuspected) {
      widget.session.setVpnLocked(true);
      final mismatch = risk.reasons.contains('gps_ip_country_mismatch');
      _pushAi(
        mismatch
            ? 'We still see a network mismatch (your GPS country does not match '
                'your IP country). Turn off any VPN or proxy, then tap below to recheck. '
                'App Store reviewers on Private Relay can tap Continue for App Store review.'
            : 'We detected a VPN or proxy on this connection. Turn it off, then '
                'tap below so we can recheck before continuing. '
                'App Store reviewers on Private Relay can tap Continue for App Store review.',
      );
      return;
    }
    _advancePastVpnGate(
      wasLocked: wasLocked,
      clearMessage: wasLocked ? 'Great — VPN looks clear now. Continuing…' : null,
    );
  }

  /// Clears the VPN lock and continues onboarding (clear network or App Review).
  void _advancePastVpnGate({
    required bool wasLocked,
    String? clearMessage,
  }) {
    widget.session.setVpnLocked(false);
    widget.session.markVpnAttestedClear();
    unawaited(_persistAccessGateProgress());
    _continueAfterAccessGate(lead: clearMessage);
  }

  /// Why: Apple Review often uses iCloud Private Relay / corporate proxies that
  /// trip IP intel. Guideline 2.1 needs a path past the gate without a real VPN.
  void _continueVpnForAppReview() {
    if (_gateStage != _AccessGateStage.vpn || _vpnCheckBusy) return;
    if (!widget.session.vpnLocked) return;
    _pushUser('Continue for App Store review');
    _advancePastVpnGate(
      wasLocked: true,
      clearMessage:
          'Continuing for App Store review. Members should turn off any VPN '
          'when they can — community safety works best on a clear network.',
    );
  }

  void _toggleNationality(String code) {
    if (_gateStage != _AccessGateStage.nationalities) return;
    final upper = code.trim().toUpperCase();
    setState(() {
      if (_selectedNationalities.contains(upper)) {
        _selectedNationalities.remove(upper);
      } else {
        _selectedNationalities.add(upper);
      }
    });
  }

  Future<void> _addNationalityFromSearch() async {
    if (_gateStage != _AccessGateStage.nationalities) return;
    final code = await SearchableOptionPickerScreen.open<String>(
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
    if (!mounted || code == null) return;
    setState(() => _selectedNationalities.add(code.trim().toUpperCase()));
  }

  Future<void> _confirmNationalitiesSelection() async {
    if (_gateStage != _AccessGateStage.nationalities) return;
    if (_selectedNationalities.isEmpty) return;
    final codes = _selectedNationalities.toList()..sort();
    final labels = codes.map(IsoCountries.labelFor).join(', ');
    _pushUser(labels);
    widget.session.updateStructuredProfile(nationalities: codes);
    if (codes.length == 1) {
      await _applyTravelPassports(codes, announce: false);
      return;
    }
    setState(() {
      _selectedTravelPassports.clear();
      _gateStage = _AccessGateStage.travelPassport;
    });
    _pushAi(
      'Thanks. Which passports will you use to travel for this journey? '
      'Select all that apply. If you hold British citizenship, UK border '
      'rules generally require a British passport (or Certificate of '
      'Entitlement).',
    );
  }

  void _toggleTravelPassport(String code) {
    if (_gateStage != _AccessGateStage.travelPassport) return;
    final upper = code.trim().toUpperCase();
    setState(() {
      if (!_selectedTravelPassports.remove(upper)) {
        _selectedTravelPassports.add(upper);
      }
    });
  }

  Future<void> _applyTravelPassports(
    List<String> codes, {
    bool announce = true,
  }) async {
    final chosen = (codes.map((c) => c.trim().toUpperCase()).toSet().toList()
      ..sort());
    if (chosen.isEmpty) return;
    if (announce) {
      if (_gateStage != _AccessGateStage.travelPassport) return;
      _pushUser(chosen.map(IsoCountries.labelFor).join(', '));
    }
    final conflict = OnboardingConflicts.travelPassportVsBritishCitizenship(
      nationalities: widget.session.nationalities.isNotEmpty
          ? widget.session.nationalities
          : _selectedNationalities,
      travelPassportIsos: chosen,
    );
    widget.session.updateStructuredProfile(
      nationalities: widget.session.nationalities.isNotEmpty
          ? null
          : (_selectedNationalities.toList()..sort()),
      travelPassports: chosen,
    );
    if (conflict != null) {
      _pendingClarifyValue = conflict.chosenValue;
      _clarifyReturnStage = _AccessGateStage.travelPassport;
      await _beginClarify(
        OnboardingConflict(
          field: conflict.field,
          chosenValue: conflict.chosenValue,
          chosenLabel: chosen.map(IsoCountries.labelFor).join(', '),
          summary: conflict.summary,
        ),
      );
      return;
    }
    _goToResidenceAfterNationality();
  }

  void _goToResidenceAfterNationality() {
    setState(() => _gateStage = _AccessGateStage.currentResidence);
    final suggestCode = switch (_locationFix?.inferredCorridor) {
      Corridor.nigeria => 'NG',
      Corridor.uk => 'GB',
      null => null,
    };
    final suggestLabel =
        suggestCode == null ? null : IsoCountries.labelFor(suggestCode);
    _pushAi(
      suggestLabel == null
          ? 'Thanks. Which country are you currently living in?'
          : 'Thanks. Which country are you currently living in? (Your location suggests $suggestLabel — please confirm.)',
    );
  }

  Future<void> _pickCurrentResidence() async {
    if (_gateStage != _AccessGateStage.currentResidence) return;
    final suggestedCode = switch (_locationFix?.inferredCorridor) {
      Corridor.nigeria => 'NG',
      Corridor.uk => 'GB',
      null => null,
    };
    final code = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Current residence',
      searchHint: 'Search country or code…',
      selected: widget.session.currentResidenceCountry ?? suggestedCode,
      options: IsoCountries.all
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
      suggested: IsoCountries.suggested
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
    );
    if (!mounted || code == null) return;
    _applyCurrentResidence(code);
  }

  Future<void> _applyCurrentResidence(String code) async {
    if (_gateStage != _AccessGateStage.currentResidence) return;
    final label = IsoCountries.labelFor(code);
    _pushUser(label);
    final conflict = OnboardingConflicts.residenceVsGps(
      residenceIso: code,
      gpsIso: _gpsIso,
      vpnAttestedClear: widget.session.vpnAttestedClear,
    );
    if (conflict != null) {
      _pendingClarifyValue = code.trim().toUpperCase();
      _clarifyReturnStage = _AccessGateStage.currentResidence;
      // Why: keep tentative value for confirm; do not advance until clarified.
      widget.session.updateStructuredProfile(currentResidenceCountry: code);
      await _beginClarify(
        OnboardingConflict(
          field: conflict.field,
          chosenValue: conflict.chosenValue,
          chosenLabel: label,
          summary: conflict.summary,
        ),
      );
      return;
    }
    widget.session.updateStructuredProfile(currentResidenceCountry: code);
    setState(() => _gateStage = _AccessGateStage.destinationConfirm);
    _destinationLaunch.fetchLaunchedDestinations();
    _pushAi(
      'Which country are you relocating to? United Kingdom and Nigeria are live '
      'today — pick another destination if you want us to notify you when we launch there.',
    );
  }

  Future<void> _applyDestination(String code) async {
    if (_gateStage != _AccessGateStage.destinationConfirm &&
        _gateStage != _AccessGateStage.destinationSoftGate) {
      return;
    }
    final iso = code.trim().toUpperCase();
    if (iso.length != 2) return;
    await _destinationLaunch.fetchLaunchedDestinations();
    final label = IsoCountries.labelFor(iso);
    _pushUser(label);
    widget.session.updateStructuredProfile(destinationCountry: iso);
    if (_destinationLaunch.isLaunched(iso)) {
      _continueAfterDestination(iso);
      return;
    }
    setState(() {
      _pendingDestinationCode = iso;
      _gateStage = _AccessGateStage.destinationSoftGate;
    });
    _pushAi(DestinationLaunchCopy.softGateMessage);
  }

  void _confirmUkDestination() {
    if (_gateStage != _AccessGateStage.destinationConfirm) return;
    _applyDestination(kUkDestinationCountryCode);
  }

  void _confirmNgDestination() {
    if (_gateStage != _AccessGateStage.destinationConfirm) return;
    _applyDestination(kNgDestinationCountryCode);
  }

  Future<void> _pickDestinationCountry() async {
    if (_gateStage != _AccessGateStage.destinationConfirm) return;
    await _destinationLaunch.fetchLaunchedDestinations();
    if (!mounted) return;
    final code = await SearchableOptionPickerScreen.open<String>(
      context,
      title: 'Destination country',
      searchHint: 'Search country or code…',
      selected: widget.session.destinationCountry,
      options: IsoCountries.all
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
      suggested: IsoCountries.suggested
          .map((c) => PickerOption(value: c.code, label: c.label))
          .toList(growable: false),
    );
    if (code == null || !mounted) return;
    await _applyDestination(code);
  }

  void _continueAfterDestination(String iso) {
    final suggested = _locationFix?.inferredCorridor;
    setState(() {
      _pendingDestinationCode = null;
      _gateStage = _AccessGateStage.corridor;
    });
    final label = IsoCountries.labelFor(iso);
    if (suggested == null) {
      _pushAi(
        'Destination set to $label. Which guide market should we use for content '
        'and payments — Nigeria or the United Kingdom? (This is not your nationality.)',
      );
    } else {
      _pushAi(
        'Destination set to $label. Which guide market should we use '
        '(${suggested == Corridor.nigeria ? 'Nigeria' : 'United Kingdom'} suggested '
        'from location)? This sets content and payments — not your nationality.',
      );
    }
  }

  void _keepAccountForUnlaunchedDestination() {
    if (_gateStage != _AccessGateStage.destinationSoftGate &&
        _gateStage != _AccessGateStage.destinationNotifyEmail) {
      return;
    }
    final iso = _pendingDestinationCode ??
        widget.session.destinationCountry ??
        '';
    if (iso.length != 2) return;
    _pushUser('Keep my account');
    widget.session.updateStructuredProfile(destinationCountry: iso);
    _continueAfterDestination(iso);
  }

  void _beginDestinationNotifyEmail() {
    if (_gateStage != _AccessGateStage.destinationSoftGate) return;
    _pushUser('Notify me by email');
    setState(() => _applyGateStage(_AccessGateStage.destinationNotifyEmail));
    _pushAi(
      'Share the email we should use for that launch notification '
      '(you can still open an account afterward).',
    );
  }

  Future<void> _submitDestinationNotifyEmail(
    String raw, {
    bool alreadyBubbled = false,
  }) async {
    if (_gateStage != _AccessGateStage.destinationNotifyEmail ||
        _destinationBusy) {
      return;
    }
    final email = raw.trim().toLowerCase();
    if (!email.contains('@') || email.length < 5) {
      _pushAi('That doesn’t look like an email yet — try again.');
      return;
    }
    final iso = _pendingDestinationCode ??
        widget.session.destinationCountry ??
        '';
    if (iso.length != 2) return;
    setState(() => _destinationBusy = true);
    if (!alreadyBubbled) _pushUser(email);
    final ok = await _destinationLaunch.optIn(
      email: email,
      destinationCountry: iso,
      source: 'onboarding',
    );
    if (!mounted) return;
    setState(() => _destinationBusy = false);
    if (!ok) {
      _pushAi(
        'We couldn’t save that email just now. You can keep your account and '
        'we’ll still use your destination preference, or try again later.',
      );
      setState(() => _gateStage = _AccessGateStage.destinationSoftGate);
      return;
    }
    widget.session.updateStructuredProfile(destinationCountry: iso);
    _pushAi(
      'Thanks — we’ll email $email when we launch for ${IsoCountries.labelFor(iso)}. '
      'You can still open and keep your account now.',
    );
    _continueAfterDestination(iso);
  }

  Future<void> _chooseLocation(Corridor value, String label) async {
    if (_gateStage != _AccessGateStage.corridor ||
        !widget.session.accessGateComplete) {
      return;
    }
    if (widget.session.travelPassportNationality == null ||
        widget.session.nationalities.isEmpty ||
        widget.session.currentResidenceCountry == null ||
        widget.session.destinationCountry == null) {
      return;
    }
    _pushUser(label);
    final gpsConflict = OnboardingConflicts.corridorVsGps(
      chosen: value,
      gpsCorridor: _locationFix?.inferredCorridor,
      vpnAttestedClear: widget.session.vpnAttestedClear,
    );
    final residenceConflict = OnboardingConflicts.corridorVsResidence(
      chosen: value,
      residenceIso: widget.session.currentResidenceCountry,
    );
    final conflict = gpsConflict ?? residenceConflict;
    if (conflict != null) {
      _pendingClarifyValue = value.name;
      _clarifyReturnStage = _AccessGateStage.corridor;
      widget.session.updateGuide(corridor: value);
      setState(() => corridor = value);
      await _beginClarify(
        OnboardingConflict(
          field: conflict.field,
          chosenValue: conflict.chosenValue,
          chosenLabel: label,
          summary: conflict.summary,
        ),
      );
      return;
    }
    widget.session.updateGuide(corridor: value);
    setState(() {
      corridor = value;
      step = 1;
    });
    _pushAi(_aiPromptForStep);
  }

  void _choosePathway(MigrationPathway value) {
    _pushUser(
      value.labelForDestination(widget.session.destinationCountry),
    );
    widget.session.updateGuide(corridor: corridor, pathway: value);
    // Why: matching citizen / dual holders still need job/housing help.
    final needsCitizenHelp = _needsCitizenHelp;
    setState(() {
      pathway = value;
      step = 2;
      _selectingCitizenHelpPrimary = needsCitizenHelp;
      _selectingCitizenHelpSecondary = false;
      _selectingJourneyPin = false;
      readiness = null;
    });
    _pushAi(_aiPromptForStep);
  }

  void _chooseCitizenHelpPrimary(String value) {
    if (!_selectingCitizenHelpPrimary) return;
    _pushUser(value);
    widget.session.updateCitizenHelpFocus(
      primary: value,
      clearSecondary: true,
    );
    setState(() {
      _selectingCitizenHelpPrimary = false;
      _selectingCitizenHelpSecondary = true;
    });
    _pushAi(_citizenHelpSecondaryPrompt);
  }

  void _chooseCitizenHelpSecondary(String value) {
    if (!_selectingCitizenHelpSecondary) return;
    _pushUser(value);
    final isMainOnly = value == 'That’s my main focus for now';
    widget.session.updateCitizenHelpFocus(
      secondary: isMainOnly ? null : value,
      clearSecondary: isMainOnly,
    );
    setState(() {
      _selectingCitizenHelpSecondary = false;
    });
    _pushAi(_aiPromptForStep);
  }

  /// Return to Nigeria / UK choice after a mistap on corridor.
  void _goBackToCorridor() {
    _pushUser('Go back');
    widget.session.clearPathwaySelection();
    setState(() {
      step = 0;
      _gateStage = _AccessGateStage.corridor;
      pathway = null;
      readiness = null;
      _selectingCitizenHelpPrimary = false;
      _selectingCitizenHelpSecondary = false;
      _selectingJourneyPin = false;
    });
    _pushAi(
      'No problem. Which place should we guide you for — Nigeria or the United Kingdom?',
    );
  }

  /// Return to pathway choice from readiness / citizen-help.
  void _goBackToPathway() {
    _pushUser('Go back');
    widget.session.clearPathwaySelection();
    setState(() {
      pathway = null;
      readiness = null;
      step = 1;
      _selectingCitizenHelpPrimary = false;
      _selectingCitizenHelpSecondary = false;
      _selectingJourneyPin = false;
    });
    _pushAi(_aiPromptForStep);
  }

  void _chooseReadiness(String value) {
    _pushUser(value);
    widget.session.updateGuide(
      corridor: corridor,
      pathway: pathway,
      readinessStage: value,
    );
    setState(() {
      readiness = value;
      _selectingJourneyPin = true;
      _selectingCitizenHelpPrimary = false;
      _selectingCitizenHelpSecondary = false;
    });
    _pushAi(
      corridor == Corridor.uk
          ? 'Where are you in your Journey right now? If you are already in the UK, you can jump ahead — we will mark earlier stages as ones you skipped, and you can catch up later with a rough timeline.'
          : 'Where are you in your Journey right now? You can start at Stage 1 or jump to the stage that matches your progress.',
    );
  }

  void _chooseJourneyPin(String stageId, String label) {
    _pushUser(label);
    widget.session.setJourneyEntryStageId(stageId);
    setState(() {
      journeyEntryStageId = stageId;
      _selectingJourneyPin = false;
      _gateStage = _AccessGateStage.household;
    });
    _pushAi(
      'Are you relocating (or did you relocate) with family members — like a spouse or children — right now?',
    );
  }

  void _chooseHousehold(HouseholdStatus status) {
    if (_gateStage != _AccessGateStage.household) return;
    _pushUser(status.label);
    if (status == HouseholdStatus.solo) {
      widget.session.updateStructuredProfile(
        householdStatus: status,
        clearFutureFamilySponsorship: true,
      );
      setState(() => _gateStage = _AccessGateStage.futureFamily);
      _pushAi(
        'Do you plan to sponsor family members to join you in the future?',
      );
      return;
    }
    widget.session.updateStructuredProfile(
      householdStatus: status,
      clearFutureFamilySponsorship: true,
    );
    _continueToAccount('Got it.');
  }

  void _chooseFutureFamily(FutureFamilySponsorship value) {
    if (_gateStage != _AccessGateStage.futureFamily) return;
    _pushUser(value.label);
    widget.session.updateStructuredProfile(futureFamilySponsorship: value);
    _continueToAccount('Perfect.');
  }

  void _goBackToReadiness() {
    _pushUser('Go back');
    final savedPrimary = widget.session.citizenHelpFocus;
    final savedSecondary = widget.session.citizenHelpSecondary;
    setState(() {
      _selectingJourneyPin = false;
      readiness = null;
      journeyEntryStageId = null;
      step = 2;
      _selectingCitizenHelpPrimary = false;
      _selectingCitizenHelpSecondary = false;
    });
    widget.session.clearPathwaySelection();
    // Why: clearPathway clears pathway + help focus — restore picks so far.
    if (pathway != null) {
      widget.session.updateGuide(pathway: pathway);
    }
    if (savedPrimary != null) {
      widget.session.updateCitizenHelpFocus(
        primary: savedPrimary,
        secondary: savedSecondary,
      );
    }
    _pushAi(_aiPromptForStep);
  }

  Widget _optionButton({
    required String label,
    required VoidCallback? onPressed,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: OutlinedButton(
        onPressed: onPressed,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(label),
        ),
      ),
    );
  }

  List<Widget> _retryActions() {
    if (_failedGuideText == null) return const [];
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: FilledButton(
          onPressed: _accountBusy ? null : _retryFailedGuideTurn,
          child: const Text('Retry'),
        ),
      ),
    ];
  }

  Future<void> _confirmDetailsTap() async {
    if (_gateStage != _AccessGateStage.confirmDetails || _accountBusy) return;
    _pushUser('Yes, that’s right');
    setState(() {
      _detailsConfirmed = true;
      _failedGuideText = null;
      _chatMode = false;
      _applyGateStage(_AccessGateStage.password);
    });
    _pushAi(_passwordPrompt);
    _focusComposerAfterFrame();
  }

  /// Buttons above the account composer: Retry after a guide failure, the
  /// read-back confirmation, and the chat-mode switch on secret inputs.
  List<Widget> _accountQuickActions() {
    final onSecretStage = _gateStage == _AccessGateStage.password ||
        _gateStage == _AccessGateStage.existingAccount ||
        _gateStage == _AccessGateStage.signIn;
    // Why: after a failed create-password attempt Auth may already hold the
    // email + password — offer reset here so recovery does not depend on
    // hitting email-already-in-use first.
    final canResetPassword = _gateStage == _AccessGateStage.signIn ||
        _gateStage == _AccessGateStage.existingAccount ||
        (_gateStage == _AccessGateStage.password &&
            widget.session.profile.email.trim().isNotEmpty);
    final canStartFresh = _returning != null &&
        (_gateStage == _AccessGateStage.signIn ||
            _gateStage == _AccessGateStage.signInEmail ||
            _gateStage == _AccessGateStage.awaitOtp);
    final canReturnToSignUp = _returning == null &&
        (_gateStage == _AccessGateStage.signIn ||
            _gateStage == _AccessGateStage.signInEmail);
    final canSwitchEmail = _gateStage == _AccessGateStage.signIn;
    final canBackToRemembered =
        _gateStage == _AccessGateStage.signInEmail && _returning != null;
    // Why: one short row only — Forgot password stays visible; I’m new and
    // quieter paths share More options so nothing wraps under the composer.
    final scheme = Theme.of(context).colorScheme;
    final linkStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          color: scheme.primary,
        );
    final links = <Widget>[
      if (canResetPassword)
        TextButton(
          onPressed: _accountBusy ? null : _onForgotPasswordTap,
          child: Text(
            _resetRequestedFor == null
                ? 'Forgot password?'
                : 'Send the reset link again',
            style: linkStyle,
          ),
        ),
      // Why: once help/chat mode is on, leave an obvious exit — do not bury it.
      if (onSecretStage && _chatMode)
        TextButton(
          onPressed: _accountBusy
              ? null
              : () => setState(() => _chatMode = false),
          child: Text(
            _gateStage == _AccessGateStage.password
                ? 'Back to password'
                : 'Back to sign in',
            style: linkStyle,
          ),
        ),
    ];
    final menuItems = <PopupMenuEntry<String>>[
      if (canReturnToSignUp)
        const PopupMenuItem(
          value: 'im_new',
          child: Text('I’m new — create an account'),
        ),
      if (canSwitchEmail)
        const PopupMenuItem(
          value: 'different_email',
          child: Text('Use a different email'),
        ),
      if (canBackToRemembered)
        PopupMenuItem(
          value: 'back_remembered',
          child: Text('Back to ${_returning!.email}'),
        ),
      if (canStartFresh)
        const PopupMenuItem(
          value: 'start_fresh',
          child: Text('Not you? Start fresh'),
        ),
      if (onSecretStage && !_chatMode)
        PopupMenuItem(
          value: 'help_chat',
          child: Text(
            _gateStage == _AccessGateStage.signIn
                ? 'I need help signing in'
                : 'Change my name or email',
          ),
        ),
    ];
    if (menuItems.isNotEmpty) {
      links.add(
        PopupMenuButton<String>(
          enabled: !_accountBusy,
          tooltip: 'More options',
          padding: EdgeInsets.zero,
          onSelected: (value) {
            switch (value) {
              case 'im_new':
                _backToSignUp();
              case 'different_email':
                _chooseDifferentSignInEmail();
              case 'back_remembered':
                _useSignInEmail(_returning!.email, '');
              case 'start_fresh':
                _startFresh();
              case 'help_chat':
                setState(() => _chatMode = true);
            }
          },
          itemBuilder: (_) => menuItems,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text('More options', style: linkStyle),
          ),
        ),
      );
    }
    return [
      ..._retryActions(),
      if (_gateStage == _AccessGateStage.confirmDetails)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FilledButton(
            onPressed: _accountBusy ? null : _confirmDetailsTap,
            child: const Text('Yes, that’s right'),
          ),
        ),
      if (links.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 0,
            runSpacing: 0,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: links,
          ),
        ),
    ];
  }

  List<Widget> _clarifyQuickReplies() {
    final conflict = _activeConflict;
    final chosen = conflict?.chosenLabel ?? 'my answer';
    final gps = _gpsIso;
    return [
      if (conflict != null)
        _optionButton(
          label: 'Keep $chosen — I’m sure',
          onPressed: _accountBusy
              ? null
              : () async {
                  _pushUser('Keep $chosen — I’m sure');
                  setState(() => _accountBusy = true);
                  try {
                    await _clarifyConfirm(
                      note:
                          'User confirmed $chosen despite GPS ${gps ?? "n/a"}',
                    );
                  } finally {
                    if (mounted) setState(() => _accountBusy = false);
                  }
                },
        ),
      if (gps != null)
        _optionButton(
          label: 'Visiting / temporary in ${IsoCountries.labelFor(gps)}',
          onPressed: _accountBusy
              ? null
              : () async {
                  final label =
                      'Visiting / temporary in ${IsoCountries.labelFor(gps)}';
                  _pushUser(label);
                  setState(() => _accountBusy = true);
                  try {
                    await _clarifyConfirm(note: label);
                  } finally {
                    if (mounted) setState(() => _accountBusy = false);
                  }
                },
        ),
      _optionButton(
        label: 'I’m helping someone else',
        onPressed: _accountBusy
            ? null
            : () async {
                _pushUser('I’m helping someone else');
                setState(() => _accountBusy = true);
                try {
                  await _clarifyConfirm(note: 'Helping someone else');
                } finally {
                  if (mounted) setState(() => _accountBusy = false);
                }
              },
      ),
      _optionButton(
        label: 'I mistapped — change answer',
        onPressed: _accountBusy
            ? null
            : () {
                _pushUser('I mistapped — change answer');
                _clarifyChangeAnswer();
              },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final progress =
        (_displayStepNumber / _displayStepTotal).clamp(0.0, 1.0);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 4, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: GudGideBrandMark(
                      logoSize: 40,
                    ),
                  ),
                  ListenableBuilder(
                    listenable: widget.themeController,
                    builder: (context, _) {
                      return IconButton(
                        tooltip:
                            'Appearance: ${widget.themeController.label}',
                        onPressed: widget.themeController.cycle,
                        icon: AppIcon(widget.themeController.icon),
                      );
                    },
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _returning != null
                        ? 'Welcome back'
                        : _inWelcome
                            ? 'Welcome · ${_welcomeIndex + 1} of ${_welcomeBeats.length}'
                            : 'Step $_displayStepNumber of $_displayStepTotal',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  // Why: sign-in is one step — a progress bar would imply an
                  // intake the returning user is not doing.
                  if (_returning == null) ...[
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 6,
                        backgroundColor: scheme.outline.withValues(alpha: 0.25),
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                // Why: mount every welcome bubble (not viewport-lazy) for history + tests.
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < messages.length; i++)
                      _ChatBubble(
                        turn: messages[i],
                        lookingDown: false,
                        // Why: only the latest AI turn blinks/tracks gaze —
                        // many timers once flooded CanvasKit and flashed white.
                        animateAvatar:
                            messages[i].fromAi && i == messages.length - 1,
                        // Why: General (square) owns the whole onboarding arc.
                        // Agency only joins later in Chat when a topic needs it.
                        shape: BotShape.square,
                      ),
                  ],
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.38,
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  keyboardAwareGap(context, resting: 8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_inWelcome) ...[
                      if (welcomeBusy)
                        Text(
                          'gudgide is setting the scene…',
                          style: Theme.of(context).textTheme.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                    ] else if (_needsClarifyComposer) ...[
                      ..._retryActions(),
                      ..._clarifyQuickReplies(),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: ValueKey('clarify-composer-$_composerFieldEpoch'),
                              controller: _composer,
                              focusNode: _composerFocus,
                              // Why: keep the input enabled while busy — Flutter
                              // web can leave a disabled→re-enabled TextField
                              // non-interactive. Submit still early-returns.
                              textInputAction: TextInputAction.send,
                              decoration: InputDecoration(
                                hintText: _composerHint,
                              ),
                              onSubmitted: (_) => _submitAccountComposer(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ChatSendButton(
                            busy: _accountBusy,
                            onPressed:
                                _accountBusy ? null : _submitAccountComposer,
                          ),
                        ],
                      ),
                    ] else if (_needsAccountComposer) ...[
                      ..._accountQuickActions(),
                      if (_showAccountEmailChip) ...[
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              _gateStage == _AccessGateStage.awaitOtp
                                  ? 'Code for $_activeAccountEmail'
                                  : _gateStage == _AccessGateStage.password
                                      ? 'Creating account for $_activeAccountEmail'
                                      : 'Signing in as $_activeAccountEmail',
                              key: const ValueKey('account-email-chip'),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ),
                        ),
                      ],
                      // Why: AutofillGroup + username hint pairs the session
                      // email with the password field so the browser does not
                      // inject the last origin credential (often staff MFA).
                      AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (_isSecretStage &&
                                !_chatMode &&
                                _activeAccountEmail.isNotEmpty)
                              ExcludeSemantics(
                                child: Offstage(
                                  offstage: true,
                                  child: TextFormField(
                                    key: ValueKey(
                                      'autofill-username-$_activeAccountEmail',
                                    ),
                                    initialValue: _activeAccountEmail,
                                    readOnly: true,
                                    autofillHints: const [
                                      AutofillHints.username,
                                      AutofillHints.email,
                                    ],
                                  ),
                                ),
                              ),
                            Row(
                              children: [
                                Expanded(
                                  child: Builder(
                                    builder: (context) {
                                    // Why: soft-obscure on phones (native +
                                    // mobile web) so the OS never gets a
                                    // password InputType / type=password that
                                    // hides #+=. Desktop web keeps platform
                                    // obscure for password managers.
                                    final wantMask = _isSecretStage &&
                                        !_chatMode &&
                                        !_showSecret;
                                    final softMask =
                                        preferSoftPasswordObscure() &&
                                            wantMask;
                                    _composer.applySoftObscure(softMask);
                                    return TextField(
                                    key: ValueKey(
                                      'account-composer-$_composerFieldEpoch',
                                    ),
                                    controller: _composer,
                                    focusNode: _composerFocus,
                                    // Why: never disable for busy — web/iOS
                                    // re-enable can stick. Epoch Key remounts
                                    // after obscure clear.
                                    // Why: password steps are a secure
                                    // (obscured) box. Their keyboard is plain
                                    // text, not visiblePassword and not the
                                    // email keyboard, so @ and other symbols
                                    // are reachable. Chat mode is plain text
                                    // the user may read back.
                                    obscureText: wantMask && !softMask,
                                    autocorrect:
                                        _chatMode || !_isCredentialStage,
                                    enableSuggestions:
                                        !_isSecretStage || _chatMode,
                                    autofillHints: _passwordAutofillHints ??
                                        (_gateStage ==
                                                    _AccessGateStage.email ||
                                                _gateStage ==
                                                    _AccessGateStage
                                                        .signInEmail
                                            ? const [
                                                AutofillHints.email,
                                                AutofillHints.username,
                                              ]
                                            : null),
                                    // Why: never let iOS rewrite password
                                    // punctuation.
                                    smartDashesType:
                                        _isSecretStage && !_chatMode
                                            ? SmartDashesType.disabled
                                            : SmartDashesType.enabled,
                                    smartQuotesType:
                                        _isSecretStage && !_chatMode
                                            ? SmartQuotesType.disabled
                                            : SmartQuotesType.enabled,
                                    // Why: never TextInputType.name (iOS
                                    // NamePhonePad dialer). See
                                    // _composerKeyboardType.
                                    keyboardType: _composerKeyboardType(),
                                    textCapitalization:
                                        TextCapitalization.none,
                                    textInputAction: TextInputAction.send,
                                    decoration: InputDecoration(
                                      hintText: _composerHint,
                                      suffixIcon:
                                          _isSecretStage && !_chatMode
                                              ? IconButton(
                                                  tooltip: _showSecret
                                                      ? 'Hide password'
                                                      : 'Show password',
                                                  onPressed: () => setState(
                                                    () => _showSecret =
                                                        !_showSecret,
                                                  ),
                                                  icon: AppIcon(
                                                    _showSecret
                                                        ? GudgideIcon
                                                            .visibilityOff
                                                        : GudgideIcon
                                                            .visibilityOn,
                                                  ),
                                                )
                                              : null,
                                    ),
                                    onSubmitted: (_) =>
                                        _submitAccountComposer(),
                                  );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ChatSendButton(
                                  busy: _accountBusy,
                                  onPressed: _accountBusy
                                      ? null
                                      : _submitAccountComposer,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      ..._options(),
                    ],
                  ],
                ),
              ),
            ),
            // Why: the footer would sit as a dead band between the composer
            // and the keyboard; it returns when the keyboard closes.
            if (!isKeyboardOpen(context))
              LegalFooter(
                links: [
                  if (_showLogInLink)
                    TextButton(
                      onPressed: _accountBusy ? null : _logInFromOnboarding,
                      child: const Text('Log in'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// Log in is offered on every onboarding screen until the account exists,
  /// and not again once the user is already on a sign-in or confirmation step.
  bool get _showLogInLink =>
      !_accountCreated &&
      _returning == null &&
      _gateStage != _AccessGateStage.signIn &&
      _gateStage != _AccessGateStage.signInEmail &&
      _gateStage != _AccessGateStage.awaitOtp;

  void _logInFromOnboarding() {
    _pushUser('Log in');
    if (_inWelcome) {
      // Why: stop the scripted intro so it cannot keep adding messages after
      // the user has chosen to sign in; settle a message that was mid-typing.
      _welcomeTimer?.cancel();
      _setRevealPhase(_RevealPhase.text);
      _beginSignInFromLaunch();
      return;
    }
    _startSignInFromChat('');
  }

  List<Widget> _options() {
    if (step == 0) {
      switch (_gateStage) {
        case _AccessGateStage.aiConsent:
          return [
            FilledButton(
              onPressed:
                  _consentBusy ? null : () => _answerAiConsent(granted: true),
              child: const Text('I agree'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed:
                  _consentBusy ? null : () => _answerAiConsent(granted: false),
              child: const Text('I don’t agree'),
            ),
          ];
        case _AccessGateStage.location:
          return [
            FilledButton(
              onPressed: _locationBusy ? null : _requestLocation,
              child: Text(
                _locationBusy ? 'Finding you…' : 'Share my location',
              ),
            ),
            if (!kIsWeb) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _openLocationSettings,
                child: const Text('Open location settings'),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'Or choose your country yourself:',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _locationBusy
                  ? null
                  : () => _chooseCountryManually(
                        Corridor.uk,
                        'I’m in the United Kingdom',
                      ),
              child: const Text('I’m in the United Kingdom'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _locationBusy
                  ? null
                  : () => _chooseCountryManually(
                        Corridor.nigeria,
                        'I’m in Nigeria',
                      ),
              child: const Text('I’m in Nigeria'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _locationBusy
                  ? null
                  : () => _chooseCountryManually(
                        Corridor.nigeria,
                        'I’m somewhere else',
                      ),
              child: const Text('I’m somewhere else'),
            ),
          ];
        case _AccessGateStage.age:
          return [
            FilledButton(
              onPressed: _confirmLegalAge,
              child: const Text('Yes — I’m 18 or older'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _rejectLegalAge,
              child: const Text('No — I’m under 18'),
            ),
          ];
        case _AccessGateStage.blocked:
          return [
            Text(
              'gudgide is only for people 18 or older. You can still confirm if you mistapped.',
              style: Theme.of(context).textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _confirmLegalAge,
              child: const Text('Yes — I’m 18 or older'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _rejectLegalAge,
              child: const Text('No — I’m under 18'),
            ),
          ];
        case _AccessGateStage.firstName:
        case _AccessGateStage.lastName:
        case _AccessGateStage.email:
        case _AccessGateStage.confirmDetails:
        case _AccessGateStage.password:
        case _AccessGateStage.existingAccount:
        case _AccessGateStage.signIn:
        case _AccessGateStage.signInEmail:
        case _AccessGateStage.awaitOtp:
          return const [];
        case _AccessGateStage.vpn:
          if (widget.session.vpnLocked) {
            return [
              FilledButton(
                onPressed: _vpnCheckBusy ? null : _confirmNoVpn,
                child: Text(
                  _vpnCheckBusy ? 'Checking network…' : 'I turned off my VPN',
                ),
              ),
              OutlinedButton(
                onPressed: _vpnCheckBusy ? null : _continueVpnForAppReview,
                child: const Text('Continue for App Store review'),
              ),
            ];
          }
          return [
            FilledButton(
              onPressed: _vpnCheckBusy ? null : _confirmNoVpn,
              child: Text(
                _vpnCheckBusy
                    ? 'Checking network…'
                    : 'Yes — I’m not using a VPN',
              ),
            ),
          ];
        case _AccessGateStage.nationalities:
          final scheme = Theme.of(context).colorScheme;
          return [
            // Why: plain caption — not a control; stretch Column would otherwise
            // make bare Text sit in the same visual lane as full-width buttons.
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _selectedNationalities.isEmpty
                    ? 'Tap every nationality you hold'
                    : 'Selected: ${_selectedNationalities.map(IsoCountries.labelFor).join(', ')}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
            ...IsoCountries.suggested.take(6).map(
                  (c) {
                    final selected =
                        _selectedNationalities.contains(c.code);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: selected
                          ? FilledButton(
                              onPressed: () => _toggleNationality(c.code),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text('${c.label} ✓'),
                              ),
                            )
                          : OutlinedButton(
                              onPressed: () => _toggleNationality(c.code),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Text(c.label),
                              ),
                            ),
                    );
                  },
                ),
            // Why: Search sits above Continue so the CTA stays last after picks.
            OutlinedButton(
              onPressed: _addNationalityFromSearch,
              child: const Text('Search more countries'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _selectedNationalities.isEmpty
                  ? null
                  : _confirmNationalitiesSelection,
              child: const Text('Continue'),
            ),
          ];
        case _AccessGateStage.travelPassport:
          final codes = widget.session.nationalities.isNotEmpty
              ? widget.session.nationalities
              : _selectedNationalities.toList();
          final scheme = Theme.of(context).colorScheme;
          return [
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _selectedTravelPassports.isEmpty
                    ? 'Tap every passport you will travel with'
                    : 'Selected: ${_selectedTravelPassports.map(IsoCountries.labelFor).join(', ')}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
            ...codes.map((code) {
              final selected = _selectedTravelPassports.contains(code);
              final label = IsoCountries.labelFor(code);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: selected
                    ? FilledButton(
                        onPressed: () => _toggleTravelPassport(code),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text('$label ✓'),
                        ),
                      )
                    : OutlinedButton(
                        onPressed: () => _toggleTravelPassport(code),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(label),
                        ),
                      ),
              );
            }),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _selectedTravelPassports.isEmpty
                  ? null
                  : () => _applyTravelPassports(
                        _selectedTravelPassports.toList(),
                      ),
              child: const Text('Continue'),
            ),
          ];
        case _AccessGateStage.currentResidence:
          return [
            FilledButton(
              onPressed: _pickCurrentResidence,
              child: const Text('Search all countries'),
            ),
            const SizedBox(height: 8),
            ...IsoCountries.suggested.take(4).map(
                  (c) => _optionButton(
                    label: c.label,
                    onPressed: () => _applyCurrentResidence(c.code),
                  ),
                ),
          ];
        case _AccessGateStage.destinationConfirm:
          return [
            FilledButton(
              onPressed: _confirmUkDestination,
              child: const Text('United Kingdom (live)'),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _confirmNgDestination,
              child: const Text('Nigeria (live)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _pickDestinationCountry,
              child: const Text('Search all destinations'),
            ),
          ];
        case _AccessGateStage.destinationSoftGate:
          return [
            FilledButton(
              onPressed: _keepAccountForUnlaunchedDestination,
              child: const Text('Keep my account'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _beginDestinationNotifyEmail,
              child: const Text('Notify me by email'),
            ),
          ];
        case _AccessGateStage.destinationNotifyEmail:
          return [
            FilledButton(
              onPressed: _destinationBusy
                  ? null
                  : () => _submitDestinationNotifyEmail(_composer.text),
              child: _destinationBusy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save email & continue'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _destinationBusy
                  ? null
                  : _keepAccountForUnlaunchedDestination,
              child: const Text('Skip — keep my account'),
            ),
          ];
        case _AccessGateStage.clarifyProfile:
          // Composer + quick replies are rendered in the bottom pane.
          return const [];
        case _AccessGateStage.household:
        case _AccessGateStage.futureFamily:
          // Shown after Journey pin (step 2) — see below.
          return const [];
        case _AccessGateStage.corridor:
          final suggested = _locationFix?.inferredCorridor;
          final nigeriaPrimary = suggested != Corridor.uk;
          return [
            if (nigeriaPrimary)
              FilledButton(
                onPressed: () => _chooseLocation(
                  Corridor.nigeria,
                  'Guide me for Nigeria',
                ),
                child: const Text('Guide me for Nigeria'),
              )
            else
              OutlinedButton(
                onPressed: () => _chooseLocation(
                  Corridor.nigeria,
                  'Guide me for Nigeria',
                ),
                child: const Text('Guide me for Nigeria'),
              ),
            const SizedBox(height: 8),
            if (!nigeriaPrimary)
              FilledButton(
                onPressed: () => _chooseLocation(
                  Corridor.uk,
                  'Guide me for the UK',
                ),
                child: const Text('Guide me for the UK'),
              )
            else
              OutlinedButton(
                onPressed: () => _chooseLocation(
                  Corridor.uk,
                  'Guide me for the UK',
                ),
                child: const Text('Guide me for the UK'),
              ),
          ];
      }
    }
    if (step == 1) {
      final pathways = pathwaysForProfile(
        nationalities: widget.session.nationalities,
        destinationCountry: widget.session.destinationCountry,
      );
      return [
        ...pathways.map(
          (p) => _optionButton(
            label: p.labelForDestination(widget.session.destinationCountry),
            onPressed: () => _choosePathway(p),
          ),
        ),
        _optionButton(label: 'Go back', onPressed: _goBackToCorridor),
      ];
    }
    if (step == 2 && _selectingCitizenHelpPrimary) {
      return [
        ...GuideOptions.citizenHelpPrimaryFor(widget.session.destinationCountry)
            .map(
          (label) => _optionButton(
            label: label,
            onPressed: () => _chooseCitizenHelpPrimary(label),
          ),
        ),
        _optionButton(label: 'Go back', onPressed: _goBackToPathway),
      ];
    }
    if (step == 2 && _selectingCitizenHelpSecondary) {
      final primary = widget.session.citizenHelpFocus;
      return [
        ...GuideOptions.citizenHelpSecondaryFor(
                widget.session.destinationCountry)
            .where(
              (label) =>
                  label == 'That’s my main focus for now' || label != primary,
            )
            .map(
              (label) => _optionButton(
                label: label,
                onPressed: () => _chooseCitizenHelpSecondary(label),
              ),
            ),
        _optionButton(
          label: 'Go back',
          onPressed: () {
            _pushUser('Go back');
            widget.session.updateCitizenHelpFocus(
              clearPrimary: true,
              clearSecondary: true,
            );
            setState(() {
              _selectingCitizenHelpSecondary = false;
              _selectingCitizenHelpPrimary = true;
            });
            _pushAi(_citizenHelpPrimaryPrompt);
          },
        ),
      ];
    }
    if (step == 2 && _selectingJourneyPin) {
      return [
        ...GuideOptions.journeyPinsFor(widget.session.destinationCountry).map(
          (o) => _optionButton(
            label: o.label,
            onPressed: () => _chooseJourneyPin(o.id, o.label),
          ),
        ),
        _optionButton(label: 'Go back', onPressed: _goBackToReadiness),
      ];
    }
    if (step == 2 && _gateStage == _AccessGateStage.household) {
      return [
        for (final status in HouseholdStatus.values)
          _optionButton(
            label: status.label,
            onPressed: () => _chooseHousehold(status),
          ),
      ];
    }
    if (step == 2 && _gateStage == _AccessGateStage.futureFamily) {
      return [
        for (final value in FutureFamilySponsorship.values)
          _optionButton(
            label: value.label,
            onPressed: () => _chooseFutureFamily(value),
          ),
      ];
    }
    if (step == 2 &&
        (_gateStage == _AccessGateStage.firstName ||
            _gateStage == _AccessGateStage.lastName ||
            _gateStage == _AccessGateStage.email ||
            _gateStage == _AccessGateStage.confirmDetails ||
            _gateStage == _AccessGateStage.password ||
            _gateStage == _AccessGateStage.existingAccount ||
            _gateStage == _AccessGateStage.awaitOtp)) {
      return const [];
    }
    if (step == 2) {
      return [
        ...readinessOptions.map(
          (r) => _optionButton(
            label: r,
            onPressed: () => _chooseReadiness(r),
          ),
        ),
        _optionButton(
          label: 'Go back',
          onPressed: _needsCitizenHelp
              ? () {
                  _pushUser('Go back');
                  setState(() {
                    readiness = null;
                    _selectingCitizenHelpSecondary = true;
                    _selectingCitizenHelpPrimary = false;
                    _selectingJourneyPin = false;
                  });
                  widget.session.clearReadinessStage();
                  _pushAi(_citizenHelpSecondaryPrompt);
                }
              : _goBackToPathway,
        ),
      ];
    }
    return [
      FilledButton(
        onPressed: () async {
          final blocker = widget.session.onboardingBlocker;
          if (blocker != null) {
            // Why: name the missing step and put its controls back on screen
            // so the user is not stuck tapping Start exploring in a loop.
            _pushAi(_onboardingBlockerMessage(blocker));
            _recoverFromOnboardingBlocker(blocker);
            return;
          }
          if (pathway == null || readiness == null) {
            _pushAi(
              'Almost there. Choose your path and readiness below, then tap '
              'Start exploring again.',
            );
            setState(() {
              step = pathway == null ? 1 : 2;
              _gateStage = _AccessGateStage.corridor;
            });
            return;
          }
          final pin = (journeyEntryStageId ?? widget.session.journeyEntryStageId)
              ?.trim();
          if (pin == null || pin.isEmpty) {
            _pushAi(
              'One more step — tell us where you are in your Journey '
              '(Stage 1 is fine if you are just starting), then tap '
              'Start exploring again.',
            );
            setState(() {
              step = 2;
              _selectingJourneyPin = true;
              _gateStage = _AccessGateStage.corridor;
            });
            return;
          }
          widget.session.setJourneyEntryStageId(pin);
          widget.session.completeOnboarding(
            corridor: corridor,
            pathway: pathway!,
            readinessStage: readiness!,
          );
          if (!widget.session.onboardingComplete) {
            // Why: the blocker check above mirrors completeOnboarding, so this
            // should not happen. Log it so a future drift shows up in reports.
            debugPrint('onboarding.complete_refused: gate checks disagree');
            return;
          }
          // Why: persist so the next cold start restores past onboarding.
          final auth = _auth;
          if (auth is! AuthService) return;
          try {
            await auth.persistProfile(widget.session);
            await JourneyService().ensureSeeded(widget.session);
          } catch (e, st) {
            debugPrint('Persist onboardingComplete failed: $e\n$st');
          }
        },
        child: const Text('Start exploring gudgide'),
      ),
    ];
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({
    required this.turn,
    required this.lookingDown,
    required this.shape,
    this.animateAvatar = false,
  });

  final _ChatTurn turn;
  final bool lookingDown;
  final BotShape shape;
  final bool animateAvatar;

  @override
  Widget build(BuildContext context) {
    final chat = GudGideChatColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final isAi = turn.fromAi;

    if (!isAi) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Align(
          alignment: Alignment.centerRight,
          child: _textBubble(
            context,
            chat: chat,
            scheme: scheme,
            isAi: false,
            child: Text(
              turn.text,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: chat.onUserBubble,
                  ),
            ),
          ),
        ),
      );
    }

    final hasImage = turn.imageAsset != null;
    final showTyping = turn.phase == _RevealPhase.typing;
    final showImage = hasImage && turn.phase != _RevealPhase.typing;
    final showCaption = turn.phase == _RevealPhase.text;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          BotAvatar(
            shape: shape,
            lookingDown: lookingDown,
            size: 44,
            animate: animateAvatar,
            mood: BotSentiment.fromText(turn.text),
            trackGaze: animateAvatar,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (showTyping)
                  _textBubble(
                    context,
                    chat: chat,
                    scheme: scheme,
                    isAi: true,
                    child: const _TypingDots(),
                  ),
                if (showImage) ...[
                  _PhoneShareImage(asset: turn.imageAsset!),
                  if (showCaption) ...[
                    const SizedBox(height: 8),
                    _textBubble(
                      context,
                      chat: chat,
                      scheme: scheme,
                      isAi: true,
                      child: _aiBubbleBody(turn, chat.onAiBubble),
                    ),
                  ],
                ] else if (showCaption)
                  _textBubble(
                    context,
                    chat: chat,
                    scheme: scheme,
                    isAi: true,
                    child: _aiBubbleBody(turn, chat.onAiBubble),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _aiBubbleBody(_ChatTurn turn, Color color) {
    final text = AiMessageText(turn.text, color: color);
    if (turn.links.isEmpty) return text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        text,
        const SizedBox(height: 8),
        Wrap(
          spacing: 4,
          runSpacing: 0,
          children: [
            for (final link in turn.links)
              TextButton(
                style: TextButton.styleFrom(
                  // Why: default primary gold matches the AI bubble — links vanish.
                  foregroundColor: color,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: () async {
                  final uri = Uri.tryParse(link.url);
                  if (uri == null) return;
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                },
                child: Text(
                  link.label,
                  style: TextStyle(
                    color: color,
                    decoration: TextDecoration.underline,
                    decorationColor: color,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _textBubble(
    BuildContext context, {
    required GudGideChatColors chat,
    required ColorScheme scheme,
    required bool isAi,
    required Widget child,
  }) {
    return Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.88,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isAi ? chat.aiBubble : chat.userBubble,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(isAi ? 6 : 18),
          bottomRight: Radius.circular(isAi ? 18 : 6),
        ),
        border: Border.all(
          color: scheme.outline.withValues(alpha: isAi ? 0.2 : 0.12),
        ),
      ),
      child: child,
    );
  }
}

/// Soft phone-frame wrap so image shares feel sent from a device.
class _PhoneShareImage extends StatelessWidget {
  const _PhoneShareImage({required this.asset});

  final String asset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Shared photo from gudgide',
      image: true,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.84,
        ),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: scheme.outline.withValues(alpha: 0.28),
          ),
          boxShadow: [
            BoxShadow(
              color: scheme.shadow.withValues(alpha: 0.18),
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 2, 6, 8),
              child: Row(
                children: [
                  AppIcon(GudgideIcon.image, size: 16, color: scheme.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Photo',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: AspectRatio(
                aspectRatio: 4 / 3,
                child: Image.asset(
                  asset,
                  fit: BoxFit.cover,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (context, error, stack) {
                    return ColoredBox(
                      color: scheme.surfaceContainerHighest,
                      child: AppIcon(GudgideIcon.image, size: 40, color: scheme.outline),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypingDots extends StatefulWidget {
  const _TypingDots();

  @override
  State<_TypingDots> createState() => _TypingDotsState();
}

class _TypingDotsState extends State<_TypingDots>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _motionBound = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_motionBound) return;
    _motionBound = true;
    if (!MediaQuery.disableAnimationsOf(context)) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = GudGideChatColors.of(context).onAiBubble;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(3, (i) {
            final t = (_controller.value + i * 0.2) % 1.0;
            final lift = (1 - (t - 0.5).abs() * 2).clamp(0.0, 1.0);
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Transform.translate(
                offset: Offset(0, -3 * lift),
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.45 + 0.45 * lift),
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
