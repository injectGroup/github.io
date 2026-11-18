import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/guide_options.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/onboarding_conflicts.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/location_gate.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/services/vpn_risk_client.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/bot_presence.dart';
import 'package:gudgide/widgets/brand_mark.dart';
import 'package:gudgide/widgets/legal_footer.dart';
import 'package:gudgide/widgets/option_picker_screen.dart';
import 'package:url_launcher/url_launcher.dart';

enum _RevealPhase { typing, text, image }

/// Sequential hard gate, structured profile, pathway, then account.
/// Why: passport nationality is an explicit declaration; confirmation email
/// is pathway-aware.
/// Order: location → age → VPN → nationality → residence → destination →
/// corridor → pathway → readiness → journey pin → household → account → OTP.
enum _AccessGateStage {
  location,
  age,
  vpn,
  nationalities,
  travelPassport,
  currentResidence,
  destinationConfirm,
  corridor,
  /// Pause after a structured tap that conflicts with GPS / earlier answers.
  clarifyProfile,
  household,
  futureFamily,
  firstName,
  lastName,
  email,
  password,
  /// Email already registered; user retries password or switches email.
  existingAccount,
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
  });

  final SessionState session;
  final ThemeController themeController;
  final LocationGateClient? locationGate;
  final VpnRiskClient? vpnRiskClient;
  final AccountAuthClient? accountAuth;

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
    // Why: trust signal before location/age/VPN — company numbers + registry links.
    _WelcomeBeat(
      text: GudGideLegal.onboardingTrustMessage,
      links: GudGideLegal.registryVerifyLinks,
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
  bool _locationBusy = false;
  /// Why location last failed — drives “Open location settings” + copy.
  LocationAccessBlock? _locationBlock;
  bool _accountBusy = false;
  bool _revealComposerSecret = false;
  String _pendingFirstName = '';
  OnboardingConflict? _activeConflict;
  _AccessGateStage? _clarifyReturnStage;
  String? _pendingClarifyValue;
  final Set<String> _selectedNationalities = {};
  final _composer = TextEditingController();
  LocationFix? _locationFix;
  late final LocationGateClient _locationGate =
      widget.locationGate ?? GeolocatorLocationGate();
  late final VpnRiskClient _vpnRisk =
      widget.vpnRiskClient ?? CallableVpnRiskClient();
  late final AccountAuthClient _auth =
      widget.accountAuth ?? AuthService();
  final _rag = RagClient();
  bool _vpnCheckBusy = false;

  static const _accessGatePrompt =
      'Quick check before we start. We need your real location, a yes that you’re 18+, and a yes that you’re not on a VPN. Then we’ll ask you to declare your passport nationality and where you live.';

  bool get _needsAccountComposer =>
      _gateStage == _AccessGateStage.firstName ||
      _gateStage == _AccessGateStage.lastName ||
      _gateStage == _AccessGateStage.email ||
      _gateStage == _AccessGateStage.password ||
      _gateStage == _AccessGateStage.existingAccount ||
      _gateStage == _AccessGateStage.awaitOtp;

  bool get _composerIsSecretStage =>
      _gateStage == _AccessGateStage.password ||
      _gateStage == _AccessGateStage.existingAccount;

  bool get _composerHidesSecret =>
      _composerIsSecretStage && !_revealComposerSecret;

  bool get _needsClarifyComposer =>
      _gateStage == _AccessGateStage.clarifyProfile;

  bool get _needsComposer => _needsAccountComposer || _needsClarifyComposer;

  String? get _gpsIso =>
      OnboardingConflicts.isoFromCorridor(_locationFix?.inferredCorridor);

  List<String> get readinessOptions => GuideOptions.readinessFor(pathway);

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
      _scheduleWelcomeBeat(0);
    });
  }

  @override
  void dispose() {
    _welcomeTimer?.cancel();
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
      if (messages.isEmpty || messages.last.text != _accessGatePrompt) {
        messages.add(
          const _ChatTurn(
            fromAi: true,
            text: _accessGatePrompt,
            phase: _RevealPhase.text,
          ),
        );
      }
    });
    _scrollToEnd();
  }

  static const _citizenHelpPrimaryPrompt =
      'Holding British citizenship (or dual nationality) doesn’t mean you’re sorted — '
      'you might still need a job, a home, or help settling. What do you most need help with first?';

  static const _citizenHelpSecondaryPrompt =
      'Got it. Is there a second priority we should keep in mind, or is that your main focus for now?';

  String get _aiPromptForStep => switch (step) {
        1 => widget.session.holdsBritishCitizenship
            ? 'Nice. You hold British citizenship — citizen relocation is often the fit, but pick a visa route if that still applies. Either way, we’ll ask what you need help with next.'
            : 'Nice. I’m your gudgide AI companion. Which UK path are you aiming for?',
        2 => _selectingCitizenHelpPrimary
            ? _citizenHelpPrimaryPrompt
            : _selectingCitizenHelpSecondary
                ? _citizenHelpSecondaryPrompt
                : pathway == MigrationPathway.students
                    ? 'Where are you in your student journey right now?'
                    : pathway == MigrationPathway.workers
                        ? 'Where are you in your work journey right now?'
                        : pathway == MigrationPathway.britishCitizen
                            ? 'Where are you in this move right now?'
                            : 'What’s your main next step?',
        3 =>
          'You’re ready. Finish phone, address, and ID on Profile to unlock community chat — then explore Journey and Discover.',
        _ => _accessGatePrompt,
      };

  String _locationBlockMessage(LocationAccessBlock block) {
    switch (block) {
      case LocationAccessBlock.servicesDisabled:
        return 'Location Services is off on this device. Tap Open location settings, turn Location Services on, allow gudgide, switch off any VPN, then try again.';
      case LocationAccessBlock.permissionDeniedForever:
        return 'Location access for gudgide is blocked. Tap Open location settings → gudgide → Location, allow While Using, switch off any VPN, then try again.';
      case LocationAccessBlock.permissionDenied:
        return 'We need location permission to continue. Tap Share my location again for the system prompt, or Open location settings → gudgide → Location if you don’t see one.';
      case LocationAccessBlock.timedOut:
        return 'Permission may be fine, but we couldn’t get a GPS fix in time. Tap Open location settings to check Location Services, set a Simulator location if you’re testing, switch off any VPN, then try again.';
      case LocationAccessBlock.unavailable:
        return 'We need your location to continue. Turn location on, allow access, switch off any VPN, then try again.';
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
        // Why: denied-forever / services-off never re-prompts — open Settings now.
        final shouldAutoOpen = block == LocationAccessBlock.servicesDisabled ||
            block == LocationAccessBlock.permissionDeniedForever;
        if (shouldAutoOpen && !kIsWeb) {
          final opened =
              await _locationGate.openDeviceLocationSettings(block: block);
          if (mounted && opened) {
            _pushAi(
              'Opened your device settings. Allow Location for gudgide, then come back and tap Share my location.',
            );
          }
        }
        return;
      }
      final fix = result.fix!;
      widget.session.markLocationGranted();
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
      _pushAi(
        'We couldn’t read your location. Allow access and try again — and keep any VPN off.',
      );
      setState(() {
        _locationBlock = LocationAccessBlock.unavailable;
        _locationBusy = false;
      });
    }
  }

  void _confirmLegalAge() {
    // Why: keep Yes available after under-18 so users can correct a mistap.
    if (_gateStage != _AccessGateStage.age &&
        _gateStage != _AccessGateStage.blocked) {
      return;
    }
    widget.session.markLegalAgeConfirmed();
    final nextPrompt = widget.session.vpnLocked
        ? 'Thanks. We spotted a VPN — turn it off, then confirm below.'
        : 'Thanks. Confirm you’re not on a VPN so we can trust your real location.';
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
    final hidesSecret = stage == _AccessGateStage.password ||
        (stage == _AccessGateStage.existingAccount && !_looksLikeEmail(text));
    final display = hidesSecret ? '••••••••' : text;
    _composer.clear();
    setState(() {
      messages.add(_ChatTurn(fromAi: false, text: display));
      _accountBusy = true;
      _revealComposerSecret = false;
    });
    _scrollToEnd();

    try {
      // Why: explicit ifs — never fall through stages; each free-text turn
      // must produce an AI bubble even when Vertex is slow/offline.
      if (stage == _AccessGateStage.clarifyProfile) {
        await _onClarifyReply(text);
      } else if (stage == _AccessGateStage.firstName) {
        await _onFirstName(text);
      } else if (stage == _AccessGateStage.lastName) {
        await _onLastName(text);
      } else if (stage == _AccessGateStage.email) {
        await _onEmail(text);
      } else if (stage == _AccessGateStage.password) {
        await _onPassword(text);
      } else if (stage == _AccessGateStage.existingAccount) {
        await _onExistingAccountInput(text);
      } else if (stage == _AccessGateStage.awaitOtp) {
        await _onOtp(text);
      }
    } catch (e) {
      if (mounted) {
        _pushAi(
          'I hit a snag processing that ($e). Please try again — '
          'I’m still here to help with this step.',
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
        currentResidenceCountry: widget.session.currentResidenceCountry,
        destinationCountry: widget.session.destinationCountry,
        householdStatus: widget.session.householdStatus?.name,
        futureFamilySponsorship:
            widget.session.futureFamilySponsorship?.name,
        locationContextNote: widget.session.locationContextNote,
        history: _onboardingHistory,
        authEvent: authEvent,
      ),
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
      widget.session.updateStructuredProfile(
        travelPassportNationality: value,
        passportNationality: value,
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
        'Thanks for clarifying. You’re building a UK relocation journey with '
        'gudgide. Confirm your destination is the United Kingdom?',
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
        widget.session.travelPassportNationality = null;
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
        'No problem — which passport will you travel with? If you hold '
        'British citizenship, pick United Kingdom (GB) when you can.',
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
    final reply = await _askOnboarding(
      guidanceMessage,
      stage,
      authEvent: authEvent,
    );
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

  Future<void> _onFirstName(String name) async {
    // Why: LLM reasons freely; we advance ONLY when it returns a real name extract.
    final reply = await _askOnboarding(name, 'firstName');
    final aiText = reply.text.trim().isNotEmpty
        ? reply.text.trim()
        : 'I’m here — when you’re ready, what’s your first name?';
    final first = reply.extract?['firstName']?.trim() ?? '';
    final canAdvance = reply.stageComplete && first.length >= 2;
    if (!canAdvance) {
      _pushAi(aiText);
      return;
    }
    _pendingFirstName = first;
    setState(() => _gateStage = _AccessGateStage.lastName);
    _pushAi(aiText);
  }

  Future<void> _onLastName(String name) async {
    final reply = await _askOnboarding(name, 'lastName');
    final aiText = reply.text.trim().isNotEmpty
        ? reply.text.trim()
        : 'I’m here — when you’re ready, what’s your last name?';
    final last = reply.extract?['lastName']?.trim() ?? '';
    final canAdvance = reply.stageComplete && last.length >= 2;
    if (!canAdvance) {
      _pushAi(aiText);
      return;
    }
    final full = '${_pendingFirstName.trim()} $last'.trim();
    widget.session.patchProfile((p) => p.copyWith(fullLegalName: full));
    setState(() => _gateStage = _AccessGateStage.email);
    _pushAi(aiText);
  }

  Future<void> _onEmail(String email) async {
    final reply = await _askOnboarding(email, 'email');
    final aiText = reply.text.trim().isNotEmpty
        ? reply.text.trim()
        : 'I’m here — when you’re ready, what email should we use?';
    final value = reply.extract?['email']?.trim() ?? '';
    final canAdvance = reply.stageComplete && _looksLikeEmail(value);
    if (!canAdvance) {
      // Why: if the model still claims success on a bad address, prefer a clear retry.
      final attempt = value.isNotEmpty ? value : email.trim();
      final needsFormatHint =
          attempt.contains('@') && !_looksLikeEmail(attempt);
      _pushAi(
        needsFormatHint
            ? 'That doesn’t look like a full email address (needs something like name@example.com). What’s the email we should use?'
            : aiText,
      );
      return;
    }
    widget.session.patchProfile(
      (p) => p.copyWith(email: value.trim().toLowerCase()),
    );
    setState(() => _gateStage = _AccessGateStage.password);
    _pushAi(aiText);
  }

  Future<void> _onPassword(String password) async {
    if (password.length < 8) {
      _pushAi('Password must be at least 8 characters.');
      return;
    }
    final email = widget.session.profile.email.trim().toLowerCase();
    try {
      await _auth.registerWithEmailPassword(
        session: widget.session,
        email: email,
        password: password,
        fullLegalName: widget.session.profile.fullLegalName,
      );
      if (!mounted) return;
      await _afterRegisteredAccount();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        await _trySignInOrRecover(email: email, password: password);
        return;
      }
      final fallback = switch (e.code) {
        'invalid-email' =>
          'That email does not look valid. What’s the email we should use?',
        'weak-password' =>
          'Please choose a stronger password (at least 8 characters).',
        'operation-not-allowed' || 'configuration-not-found' =>
          'Email sign-up is not available right now. Please try again shortly.',
        _ =>
          'I could not create the account yet (${e.code}). Please try again.',
      };
      final text = await _narrateAuth(
        stage: 'password',
        guidanceMessage:
            'Account creation failed with Auth code ${e.code}. Explain the error and the next step. Never ask them to send you a password.',
        authEvent: {
          'outcome': 'register_failed',
          'code': e.code,
          'email': email,
        },
        fallback: fallback,
      );
      if (!mounted) return;
      if (e.code == 'invalid-email') {
        setState(() => _gateStage = _AccessGateStage.email);
      }
      _pushAi(text);
    } catch (e) {
      _pushAi(
        'I could not create the account yet: $e. Please try again.',
      );
    }
  }

  Future<void> _trySignInOrRecover({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.signInWithEmailPassword(
        session: widget.session,
        email: email,
        password: password,
      );
      if (!mounted) return;
      await _afterSignedInExistingAccount();
    } on FirebaseAuthException catch (e) {
      if (_isWrongPasswordCode(e.code)) {
        if (!mounted) return;
        setState(() => _gateStage = _AccessGateStage.existingAccount);
        final text = await _narrateAuth(
          stage: 'existingAccount',
          guidanceMessage:
              'This email is already registered but the password did not match. '
              'Ask them to enter the correct password for this account, or type a '
              'different email to create a new account.',
          authEvent: {
            'outcome': 'wrong_password',
            'email': email,
          },
          fallback:
              'That email is already registered, but this password didn’t match. '
              'Enter the correct password, or type a different email to sign up.',
        );
        if (!mounted) return;
        _pushAi(text);
        return;
      }
      final text = await _narrateAuth(
        stage: 'existingAccount',
        guidanceMessage:
            'Sign-in failed with Auth code ${e.code} after the email was already '
            'registered. Explain the error and offer retry password or a new email.',
        authEvent: {
          'outcome': 'sign_in_failed',
          'code': e.code,
          'email': email,
        },
        fallback:
            'I couldn’t sign you in (${e.code}). Try the correct password, or '
            'use a different email to create a new account.',
      );
      if (!mounted) return;
      setState(() => _gateStage = _AccessGateStage.existingAccount);
      _pushAi(text);
    } catch (e) {
      if (!mounted) return;
      setState(() => _gateStage = _AccessGateStage.existingAccount);
      _pushAi(
        'I couldn’t sign you in: $e. Try the correct password, or use a '
        'different email to create a new account.',
      );
    }
  }

  Future<void> _onExistingAccountInput(String text) async {
    final email = widget.session.profile.email.trim().toLowerCase();

    // New email → finish signup on that address after they set a password.
    if (_looksLikeEmail(text)) {
      final reply = await _askOnboarding(
        text,
        'existingAccount',
        authEvent: {
          'outcome': 'user_offered_email',
          'previousEmail': email,
        },
      );
      final nextEmail =
          (reply.extract?['email']?.trim().toLowerCase() ?? text.trim().toLowerCase());
      final intent = reply.extract?['intent']?.trim() ?? '';
      final switchOk = reply.stageComplete &&
          _looksLikeEmail(nextEmail) &&
          (intent.isEmpty || intent == 'switchEmail' || intent == 'continue');
      if (!switchOk) {
        _pushAi(
          reply.text.trim().isNotEmpty
              ? reply.text.trim()
              : 'Please type a full email like name@example.com, or enter the '
                  'password for $email.',
        );
        return;
      }
      if (nextEmail == email) {
        _pushAi(
          reply.text.trim().isNotEmpty
              ? reply.text.trim()
              : 'That’s the same email that’s already registered. Enter the '
                  'correct password, or a different email to create a new account.',
        );
        return;
      }
      widget.session.patchProfile((p) => p.copyWith(email: nextEmail));
      setState(() => _gateStage = _AccessGateStage.password);
      _pushAi(
        reply.text.trim().isNotEmpty
            ? reply.text.trim()
            : 'Got it — we’ll use $nextEmail. Create a password (at least 8 '
                'characters). Your details are secure.',
      );
      return;
    }

    // Password retry — never send the secret to the LLM. Too-short input is
    // described by a fixed event instead of echoing what the user typed.
    if (text.length < 8) {
      final reply = await _askOnboarding(
        'User entered a password shorter than 8 characters for an existing account. Ask them to re-enter the password.',
        'existingAccount',
        authEvent: {
          'outcome': 'wrong_password',
          'email': email,
        },
      );
      _pushAi(
        reply.text.trim().isNotEmpty
            ? reply.text.trim()
            : 'Enter the correct password for $email (at least 8 characters), '
                'or type a different email to create a new account.',
      );
      return;
    }

    try {
      await _auth.signInWithEmailPassword(
        session: widget.session,
        email: email,
        password: text,
      );
      if (!mounted) return;
      await _afterSignedInExistingAccount();
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      final textOut = await _narrateAuth(
        stage: 'existingAccount',
        guidanceMessage: _isWrongPasswordCode(e.code)
            ? 'Password retry failed. Ask again for the correct password or a different email.'
            : 'Sign-in failed with Auth code ${e.code}. Explain and offer password retry or a new email.',
        authEvent: {
          'outcome': _isWrongPasswordCode(e.code)
              ? 'wrong_password'
              : 'sign_in_failed',
          'code': e.code,
          'email': email,
        },
        fallback:
            'That password still didn’t work for $email. Try again, or type a '
            'different email to sign up.',
      );
      if (!mounted) return;
      _pushAi(textOut);
    } catch (e) {
      _pushAi(
        'I couldn’t sign you in: $e. Try the correct password, or a different email.',
      );
    }
  }

  Future<void> _afterRegisteredAccount() async {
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
    setState(() => _gateStage = _AccessGateStage.awaitOtp);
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
    if (widget.session.deletionCancelledThisSession && mounted) {
      widget.session.deletionCancelledThisSession = false;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account deletion cancelled. Your account stays active.',
          ),
        ),
      );
    }
    final text = await _narrateAuth(
      stage: 'accountAuth',
      guidanceMessage: verified
          ? 'User signed in successfully to an existing verified account. '
              'Tell them they are signed in and we continue onboarding.'
          : 'User signed in successfully but email is not verified yet. '
              'Tell them they are signed in and must enter the email confirmation number.',
      authEvent: {
        'outcome': 'signed_in',
        'email': email,
        'emailVerified': verified ? 'true' : 'false',
      },
      fallback: verified
          ? 'Welcome back — you’re signed in. Let’s keep going with your guide.'
          : 'Welcome back — you’re signed in. Enter the confirmation number from your email next.',
    );
    if (!mounted) return;

    if (verified) {
      setState(() {
        step = 3;
        _gateStage = _AccessGateStage.corridor;
      });
      _pushAi('$text $_aiPromptForStep');
      return;
    }

    final debugCode = await _auth.sendRegistrationOtp(widget.session);
    if (!mounted) return;
    setState(() => _gateStage = _AccessGateStage.awaitOtp);
    _pushAi(
      debugCode == null
          ? text
          : '$text (Dev preview code: $debugCode)',
    );
  }

  Future<void> _onOtp(String code) async {
    final normalized = normalizeRegistrationOtp(code);
    if (normalized == null) {
      final text = await _narrateAuth(
        stage: 'awaitOtp',
        guidanceMessage:
            'The user sent something that is not a 6-digit confirmation number. '
            'Ask them to type only the digits from the email.',
        authEvent: {
          'outcome': 'otp_invalid',
          'email': widget.session.profile.email,
        },
        fallback:
            'That doesn’t look like the 6-digit confirmation number from your '
            'email. Type just the digits and try again.',
      );
      if (!mounted) return;
      _pushAi(text);
      return;
    }

    final ok = await _auth.verifyRegistrationOtp(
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
    // Why: pathway already chosen — finish onboarding handoff after email confirm.
    setState(() {
      step = 3;
      _gateStage = _AccessGateStage.corridor;
    });
    _pushAi('$text $_aiPromptForStep');
  }

  bool _looksLikeEmail(String value) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value.trim());

  String get _composerHint => switch (_gateStage) {
        _AccessGateStage.clarifyProfile =>
          'Explain the mismatch, or ask a question…',
        _AccessGateStage.firstName => 'Type your first name…',
        _AccessGateStage.lastName => 'Type your last name…',
        _AccessGateStage.email => 'Type your email…',
        _AccessGateStage.password => 'Type your password…',
        _AccessGateStage.existingAccount =>
          'Correct password, or a different email…',
        _AccessGateStage.awaitOtp => 'Type the email code…',
        _ => 'Type your reply…',
      };

  void _rejectLegalAge() {
    if (_gateStage != _AccessGateStage.age &&
        _gateStage != _AccessGateStage.blocked) {
      return;
    }
    widget.session.markLegalAgeRejected();
    const blockedText =
        'Thanks for being honest. gudgide is only for people 18 or older. '
        'If you chose that by mistake, tap “Yes — I’m 18 or older” below to continue.';
    // Why: age block is a hard stop — force sad lips even without keyword hits.
    BotPresence.maybeOf(context)?.setMood(BotMood.sad);
    setState(() {
      messages.add(const _ChatTurn(fromAi: false, text: 'No — I’m under 18'));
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
                'your IP country). Turn off any VPN or proxy, then tap below to recheck.'
            : 'We detected a VPN or proxy on this connection. Turn it off, then '
                'tap below so we can recheck before continuing.',
      );
      return;
    }
    widget.session.setVpnLocked(false);
    widget.session.markVpnAttestedClear();
    if (wasLocked) {
      _pushAi('Great — VPN looks clear now. Continuing…');
    }
    setState(() {
      _selectedNationalities.clear();
      _gateStage = _AccessGateStage.nationalities;
    });
    _pushAi(
      'Got it. What nationalities do you currently hold? '
      'Select all that apply — dual citizens included.',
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
      await _applyTravelPassport(codes.first, announce: false);
      return;
    }
    setState(() => _gateStage = _AccessGateStage.travelPassport);
    _pushAi(
      'Thanks. Which passport will you use to travel for this journey? '
      'If you hold British citizenship, UK border rules generally require a '
      'British passport (or Certificate of Entitlement).',
    );
  }

  Future<void> _applyTravelPassport(
    String code, {
    bool announce = true,
  }) async {
    final upper = code.trim().toUpperCase();
    if (announce) {
      if (_gateStage != _AccessGateStage.travelPassport &&
          _gateStage != _AccessGateStage.nationalities) {
        return;
      }
      _pushUser(IsoCountries.labelFor(upper));
    }
    final conflict = OnboardingConflicts.travelPassportVsBritishCitizenship(
      nationalities: widget.session.nationalities.isNotEmpty
          ? widget.session.nationalities
          : _selectedNationalities,
      travelPassportIso: upper,
    );
    widget.session.updateStructuredProfile(
      nationalities: widget.session.nationalities.isNotEmpty
          ? null
          : (_selectedNationalities.toList()..sort()),
      travelPassportNationality: upper,
      passportNationality: upper,
    );
    if (conflict != null) {
      _pendingClarifyValue = upper;
      _clarifyReturnStage = _AccessGateStage.travelPassport;
      await _beginClarify(
        OnboardingConflict(
          field: conflict.field,
          chosenValue: conflict.chosenValue,
          chosenLabel: IsoCountries.labelFor(upper),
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
    _pushAi(
      'You’re building a UK relocation journey with gudgide. Confirm your destination is the United Kingdom?',
    );
  }

  void _confirmUkDestination() {
    if (_gateStage != _AccessGateStage.destinationConfirm) return;
    _pushUser('United Kingdom');
    widget.session.updateStructuredProfile(
      destinationCountry: kUkDestinationCountryCode,
    );
    final suggested = _locationFix?.inferredCorridor;
    setState(() => _gateStage = _AccessGateStage.corridor);
    if (suggested == null) {
      _pushAi(
        'Confirmed. Which guide market should we use for content and payments — Nigeria or the United Kingdom? (This is not your nationality.)',
      );
    } else {
      _pushAi(
        'Confirmed. Which guide market should we use (${suggested == Corridor.nigeria ? 'Nigeria' : 'United Kingdom'} suggested from location)? This sets content and payments — not your nationality.',
      );
    }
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
    _pushUser(value.label);
    widget.session.updateGuide(corridor: corridor, pathway: value);
    // Why: GB / dual holders still need job/housing help — branch before readiness.
    final needsCitizenHelp = widget.session.holdsBritishCitizenship;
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
    setState(() => _gateStage = _AccessGateStage.firstName);
    _pushAi(
      'Got it. Let’s create your account. What’s your first name?',
    );
  }

  void _chooseFutureFamily(FutureFamilySponsorship value) {
    if (_gateStage != _AccessGateStage.futureFamily) return;
    _pushUser(value.label);
    widget.session.updateStructuredProfile(futureFamilySponsorship: value);
    setState(() => _gateStage = _AccessGateStage.firstName);
    _pushAi(
      'Perfect. Let’s create your account. What’s your first name?',
    );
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
                    _inWelcome
                        ? 'Welcome · ${_welcomeIndex + 1} of ${_welcomeBeats.length}'
                        : 'Step $_displayStepNumber of $_displayStepTotal',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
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
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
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
                      ..._clarifyQuickReplies(),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _composer,
                              enabled: !_accountBusy,
                              textInputAction: TextInputAction.send,
                              decoration: InputDecoration(
                                hintText: _composerHint,
                              ),
                              onSubmitted: (_) => _submitAccountComposer(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'Send',
                            style: IconButton.styleFrom(
                              foregroundColor:
                                  Theme.of(context).colorScheme.onPrimary,
                            ),
                            onPressed:
                                _accountBusy ? null : _submitAccountComposer,
                            icon: _accountBusy
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimary,
                                    ),
                                  )
                                : const AppIcon(GudgideIcon.send),
                          ),
                        ],
                      ),
                    ] else if (_needsAccountComposer) ...[
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _composer,
                              enabled: !_accountBusy,
                              // Why: existingAccount accepts a password retry OR a
                              // new email; it stays masked by default and the eye
                              // toggle reveals it so an address is still checkable.
                              obscureText: _composerHidesSecret,
                              autocorrect: !_composerIsSecretStage &&
                                  _gateStage != _AccessGateStage.email,
                              enableSuggestions: !_composerIsSecretStage,
                              // Why: TextInputType.visiblePassword maps to an
                              // ASCII-only keyboard (Android: no symbol keys;
                              // iOS: digits/symbols hidden behind 123), and
                              // emailAddress/name hide most punctuation. The plain
                              // text keyboard + obscureText is the standard
                              // password field and keeps @ and symbols reachable.
                              keyboardType: _composerIsSecretStage
                                  ? TextInputType.text
                                  : _gateStage == _AccessGateStage.email
                                      ? TextInputType.emailAddress
                                      : _gateStage == _AccessGateStage.awaitOtp
                                          ? TextInputType.number
                                          : TextInputType.name,
                              textCapitalization: TextCapitalization.none,
                              textInputAction: TextInputAction.send,
                              decoration: InputDecoration(
                                hintText: _composerHint,
                                suffixIcon: _composerIsSecretStage
                                    ? IconButton(
                                        tooltip: _revealComposerSecret
                                            ? 'Hide password'
                                            : 'Show password',
                                        onPressed: () => setState(
                                          () => _revealComposerSecret =
                                              !_revealComposerSecret,
                                        ),
                                        icon: AppIcon(
                                          _revealComposerSecret
                                              ? GudgideIcon.visibilityOff
                                              : GudgideIcon.visibilityOn,
                                        ),
                                      )
                                    : null,
                              ),
                              onSubmitted: (_) => _submitAccountComposer(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filled(
                            tooltip: 'Send',
                            // Why: filled uses primary gold — onPrimary (cream/
                            // white) keeps the send glyph readable in light mode.
                            style: IconButton.styleFrom(
                              foregroundColor:
                                  Theme.of(context).colorScheme.onPrimary,
                            ),
                            onPressed:
                                _accountBusy ? null : _submitAccountComposer,
                            icon: _accountBusy
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onPrimary,
                                    ),
                                  )
                                : const AppIcon(GudgideIcon.send),
                          ),
                        ],
                      ),
                    ] else ...[
                      ..._options(),
                    ],
                  ],
                ),
              ),
            ),
            const LegalFooter(),
          ],
        ),
      ),
    );
  }

  List<Widget> _options() {
    if (step == 0) {
      switch (_gateStage) {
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
        case _AccessGateStage.password:
        case _AccessGateStage.existingAccount:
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
          return [
            ...codes.map(
              (code) => _optionButton(
                label: IsoCountries.labelFor(code),
                onPressed: () => _applyTravelPassport(code),
              ),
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
              child: const Text('United Kingdom'),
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
      final pathways = pathwaysForNationalities(widget.session.nationalities);
      return [
        ...pathways.map(
          (p) => _optionButton(
            label: p.label,
            onPressed: () => _choosePathway(p),
          ),
        ),
        _optionButton(label: 'Go back', onPressed: _goBackToCorridor),
      ];
    }
    if (step == 2 && _selectingCitizenHelpPrimary) {
      return [
        ...GuideOptions.citizenHelpPrimary.map(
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
        ...GuideOptions.citizenHelpSecondary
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
        ...GuideOptions.journeyPins.map(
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
          onPressed: widget.session.holdsBritishCitizenship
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
          widget.session.completeOnboarding(
            corridor: corridor,
            pathway: pathway!,
            readinessStage: readiness!,
          );
          if (!widget.session.onboardingComplete) return;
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
