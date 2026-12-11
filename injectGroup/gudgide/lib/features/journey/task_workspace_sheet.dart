import 'package:gudgide/widgets/validated_text_field.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/ai_message_format.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/journey_act_contracts.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_chat_document_attach.dart';
import 'package:gudgide/features/journey/journey_collect_fields.dart';
import 'package:gudgide/features/journey/journey_form_reveal.dart';
import 'package:gudgide/features/journey/journey_known_profile.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_opening_script.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/journey/journey_proof.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/workspace/workspace_action_card.dart';
import 'package:gudgide/features/workspace/workspace_document_capture.dart';
import 'package:gudgide/features/workspace/workspace_document_pickers.dart';
import 'package:gudgide/features/workspace/workspace_document_scan_flow.dart';
import 'package:gudgide/services/ai_usage_service.dart';
import 'package:gudgide/services/bot_sentiment.dart';
import 'package:gudgide/services/ai_resource_steps_store.dart';
import 'package:gudgide/services/composer_draft_store.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/features/chat/ai_reply_report_sheet.dart';
import 'package:gudgide/services/member_report_service.dart';
import 'package:gudgide/widgets/ai_consent_gate.dart';
import 'package:gudgide/widgets/ai_message_text.dart';
import 'package:gudgide/widgets/ai_checklist_steps.dart';
import 'package:gudgide/widgets/ai_resource_steps.dart';
import 'package:gudgide/widgets/app_action_chips.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/bot_presence.dart';
import 'package:gudgide/widgets/chat_send_button.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';
import 'package:gudgide/widgets/scroll_reveal_header.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'dart:convert';

enum _CompanionRevealPhase { typing, text }

/// Journey companion is always the Agency (circle) bot — never preferredCompanion.
const BotShape _kJourneyBotShape = BotShape.circle;

/// Focused workspace for one Journey task (learn / submit / advisor + companion).
class TaskWorkspaceSheet extends StatefulWidget {
  const TaskWorkspaceSheet({
    super.key,
    required this.session,
    required this.task,
    required this.journeyService,
    this.isBackfill = false,
    this.embedded = false,
    this.hideSheetHeader = false,
    this.onEmbeddedClose,
    this.onEmbeddedStepCompleted,
  });

  final SessionState session;
  final JourneyTaskState task;
  final JourneyService journeyService;
  final bool isBackfill;

  /// When true, lives inside Guided path shell (no Navigator.pop on close).
  final bool embedded;

  /// Guided chrome owns escape — hide AppSheetHeader Back/Close.
  final bool hideSheetHeader;

  /// Embedded: member left without completing (or after complete).
  final VoidCallback? onEmbeddedClose;

  /// Embedded: verify/briefing succeeded this open — Guided may celebrate.
  final ValueChanged<bool>? onEmbeddedStepCompleted;

  /// Returns `true` when submit succeeded (Journey confetti / Trailblazer prompt).
  static Future<bool?> open(
    BuildContext context, {
    required SessionState session,
    required JourneyTaskState task,
    required JourneyService journeyService,
    bool isBackfill = false,
  }) {
    // Why: Flutter 3.50+ defaults useSafeArea to false and strips
    // MediaQuery.padding.top on the sheet — the inner SafeArea then no-ops
    // and Back/title sit under the Dynamic Island / status bar.
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: TaskWorkspaceSheet(
          session: session,
          task: task,
          journeyService: journeyService,
          isBackfill: isBackfill,
        ),
      ),
    );
  }

  /// Full-screen Guided path host — same sheet body, no modal chrome.
  ///
  /// Returns `true` when the member completed verify/briefing this open.
  static Future<bool?> openFullscreen(
    BuildContext context, {
    required SessionState session,
    required JourneyTaskState task,
    required JourneyService journeyService,
    bool isBackfill = false,
  }) {
    return Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        fullscreenDialog: true,
        builder: (ctx) => TaskWorkspaceSheet(
          session: session,
          task: task,
          journeyService: journeyService,
          isBackfill: isBackfill,
        ),
      ),
    );
  }

  @override
  State<TaskWorkspaceSheet> createState() => _TaskWorkspaceSheetState();
}

class _TaskWorkspaceSheetState extends State<TaskWorkspaceSheet>
    with WidgetsBindingObserver {
  late final TextEditingController _text;
  late final TextEditingController _companionInput;
  late final TextEditingController _tier2Ref;
  late final FocusNode _companionFocus;
  String? _fileUrl;
  String? _trackChoice;
  bool _busy = false;
  bool _companionBusy = false;
  /// Why: attach runs capture sheets while Reply here stays editable.
  bool _attachBusy = false;
  bool _companionOpen = false;

  /// Why: learn auto-complete + Finish briefing must not double-submit.
  bool _learnCompleting = false;

  /// Why: learn verify stays in-sheet; Journey confetti keys off this when the
  /// member exits (Back / Close / drag) after a successful finish this open.
  bool _learnCompletedThisOpen = false;

  /// Why: submit/calculator/file stay open after verify — confetti keys off exit.
  bool _submissionCompletedThisOpen = false;

  /// Why: one Workspace Notes handoff per open when the member saves a draft.
  bool _workspaceNoteHandedOff = false;

  /// Why: a finished briefing is final; only the companion (member says they
  /// made a mistake / want to re-edit) unlocks Finish briefing for one more
  /// submit. Local to this open — stored status stays verified until re-finish.
  bool _briefingReopened = false;

  /// Why: submit/advisor/calculator CTA stays gray until companion finishes
  /// (stageComplete / draft) — including “already done” early unlocks.
  bool _companionProcessReady = false;

  /// Why: Draft is opt-in after Report — expand only when the member taps.
  bool _draftExpanded = false;

  /// History index whose bubble owns the Draft link / inline editor.
  int _draftAnchorIndex = -1;

  String? _error;
  List<Map<String, String>> _companionAppActions = const [];
  List<WorkspaceAiAction> _workspaceActions = const [];
  final _rag = RagClient();
  final _memberReports = MemberReportService();
  final _history = <Map<String, String>>[];

  StreamSubscription<Map<String, dynamic>?>? _aiUsageSub;
  Map<String, dynamic>? _aiUsage;
  String? _dismissedAiUsageNoticeKey;

  /// Index in [_history] currently revealing (typing → text), like onboarding.
  int _revealingIndex = -1;
  _CompanionRevealPhase _revealPhase = _CompanionRevealPhase.text;
  Timer? _revealTimer;
  Timer? _formDraftSyncTimer;
  Timer? _formPersistTimer;
  Timer? _companionPersistTimer;
  bool _reduceMotion = false;

  /// Last form draft text included in a companion ask (detect member edits).
  String _formDraftSentToCompanion = '';

  /// Last form text written to Firestore as an unsaved draft.
  String _formDraftPersisted = '';

  String get _companionDraftKey =>
      ComposerDraftStore.keyJourneyReply(widget.task.id);

  JourneyTaskDef get def => widget.task.def;

  /// Facts already volunteered on other Journey steps — for no-repeat openings.
  Map<String, String> get _knownProfile => knownRelocationHintsFromJourney(
        widget.session.journey,
        excludeTaskId: widget.task.id,
      );

  /// First companion chat in the whole Journey may welcome once; later steps cold-open.
  bool get _isFirstJourneyCompanion => !journeyHasPriorCompanionChat(
        widget.session.journey,
        excludeTaskId: widget.task.id,
      );

  bool get _isLearnBriefing =>
      def.kind == JourneyTaskKind.learn && !widget.isBackfill;

  /// Verified learn briefing that the companion has not reopened.
  bool get _learnFinalised =>
      _isLearnBriefing &&
      widget.task.status == JourneyTaskStatus.verified &&
      !_briefingReopened;

  /// Submitted/verified (or completed this open) — CTA gray; form may stay visible.
  bool get _submissionStepDone =>
      _submissionCompletedThisOpen ||
      widget.task.status == JourneyTaskStatus.verified ||
      widget.task.status == JourneyTaskStatus.selfAttested ||
      widget.task.status == JourneyTaskStatus.submitted;

  /// Shared draft body or file (AI-filled and/or member-edited).
  bool get _hasDraftContent =>
      _text.text.trim().isNotEmpty ||
      (_fileUrl?.trim().isNotEmpty ?? false);

  /// Permanent Draft text beside Report on submit-like steps.
  bool get _draftLinkVisible => _hasSubmissionForm;

  /// Inline Draft editor currently open under the bubble the member tapped.
  bool get _revealSubmissionForm =>
      _draftLinkVisible && _draftExpanded;

  final GlobalKey _submissionFormKey = GlobalKey();

  /// Local view of act-contract milestone status from companion extracts.
  String? _actMilestoneStatus;

  /// Companion finished this step — only real signals unlock Submit.
  ///
  /// Why: chat prose alone must not unlock Submit; need stageComplete and/or
  /// extract.autofillText. Draft link stays always visible so they can open it.
  /// Act-contract steps also require booked/done (server strips early complete).
  bool _processReadyFromReply({
    required bool stageComplete,
    String? autofill,
  }) {
    final contract = journeyActContractFor(widget.task.id);
    if (contract != null) {
      return stageComplete && _actGateSatisfied;
    }
    final draft = autofill?.trim() ?? '';
    return stageComplete || draft.isNotEmpty;
  }

  bool get _actGateSatisfied {
    final contract = journeyActContractFor(widget.task.id);
    if (contract == null) return true;
    return journeyActMilestoneSatisfied(_actMilestoneStatus);
  }

  void _ingestActMilestoneFromReply(RagReply reply) {
    final contract = journeyActContractFor(widget.task.id);
    if (contract == null) return;
    final raw = reply.extract?['relocationMilestones'];
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          final item = decoded[contract.milestoneKey];
          if (item is Map) {
            final status = '${item['status'] ?? ''}'.trim();
            if (status.isNotEmpty) {
              _actMilestoneStatus = status;
            }
          }
        }
      } catch (_) {
        // Why: older stringified maps are non-JSON — fall through to stageComplete.
      }
    }
    if (reply.stageComplete && !journeyActMilestoneSatisfied(_actMilestoneStatus)) {
      // Why: server only allows stageComplete when gate passed.
      _actMilestoneStatus = 'booked';
    }
  }

  /// Apply extract autofill, or salvage a Suggested draft block the client
  /// already appended after a real autofill payload.
  String? _resolveAndApplyAutofill({
    required String modelText,
    String? autofillFromReply,
  }) {
    var autofill = autofillFromReply?.trim();
    if (autofill == null || autofill.isEmpty) {
      autofill = companionSuggestedDraftFromText(modelText);
    }
    if (autofill != null && autofill.isNotEmpty) {
      _applyAutofillFromCompanion(autofill);
    }
    return autofill;
  }

  /// Mark process ready for Submit; Draft stays collapsed until the member taps.
  void _markCompanionProcessReady() {
    _companionProcessReady = true;
  }

  void _toggleDraftExpanded(int index) {
    setState(() {
      if (_draftExpanded && _draftAnchorIndex == index) {
        _draftExpanded = false;
      } else {
        _draftAnchorIndex = index;
        _draftExpanded = true;
      }
    });
    if (_draftExpanded) {
      _scrollSubmissionFormIntoView();
    }
  }

  void _scrollSubmissionFormIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_revealSubmissionForm) return;
      final ctx = _submissionFormKey.currentContext;
      if (ctx == null) return;
      final reduceMotion = MediaQuery.disableAnimationsOf(context);
      Scrollable.ensureVisible(
        ctx,
        duration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    });
  }


  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _aiUsageSub = AiUsageService().watchUsage().listen((usage) {
      if (!mounted) return;
      setState(() => _aiUsage = usage);
    });
    _text = TextEditingController(text: widget.task.submissionText);
    _formDraftSentToCompanion = widget.task.submissionText.trim();
    _formDraftPersisted = widget.task.submissionText;
    _companionInput = TextEditingController();
    _tier2Ref = TextEditingController(
      text: widget.task.externalConfirmationRef,
    );
    _companionFocus = FocusNode(debugLabel: 'journey_reply_here');
    _fileUrl = widget.task.attachedFileUrl.isEmpty
        ? null
        : widget.task.attachedFileUrl;
    _trackChoice = def.setsTrackValue;
    // Why: reopen with a prior draft/file / done status means process was ready
    // — Draft link can appear; stay collapsed until the member taps.
    _companionProcessReady =
        widget.task.submissionText.trim().isNotEmpty ||
        widget.task.attachedFileUrl.trim().isNotEmpty ||
        widget.task.status == JourneyTaskStatus.verified ||
        widget.task.status == JourneyTaskStatus.submitted;
    _draftExpanded = false;
    // Why: companion must learn about form edits even when chat is idle.
    _text.addListener(_onFormDraftChanged);
    _companionInput.addListener(_onCompanionDraftChanged);
    // Why: companion opens immediately; local welcome at most once per Journey.
    _companionOpen = true;
    _restoreCompanionHistory();
    _healEmptyDraftFromClaimHistory();
    unawaited(_restoreCompanionComposerDraft());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reduceMotion = MediaQuery.disableAnimationsOf(context);
      // Why: first open plays lean local beats (or none), then LLM hosts.
      if (widget.task.companionHistory.isEmpty && _history.isEmpty) {
        _startOpeningReveal();
      } else if (journeyNeedsHostBootstrap(
        history: _history,
        companionHostStarted: widget.task.companionHostStarted,
      )) {
        unawaited(_bootstrapCompanionHost());
      }
    });
  }

  Future<void> _restoreCompanionComposerDraft() async {
    final draft = await ComposerDraftStore.load(_companionDraftKey);
    if (!mounted || draft.isEmpty) return;
    if (_companionInput.text.isNotEmpty) return;
    _companionInput.text = draft;
  }

  bool _journeyTaskVerified(String taskId) {
    final progress = widget.session.journey;
    if (progress == null) return false;
    for (final t in progress.tasks) {
      if (t.id == taskId && t.status == JourneyTaskStatus.verified) {
        return true;
      }
    }
    return false;
  }

  void _restoreCompanionHistory() {
    _history.clear();
    final restored = <Map<String, String>>[
      for (final turn in widget.task.companionHistory) turn.toHistoryMap(),
    ];
    // Why: strip repeated Welcome / legacy scope on later steps.
    final opened = healJourneyOpeningBeats(
      history: restored,
      def: def,
      isBackfill: widget.isBackfill,
      isFirstJourneyCompanion: _isFirstJourneyCompanion,
      knownProfile: _knownProfile,
    );
    // Why: Documents vault must not keep "Aptech credentials" from old opens.
    final vaultHealed = healDocumentsVaultBrandNames(
      history: opened,
      taskId: widget.task.id,
      institution: _knownProfile['institution'],
    );
    // Why: FX/housing kept IOM/TB or provisional interview nags after those
    // act steps verified.
    final logisticsHealed = healClosedLogisticsReminders(
      history: vaultHealed,
      taskId: widget.task.id,
      tbStepVerified: _journeyTaskVerified('s3-tb-test'),
      vacStepVerified: _journeyTaskVerified('s3-ng-visa-appointment'),
      visaDecisionVerified: _journeyTaskVerified('s3-visa-decision'),
    );
    // Why: Path A fee / published-rules footers must not linger in process chat.
    final healed = healJourneyDisclaimerFooters(history: logisticsHealed);
    _history.addAll(healed);
    // Why: persist healed scope so the next reopen does not re-detect legacy.
    if (!identical(healed, restored)) {
      unawaited(_persistCompanionHistory());
    }
    // Why: if healing wiped a TB-only cold-open, re-bootstrap this step cleanly.
    if (healed.isEmpty &&
        restored.isNotEmpty &&
        !widget.task.companionHostStarted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_history.isEmpty) unawaited(_bootstrapCompanionHost());
      });
    }
  }

  /// Why: older CAS/Visa turns claimed a step-sheet draft without autofill —
  /// recover prep notes from that prose so Draft is not empty on reopen.
  void _healEmptyDraftFromClaimHistory() {
    if (!_hasSubmissionForm) return;
    if (_text.text.trim().isNotEmpty) return;
    for (final row in _history.reversed) {
      if (row['role'] != 'model') continue;
      final text = row['text'] ?? '';
      final salvaged = companionSalvageDraftFromClaimText(text);
      if (salvaged == null || salvaged.isEmpty) continue;
      _applyAutofillFromCompanion(salvaged);
      _companionProcessReady = true;
      unawaited(_persistFormDraft(force: true));
      break;
    }
  }

  /// Role/text only for Vertex — citation payload is UI chrome, not LLM fuel.
  List<Map<String, String>> _historyForRag() => [
        for (final row in _history)
          {
            'role': row['role'] ?? '',
            'text': row['text'] ?? '',
          },
      ];

  /// Append a model bubble, optionally with Resources + bring-pack checklist.
  void _appendModelTurn(
    String text, {
    List<Map<String, String>> citations = const [],
    List<String> checklist = const [],
  }) {
    var scrubbed = widget.task.id == kDocumentsVaultTaskId
        ? scrubDocumentsVaultBrandText(
            text,
            institution: _knownProfile['institution'],
          )
        : text;
    scrubbed = scrubClosedLogisticsReminderText(
      scrubbed,
      scrubTb: _journeyTaskVerified('s3-tb-test') &&
          widget.task.id != 's3-tb-test',
      scrubVac: _journeyTaskVerified('s3-ng-visa-appointment') &&
          widget.task.id != 's3-ng-visa-appointment' &&
          widget.task.id != 's3-family-ihs' &&
          widget.task.id != 's3-visitors-border',
      scrubVisaInterview: _journeyTaskVerified('s3-visa-decision') &&
          widget.task.id != 's3-asylum-interview' &&
          widget.task.id != 's3-visa-decision',
    );
    scrubbed = scrubJourneyDisclaimerFooterText(scrubbed);
    if (scrubbed.isEmpty) return;
    _history.add(
      JourneyCompanionTurn(
        role: 'model',
        text: scrubbed,
        citations: citations,
        checklist: checklist,
      ).toHistoryMap(),
    );
  }

  Duration _d(int ms) =>
      _reduceMotion ? Duration.zero : Duration(milliseconds: ms);

  int _wordCount(String text) =>
      text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;

  Duration _typingDuration(String text) {
    final words = _wordCount(text);
    return _d((1100 + words * 55).clamp(1400, 2800));
  }

  Duration _readDwell(String text) {
    final words = _wordCount(text);
    return _d((2000 + words * 280).clamp(2400, 8000));
  }

  void _afterReveal(Duration delay, VoidCallback action) {
    _revealTimer?.cancel();
    if (!mounted) return;
    if (delay == Duration.zero) {
      action();
      return;
    }
    _revealTimer = Timer(delay, () {
      if (!mounted) return;
      action();
    });
  }

  void _reactToCommunication(String text) {
    BotPresence.maybeOf(context)?.setMoodFromText(text);
  }

  void _startOpeningReveal() {
    final beats = buildJourneyOpeningBeats(
      def: def,
      isBackfill: widget.isBackfill,
      isFirstJourneyCompanion: _isFirstJourneyCompanion,
      knownProfile: _knownProfile,
    );
    if (beats.isEmpty) {
      unawaited(_bootstrapCompanionHost());
      return;
    }
    _playBeats(beats, index: 0);
  }

  void _playBeats(List<String> beats, {required int index}) {
    if (!mounted) return;
    if (index >= beats.length) {
      setState(() {
        _revealingIndex = -1;
        _revealPhase = _CompanionRevealPhase.text;
      });
      // Why: persist welcome so reopen keeps the thread and does not re-play.
      unawaited(_persistCompanionHistory());
      // Why: LLM owns every process question after local welcome/scope.
      unawaited(_bootstrapCompanionHost());
      return;
    }
    final text = beats[index];
    _playBeat(
      text,
      onDone: () => _afterReveal(
        _readDwell(text),
        () => _playBeats(beats, index: index + 1),
      ),
    );
  }

  RagAskContext _journeyAskContext({
    List<Map<String, String>>? history,
  }) {
    return RagAskContext(
      surface: 'journey',
      stage: def.stageId,
      corridor: widget.session.corridor == Corridor.nigeria ? 'NG' : 'UK',
      pathway: widget.session.pathway?.name,
      readinessStage: widget.session.readinessStage,
      journeyEntryStageId: widget.session.journeyEntryStageId,
      passportNationality: widget.session.travelPassportNationality,
      nationalities: widget.session.nationalities,
      travelPassportNationality: widget.session.travelPassportNationality,
      travelPassportNationalities: widget.session.travelPassports,
      currentResidenceCountry: widget.session.currentResidenceCountry,
      destinationCountry: widget.session.destinationCountry,
      householdStatus: widget.session.householdStatus?.name,
      futureFamilySponsorship: widget.session.futureFamilySponsorship?.name,
      history: history ?? _historyForRag(),
      journeyTaskId: widget.task.id,
      journeyTaskTitle: def.title,
      journeyTaskLearnBody: def.learnBody,
      journeyTaskKind: def.kind.name,
      // Why: empty string is intentional — companion must see cleared drafts too.
      journeyFormDraft: _text.text,
      journeyCollectFields: resolveJourneyCollectFields(def),
      journeyProcessMap: JourneyCatalog.processMapForCompanion(
        pathway: widget.session.pathway,
        corridor: widget.session.corridor,
        destinationCountry: widget.session.destinationCountry,
      ),
      journeyOpeningAskHint: def.openingAsk,
      journeyImpactAdvisory:
          widget.session.journey?.lastImpactCompanionAdvisory,
    );
  }

  void _maybeShowImpactNotice() {
    final advisory =
        widget.session.journey?.lastImpactAdvisory?.trim() ?? '';
    if (advisory.isEmpty || !mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(advisory),
        duration: const Duration(seconds: 6),
      ),
    );
  }

  bool get _hasSubmissionForm =>
      def.kind == JourneyTaskKind.submitText ||
      def.kind == JourneyTaskKind.submitFile ||
      def.kind == JourneyTaskKind.calculator;

  /// Applies companion autofill whenever returned — LLM hosts the form draft.
  void _applyAutofillFromCompanion(String? autofill) {
    final draft = autofill?.trim();
    if (draft == null || draft.isEmpty) return;
    final plain = aiMessagePlainText(draft);
    _text.text = plain;
    _formDraftSentToCompanion = plain.trim();
  }

  void _onFormDraftChanged() {
    if (!_hasSubmissionForm || _submissionStepDone) return;
    _formDraftSyncTimer?.cancel();
    _formDraftSyncTimer = Timer(const Duration(milliseconds: 1600), () {
      if (!mounted) return;
      unawaited(_syncFormDraftWithCompanion());
    });
    _formPersistTimer?.cancel();
    _formPersistTimer = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      unawaited(_persistFormDraft());
    });
  }

  void _onCompanionDraftChanged() {
    _companionPersistTimer?.cancel();
    _companionPersistTimer = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      unawaited(
        ComposerDraftStore.save(_companionDraftKey, _companionInput.text),
      );
    });
  }

  Future<void> _persistFormDraft({bool force = false}) async {
    if (!_hasSubmissionForm) return;
    final text = _text.text;
    if (!force && text == _formDraftPersisted) return;
    _formDraftPersisted = text;
    try {
      await widget.journeyService.saveSubmissionDraft(
        session: widget.session,
        task: widget.task,
        submissionText: text,
      );
    } catch (e) {
      debugPrint('journey_form_draft_persist_failed: $e');
    }
  }

  Future<void> _flushInputDrafts({
    String? formText,
    String? companionText,
  }) async {
    _formPersistTimer?.cancel();
    _companionPersistTimer?.cancel();
    final form = formText ?? _text.text;
    final reply = companionText ?? _companionInput.text;
    if (_hasSubmissionForm && form != _formDraftPersisted) {
      _formDraftPersisted = form;
      try {
        await widget.journeyService.saveSubmissionDraft(
          session: widget.session,
          task: widget.task,
          submissionText: form,
        );
      } catch (e) {
        debugPrint('journey_form_draft_persist_failed: $e');
      }
    }
    await ComposerDraftStore.save(_companionDraftKey, reply);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_flushInputDrafts());
    }
  }

  /// Quiet turn so the host notices form edits without waiting for chat Send.
  Future<void> _syncFormDraftWithCompanion() async {
    if (!mounted || !_hasSubmissionForm) return;
    if (_companionBusy || !_companionOpen) return;
    if (_revealingIndex >= 0) return;
    // Why: wait until the host bootstrap finished so we do not race the opener.
    if (journeyNeedsHostBootstrap(
      history: _history,
      companionHostStarted: widget.task.companionHostStarted,
    )) {
      return;
    }
    final draft = _text.text.trim();
    if (draft == _formDraftSentToCompanion) return;

    final allowed = await ensureAiConsent(context: context, rag: _rag);
    if (!mounted || !allowed) return;
    if (_companionBusy) return;
    if (_text.text.trim() == _formDraftSentToCompanion) return;

    setState(() {
      _companionBusy = true;
      _error = null;
    });
    _formDraftSentToCompanion = _text.text.trim();
    try {
      final reply = await _rag.ask(
        kJourneyFormUpdateMessage,
        context: _journeyAskContext(),
      );
      if (!mounted) return;
      var modelText = reply.text.trim();
      if (modelText.isEmpty) {
        modelText =
            'Thanks — I can see your notes for this step. Tell me if you '
            'want me to tighten them.';
      }
      var autofill = reply.autofillText?.trim();
      if (autofill != null && autofill.isNotEmpty) {
        modelText =
            '$modelText\n\n—\nSuggested draft:\n${aiMessagePlainText(autofill)}';
      }
      autofill = _resolveAndApplyAutofill(
        modelText: modelText,
        autofillFromReply: autofill,
      );
      if (reply.offline &&
          !modelText.contains(kGuideOfflineRecoveryCopy)) {
        modelText =
            '$modelText\n\n($kGuideOfflineRecoveryCopy)';
      }
      _ingestActMilestoneFromReply(reply);
      final processReady = _processReadyFromReply(
        stageComplete: reply.stageComplete,
        autofill: autofill,
      );
      setState(() {
        _appendModelTurn(
          modelText,
          citations: reply.citations,
          checklist: reply.checklist,
        );
        _companionAppActions = reply.appActions;
        _companionBusy = false;
        if (processReady) _markCompanionProcessReady();
        if (reply.workspaceActions.isNotEmpty) {
          _workspaceActions = reply.workspaceActions;
        }
      });
      await _persistCompanionHistory();
    } catch (e) {
      debugPrint('journey_form_draft_sync_failed: $e');
      if (!mounted) return;
      setState(() => _companionBusy = false);
    } finally {
      if (mounted && _companionBusy) {
        setState(() => _companionBusy = false);
      }
    }
  }

  /// First live companion turn: LLM cold-opens with character + first question.
  Future<void> _bootstrapCompanionHost() async {
    if (!mounted || _companionBusy) return;
    // Why: host turn replaces opening reveal — unlock Send + keep typing free.
    if (_revealingIndex >= 0) {
      setState(_clearCompanionReveal);
    }
    if (!journeyNeedsHostBootstrap(
      history: _history,
      companionHostStarted: widget.task.companionHostStarted,
    )) {
      return;
    }

    final allowed = await ensureAiConsent(context: context, rag: _rag);
    if (!mounted) return;
    if (!allowed) {
      setState(() {
        _appendModelTurn(
          'Whenever you are ready, reply here and I will pick this up '
          'with you.',
        );
        _error = null;
      });
      await _persistCompanionHistory();
      return;
    }

    setState(() {
      _companionBusy = true;
      _error = null;
    });
    try {
      final known = _knownProfile;
      final hint = personaliseJourneyOpeningAsk(
            def: def,
            knownProfile: known,
          ) ??
          def.openingAsk?.trim() ??
          '';
      final kickoff = StringBuffer(kJourneyHostStartMessage);
      kickoff.write(
        _isFirstJourneyCompanion
            ? ' This is their first Journey companion open — warmth is fine, '
                'but still avoid a stiff "Welcome to {title}".'
            : ' They already received the Journey welcome earlier — cold-open '
                'this step; do not welcome them again.',
      );
      if (known.isNotEmpty) {
        kickoff.write(' Known facts:');
        for (final e in known.entries.take(8)) {
          kickoff.write(' ${e.key}=${e.value};');
        }
      }
      if (hint.isNotEmpty) {
        kickoff.write(' Theme hint (paraphrase, do not recite verbatim): $hint');
      }

      // Why: intermittent Vertex truncate-before-text used to land the hollow
      // GOV.UK stub on open; a silent second ask usually recovers (server also
      // retries once — this covers older functions / rare double-miss).
      var reply = await _rag.ask(
        kickoff.toString(),
        context: _journeyAskContext(),
      );
      if (!mounted) return;
      if (isHollowCompanionReply(reply.text) && !reply.offline) {
        debugPrint('journey_host_bootstrap_hollow_retry');
        reply = await _rag.ask(
          kickoff.toString(),
          context: _journeyAskContext(),
        );
        if (!mounted) return;
      }
      var modelText = reply.text.trim();
      if (isHollowCompanionReply(modelText)) {
        modelText =
            'Shall we dig into this step — what is on your mind for it?';
      }
      if (reply.offline &&
          !modelText.contains(kGuideOfflineRecoveryCopy)) {
        modelText =
            '$modelText\n\n($kGuideOfflineRecoveryCopy)';
      }
      var autofill = reply.autofillText?.trim();
      if (autofill != null && autofill.isNotEmpty) {
        modelText =
            '$modelText\n\n—\nSuggested draft:\n${aiMessagePlainText(autofill)}';
      }
      autofill = _resolveAndApplyAutofill(
        modelText: modelText,
        autofillFromReply: autofill,
      );
      _formDraftSentToCompanion = _text.text.trim();
      _ingestActMilestoneFromReply(reply);
      final processReady = _processReadyFromReply(
        stageComplete: reply.stageComplete,
        autofill: autofill,
      );
      setState(() {
        _appendModelTurn(
          modelText,
          citations: reply.citations,
          checklist: reply.checklist,
        );
        widget.task.companionHostStarted = true;
        _companionAppActions = reply.appActions;
        _companionBusy = false;
        if (processReady) _markCompanionProcessReady();
        if (reply.reopenBriefing && _isLearnBriefing) {
          _briefingReopened = true;
        }
        if (reply.workspaceActions.isNotEmpty) {
          _workspaceActions = reply.workspaceActions;
        }
      });
      await _persistCompanionHistory();
      if (!mounted) return;
      if (_isLearnBriefing &&
          reply.stageComplete &&
          _actGateSatisfied &&
          !reply.reopenBriefing &&
          !_learnFinalised &&
          !_busy &&
          !_learnCompleting) {
        await _completeLearnTask();
      }
    } catch (e) {
      debugPrint('journey_host_bootstrap_failed: $e');
      if (!mounted) return;
      setState(() {
        _companionBusy = false;
        _appendModelTurn(
          'I am with you on this step — reply when you are ready and we '
          'will dig in.',
        );
        widget.task.companionHostStarted = true;
        _error = null;
      });
      await _persistCompanionHistory();
    } finally {
      if (mounted && _companionBusy) {
        setState(() => _companionBusy = false);
      }
    }
  }

  void _playBeat(String text, {required VoidCallback onDone}) {
    if (!mounted || text.trim().isEmpty) {
      onDone();
      return;
    }
    _reactToCommunication(text);
    setState(() {
      _appendModelTurn(text);
      _revealingIndex = _history.length - 1;
      _revealPhase = _reduceMotion
          ? _CompanionRevealPhase.text
          : _CompanionRevealPhase.typing;
    });
    if (_reduceMotion) {
      onDone();
      return;
    }
    _afterReveal(_typingDuration(text), () {
      if (!mounted) return;
      setState(() => _revealPhase = _CompanionRevealPhase.text);
      onDone();
    });
  }

  Future<void> _persistCompanionHistory() async {
    if (_history.length > kJourneyCompanionHistoryMaxTurns) {
      _history.removeRange(
        0,
        _history.length - kJourneyCompanionHistoryMaxTurns,
      );
    }
    await widget.journeyService.saveCompanionHistory(
      session: widget.session,
      task: widget.task,
      history: List.from(_history),
    );
  }

  @override
  void dispose() {
    // Why: snapshot before disposing controllers — async flush must not read them.
    final formSnap = _text.text;
    final replySnap = _companionInput.text;
    unawaited(_flushInputDrafts(formText: formSnap, companionText: replySnap));
    WidgetsBinding.instance.removeObserver(this);
    _revealTimer?.cancel();
    _formDraftSyncTimer?.cancel();
    _formPersistTimer?.cancel();
    _companionPersistTimer?.cancel();
    _text.removeListener(_onFormDraftChanged);
    _companionInput.removeListener(_onCompanionDraftChanged);
    _aiUsageSub?.cancel();
    _text.dispose();
    _companionInput.dispose();
    _tier2Ref.dispose();
    _companionFocus.dispose();
    super.dispose();
  }

  PlanTier get _aiMeterTier =>
      isPlusMember(widget.session.profile, roles: widget.session.roles)
          ? PlanTier.plus
          : PlanTier.free;

  /// Soft heads-up only — exhausted is a normal companion chat turn.
  Widget? _aiUsageComposerBanner() {
    final now = DateTime.now();
    final tier = _aiMeterTier;
    final level = AiAllowance.noticeLevel(tier, _aiUsage, now: now);
    if (level != AiAllowanceNoticeLevel.nearExhausted) return null;
    final left = AiAllowance.creditsLeft(tier, _aiUsage, now: now);
    final key = '${level.name}-$left';
    if (_dismissedAiUsageNoticeKey == key) return null;
    final message = AiAllowance.noticeMessage(tier, _aiUsage, now: now);
    if (message == null || message.isEmpty) return null;
    final plain = aiMessagePlainText(message);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InlineNoticeBanner(
          notice: InlineNotice(
            id: 'journey-ai-usage-$key',
            slotId: 'journey-ai-usage',
            kind: InlineNoticeKind.info,
            message: plain,
            createdAt: DateTime.now(),
          ),
          onClose: () => setState(() => _dismissedAiUsageNoticeKey = key),
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// Why: after a stuck opening reveal, never leave Send gated forever.
  void _clearCompanionReveal() {
    if (_revealingIndex < 0 &&
        _revealPhase == _CompanionRevealPhase.text) {
      return;
    }
    _revealTimer?.cancel();
    _revealingIndex = -1;
    _revealPhase = _CompanionRevealPhase.text;
  }

  void _refocusCompanionComposer() {
    if (!mounted || _companionBusy) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _companionBusy) return;
      if (!_companionFocus.canRequestFocus) return;
      _companionFocus.requestFocus();
    });
  }

  (double, int, int) _stageProgress() {
    final journey = widget.session.journey;
    final stageTasks =
        journey?.tasksForStage(def.stageId) ?? <JourneyTaskState>[widget.task];
    final total = stageTasks.isEmpty ? 1 : stageTasks.length;
    final verified = stageTasks
        .where((t) => t.status == JourneyTaskStatus.verified)
        .length;
    return (verified / total, verified, total);
  }

  /// Why: autofill / draft persistence is not verification — leaving without
  /// Submit for a check would strand an incomplete step with no redirect cue.
  bool get _hasUnsubmittedReadyDraft {
    if (!_hasSubmissionForm) return false;
    if (_submissionStepDone) return false;
    if (!_companionProcessReady) return false;
    final hasText = _text.text.trim().isNotEmpty;
    final hasFile = (_fileUrl ?? '').trim().isNotEmpty;
    return hasText || hasFile;
  }

  /// Why: learn/submit stay open after verify — exit is member-owned; return
  /// true so Journey can celebrate a stage that finished while this sheet was open.
  Future<void> _close() async {
    if (!mounted) return;
    if (_hasUnsubmittedReadyDraft) {
      final leave = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Submit this step?'),
          content: const Text(
            'Your answer is ready, but it is not verified yet. '
            'Tap Submit for a check to complete this step, or leave and come back later — your draft is saved.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Leave'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Stay and submit'),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    final completedThisOpen =
        _learnCompletedThisOpen || _submissionCompletedThisOpen;
    if (widget.embedded) {
      widget.onEmbeddedClose?.call();
      return;
    }
    Navigator.of(context).pop(completedThisOpen ? true : null);
  }

  void _notifyEmbeddedCompletedIfNeeded() {
    if (!widget.embedded) return;
    if (!_learnCompletedThisOpen && !_submissionCompletedThisOpen) return;
    widget.onEmbeddedStepCompleted?.call(true);
  }

  String get _headerSubtitle {
    // Why: nav subtitle is kind-only — never under-nav gray purpose/privacy copy.
    switch (def.kind) {
      case JourneyTaskKind.learn:
        return 'Journey · Learn';
      case JourneyTaskKind.submitText:
        return 'Journey · Answer';
      case JourneyTaskKind.submitFile:
        return 'Journey · Upload';
      case JourneyTaskKind.calculator:
        return 'Journey · Choose';
      case JourneyTaskKind.advisorCheckpoint:
        return 'Journey · Advisor check';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Why: Reply here + Send stay pinned above the keyboard. Submit for a check
    // sits under the suggested draft / Your answer form in the scroll area so
    // members do not mistake the filled CTA for a chat reply.
    // Why: Back/Close scrolls with the page; floating reveal on scroll-up so
    // long chats do not force a trip back to the top (not permanently sticky).
    // Why: drag-dismiss also needs the unsubmitted-draft guard (Back alone is not enough).
    // Why: nav always shows the real step title + kind — not catch-up jargon.
    final sheetHeader = widget.hideSheetHeader
        ? const SizedBox.shrink()
        : AppSheetHeader(
            title: def.title,
            subtitle: _headerSubtitle,
            onBack: () {
              unawaited(_close());
            },
          );
    // Why: Guided embed fills the path shell; modal/fullscreen keep min height.
    final sheetColumn = Column(
        mainAxisSize: widget.embedded ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: ScrollRevealHeaderBody(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              header: sheetHeader,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Why: Progress only under nav — purpose/privacy copy lives in
                    // companion chat (never gray sheet explanations here).
                    Builder(
                      builder: (context) {
                        final (value, verified, total) = _stageProgress();
                        final scheme = theme.colorScheme;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Progress',
                              style: theme.textTheme.titleMedium?.copyWith(
                                color: scheme.onSurface,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: value,
                                minHeight: 8,
                                color: scheme.primary,
                                backgroundColor: scheme.primary.withValues(
                                  alpha: 0.18,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '$verified of $total tasks verified in this stage',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    // Why: hide Path A GOV.UK / payment verify boilerplate above companion.
                    if (scrubJourneyAiAuditFeedback(widget.task.aiAuditFeedback)
                        .isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'AI verification',
                        style: GudGideChromeText.sectionTitle(context),
                      ),
                      Text(
                        scrubJourneyAiAuditFeedback(widget.task.aiAuditFeedback),
                        style: GudGideChromeText.description(context),
                      ),
                    ],
                    if (widget.task.status ==
                        JourneyTaskStatus.needsRevision) ...[
                      const SizedBox(height: 12),
                      Text(
                        _revisionBannerCopy(),
                        style: GudGideChromeText.description(context),
                      ),
                    ],
                    const SizedBox(height: 12),
                    _companionBanner(theme),
                    if (_companionOpen) ...[
                      const SizedBox(height: 8),
                      _companionPanel(theme),
                    ],
                    const SizedBox(height: 16),
                    // Why: submit/calculator/file Draft lives under the message
                    // (Report → Draft → inline expand). No end-of-scroll card.
                    // Learn / advisor keep the primary here.
                    if (!_hasSubmissionForm) ...[
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _primaryActionButton(),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (_companionOpen)
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                keyboardAwareGap(context),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_aiUsageComposerBanner() case final banner?) banner,
                  _companionComposer(),
                ],
              ),
            ),
        ],
      );
    return PopScope(
      // Why: Guided shell owns the route — never pop the Path screen from here.
      canPop: widget.embedded ? false : !_hasUnsubmittedReadyDraft,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _close();
      },
      // Why: shell already SafeAreas; embed skips a second inset.
      child: widget.embedded
          ? sheetColumn
          : SafeArea(child: sheetColumn),
    );
  }

  /// Learn: confirm-gated escape only (grayed out once finished). Other kinds:
  /// filled CTA until companion ready; gray once submitted. Never gates Send.
  Widget _primaryActionButton() {
    final busy = _busy || _learnCompleting;
    if (_isLearnBriefing) {
      if (_learnFinalised) {
        return OutlinedButton.icon(
          onPressed: null,
          icon: const AppIcon(GudgideIcon.checkCircle),
          label: const Text('Briefing complete'),
        );
      }
      return OutlinedButton(
        onPressed: busy ? null : _confirmFinishBriefing,
        child: Text(busy ? 'Working…' : 'Finish briefing'),
      );
    }
    if (_submissionStepDone && _hasSubmissionForm) {
      return OutlinedButton.icon(
        onPressed: null,
        icon: const AppIcon(GudgideIcon.checkCircle),
        label: const Text('Step complete'),
      );
    }
    final blocked = busy || !_companionProcessReady;
    return FilledButton(
      onPressed: blocked ? null : _onPrimary,
      child: Text(busy ? 'Working…' : _primaryLabel),
    );
  }

  Widget _companionBanner(ThemeData theme) {
    return Material(
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _companionOpen = !_companionOpen),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              const BotAvatar(
                shape: _kJourneyBotShape,
                size: 36,
                animate: true,
                lookingDown: false,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _companionOpen
                      ? 'Journey companion'
                      : 'Talk with your Journey companion — stay here',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
              AppIcon(
                _companionOpen ? GudgideIcon.collapse : GudgideIcon.expand,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _companionPanel(ThemeData theme) {
    final chat = GudGideChatColors.of(context);
    // Why: Journey always uses Agency bubble colors with the circle bot.
    const agency = true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Why: full thread so refresh still shows progress (not only last reply).
        for (var i = 0; i < _history.length; i++) ...[
          const SizedBox(height: 8),
          _companionTurn(
            theme: theme,
            chat: chat,
            agency: agency,
            turn: _history[i],
            index: i,
          ),
        ],
        if (_companionBusy) ...[
          const SizedBox(height: 8),
          _aiTypingRow(theme: theme, chat: chat, agency: agency),
        ],
        if (_companionAppActions.isNotEmpty) ...[
          const SizedBox(height: 8),
          AppActionChips(actions: _companionAppActions),
        ],
        if (_workspaceActions.isNotEmpty) ...[
          const SizedBox(height: 8),
          WorkspaceActionCard(
            actions: _workspaceActions,
            onChanged: () => setState(() {}),
          ),
        ],
      ],
    );
  }

  /// Reply field + Attach + Send, pinned above the keyboard by [build].
  Widget _companionComposer() {
    // Why: only Send is gated — disabling the TextField during busy/reveal left
    // restored drafts (e.g. "ye") visible but uneditable if busy/reveal stuck.
    final canSend = !_companionBusy && _revealingIndex < 0;
    final canAttach = !_companionBusy && !_attachBusy && _revealingIndex < 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextField(
            controller: _companionInput,
            focusNode: _companionFocus,
            minLines: 1,
            maxLines: 3,
            maxLength: 1000,
            buildCounter: nearLimitCounter,
            textInputAction: TextInputAction.send,
            decoration: const InputDecoration(
              // Why: short prompt; companion may ask first or member replies.
              labelText: 'Reply here',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) {
              if (canSend) _sendCompanionMessage();
            },
          ),
        ),
        const SizedBox(width: 4),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: IconButton(
            tooltip: _attachBusy
                ? 'Uploading…'
                : 'Attach to Documents',
            onPressed: canAttach ? _attachDocumentFromComposer : null,
            icon: _attachBusy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const AppIcon(GudgideIcon.attachment, size: 22),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: ChatSendButton(
            busy: _companionBusy,
            tooltip: _companionBusy ? 'Thinking…' : 'Send',
            onPressed: canSend ? _sendCompanionMessage : null,
          ),
        ),
      ],
    );
  }

  /// Scan / photo / gallery from Reply here → Workspace Documents vault.
  Future<void> _attachDocumentFromComposer() async {
    if (_attachBusy || _companionBusy) return;
    setState(() => _attachBusy = true);
    try {
      final result = await JourneyChatDocumentAttach.promptAndUpload(
        context,
        session: widget.session,
        journeyTaskId: widget.task.id,
      );
      if (!mounted) return;
      if (result == null) {
        setState(() => _attachBusy = false);
        return;
      }
      final url = result.document.downloadUrl?.trim();
      setState(() {
        _attachBusy = false;
        if (url != null && url.isNotEmpty) {
          _fileUrl = url;
        }
        _error = null;
      });
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.confirmationLabel)),
      );
      await _notifyCompanionOfDocumentAttach(result);
    } catch (e) {
      debugPrint('journey_chat_attach_failed: $e');
      if (!mounted) return;
      setState(() {
        _attachBusy = false;
        _error = 'Upload failed. Try again from Reply here or Documents.';
      });
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Upload failed. Try again.')),
      );
    }
  }

  /// Quiet RAG turn so the host can list/analyse the vault without leaving chat.
  Future<void> _notifyCompanionOfDocumentAttach(
    JourneyChatAttachResult result,
  ) async {
    if (!mounted || _companionBusy) return;
    final allowed = await ensureAiConsent(context: context, rag: _rag);
    if (!mounted || !allowed) {
      setState(() {
        _history.add({'role': 'user', 'text': result.confirmationLabel});
      });
      unawaited(_persistCompanionHistory());
      return;
    }
    setState(() {
      _clearCompanionReveal();
      _companionBusy = true;
      _error = null;
      _history.add({'role': 'user', 'text': result.confirmationLabel});
    });
    try {
      final reply = await _rag.ask(
        journeyDocumentAttachedMessage(
          checklistItemId: result.item.id,
          title: result.item.title,
          journeyTaskId: widget.task.id,
        ),
        context: _journeyAskContext(),
      );
      if (!mounted) return;
      var modelText = reply.text.trim();
      if (modelText.isEmpty) {
        modelText =
            'Got it — I can see that in Documents. Say when you want me to '
            'review it, or keep chatting.';
      }
      var autofill = reply.autofillText?.trim();
      if (autofill != null && autofill.isNotEmpty) {
        modelText =
            '$modelText\n\n—\nSuggested draft:\n${aiMessagePlainText(autofill)}';
      }
      autofill = _resolveAndApplyAutofill(
        modelText: modelText,
        autofillFromReply: autofill,
      );
      if (reply.offline &&
          !modelText.contains(kGuideOfflineRecoveryCopy)) {
        modelText =
            '$modelText\n\n($kGuideOfflineRecoveryCopy)';
      }
      _ingestActMilestoneFromReply(reply);
      final processReady = _processReadyFromReply(
        stageComplete: reply.stageComplete,
        autofill: autofill,
      );
      setState(() {
        _clearCompanionReveal();
        _appendModelTurn(
          modelText,
          citations: reply.citations,
          checklist: reply.checklist,
        );
        _companionAppActions = reply.appActions;
        _companionBusy = false;
        if (processReady) _markCompanionProcessReady();
        if (reply.workspaceActions.isNotEmpty) {
          _workspaceActions = reply.workspaceActions;
        }
      });
      await _persistCompanionHistory();
    } catch (e) {
      debugPrint('journey_chat_attach_notify_failed: $e');
      if (!mounted) return;
      setState(() => _companionBusy = false);
    } finally {
      if (mounted && _companionBusy) {
        setState(() => _companionBusy = false);
      }
    }
  }

  Widget _companionTurn({
    required ThemeData theme,
    required GudGideChatColors chat,
    required bool agency,
    required Map<String, String> turn,
    required int index,
  }) {
    final isUser = turn['role'] == 'user';
    if (isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: chat.userBubble,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Text(
                turn['text'] ?? '',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: chat.onUserBubble,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final revealing =
        index == _revealingIndex &&
        _revealPhase == _CompanionRevealPhase.typing;
    final animateAvatar = index == _history.length - 1 && !_companionBusy;
    final replyText = turn['text'] ?? '';
    final parsedTurn = JourneyCompanionTurn.fromHistoryMap(turn);
    final citations = parsedTurn.citations;
    final checklist = parsedTurn.checklist;
    final onBubble = chat.onBubbleFor(agency: agency);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        BotAvatar(
          shape: _kJourneyBotShape,
          size: 36,
          animate: animateAvatar,
          mood: BotSentiment.fromText(replyText),
          trackGaze: animateAvatar,
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: chat.bubbleFor(agency: agency),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: revealing
                          ? _CompanionTypingDots(color: onBubble)
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                AiMessageText(
                                  replyText,
                                  color: onBubble,
                                  baseStyle: theme.textTheme.bodyMedium,
                                ),
                                if (checklist.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  AiChecklistSteps(
                                    messageId: AiResourceStepsStore
                                        .journeyChecklistMessageId(
                                      taskId: widget.task.id,
                                      items: checklist,
                                    ),
                                    items: checklist,
                                    color: onBubble,
                                  ),
                                ],
                                if (citations.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  AiResourceSteps(
                                    // Why: index shifts when opening beats heal;
                                    // citation URLs stay stable across reopen.
                                    messageId:
                                        AiResourceStepsStore.journeyMessageId(
                                      taskId: widget.task.id,
                                      citations: citations,
                                    ),
                                    citations: citations,
                                    color: onBubble,
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ),
                  // Why: Apple 1.2 — AI output must be reportable on every surface.
                  // Draft is always beside Report on submit-like steps; AI fills
                  // the shared draft when ready — member opens, edits, or ignores.
                  if (!revealing && replyText.trim().isNotEmpty) ...[
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: () => _openAiReport(replyText),
                          icon: const AppIcon(GudgideIcon.flag, size: 16),
                          label: const Text('Report this reply'),
                        ),
                        if (_draftLinkVisible)
                          TextButton.icon(
                            onPressed: () => _toggleDraftExpanded(index),
                            icon: AppIcon(
                              _draftExpanded && _draftAnchorIndex == index
                                  ? GudgideIcon.collapse
                                  : GudgideIcon.note,
                              size: 16,
                            ),
                            label: Text(
                              _draftExpanded && _draftAnchorIndex == index
                                  ? 'Hide draft'
                                  : 'Draft',
                            ),
                          ),
                      ],
                    ),
                    if (_revealSubmissionForm &&
                        _draftAnchorIndex == index) ...[
                      const SizedBox(height: 8),
                      KeyedSubtree(
                        key: _submissionFormKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _inputSection(theme),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openAiReport(String replyText) async {
    final sent = await AiReplyReportSheet.open(
      context,
      replyText: replyText,
      reports: _memberReports,
    );
    if (!mounted || sent != true) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Thank you. The team will review this report.'),
      ),
    );
  }

  Widget _aiTypingRow({
    required ThemeData theme,
    required GudGideChatColors chat,
    required bool agency,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        const BotAvatar(shape: _kJourneyBotShape, size: 36, animate: true),
        const SizedBox(width: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            color: chat.bubbleFor(agency: agency),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: _CompanionTypingDots(
              color: chat.onBubbleFor(agency: agency),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _sendCompanionMessage() async {
    final msg = _companionInput.text.trim();
    if (msg.isEmpty || _companionBusy) return;
    final allowed = await ensureAiConsent(context: context, rag: _rag);
    if (!mounted) return;
    if (!allowed) {
      setState(() {
        _history.add({'role': 'user', 'text': msg});
        _appendModelTurn(AiConsentCopy.declined);
        _companionInput.clear();
        _error = null;
      });
      unawaited(ComposerDraftStore.clear(_companionDraftKey));
      unawaited(_persistCompanionHistory());
      return;
    }
    setState(() {
      _clearCompanionReveal();
      _companionBusy = true;
      _error = null;
      _history.add({'role': 'user', 'text': msg});
      _companionInput.clear();
    });
    unawaited(ComposerDraftStore.clear(_companionDraftKey));
    try {
      // Why: durable in-thread notice when client already knows allowance is 0.
      final now = DateTime.now();
      final tier = _aiMeterTier;
      if (AiAllowance.creditsLeft(tier, _aiUsage, now: now) <= 0) {
        if (!mounted) return;
        setState(() {
          _clearCompanionReveal();
          _appendModelTurn(AiAllowance.exhaustedGuideCopy(tier));
          // Why: Plan is an underlined in-bubble link, not an ActionChip row.
          _companionAppActions = const [];
          _companionBusy = false;
        });
        _refocusCompanionComposer();
        await _persistCompanionHistory();
        return;
      }

      final reply = await _rag.ask(
        msg,
        context: _journeyAskContext(),
      );
      if (!mounted) return;
      var autofill = reply.autofillText?.trim();
      var modelText = reply.text;
      if (autofill != null && autofill.isNotEmpty) {
        modelText =
            '$modelText\n\n—\nSuggested draft:\n${aiMessagePlainText(autofill)}';
      }
      // Why: companion hosts the form — apply when extract.autofillText is present.
      autofill = _resolveAndApplyAutofill(
        modelText: modelText,
        autofillFromReply: autofill,
      );
      _formDraftSentToCompanion = _text.text.trim();
      if (reply.offline &&
          !modelText.contains(kGuideOfflineRecoveryCopy)) {
        modelText =
            '$modelText\n\n($kGuideOfflineRecoveryCopy)';
      }
      // Why: stageComplete / autofillText unlock Submit; Draft needs body text.
      _ingestActMilestoneFromReply(reply);
      final processReady = _processReadyFromReply(
        stageComplete: reply.stageComplete,
        autofill: autofill,
      );
      setState(() {
        _clearCompanionReveal();
        _appendModelTurn(
          modelText,
          citations: reply.citations,
          checklist: reply.checklist,
        );
        _companionAppActions =
            reply.mode == 'quota' ? const [] : reply.appActions;
        _companionBusy = false;
        if (processReady) _markCompanionProcessReady();
        // Why: member asked to revisit a finished briefing — unlock one more finish.
        if (reply.reopenBriefing && _isLearnBriefing) {
          _briefingReopened = true;
        }
        if (reply.workspaceActions.isNotEmpty) {
          _workspaceActions = reply.workspaceActions;
        }
      });
      _refocusCompanionComposer();
      // Why: opening welcome beats persist with the thread (no disposable chrome).
      await _persistCompanionHistory();
      if (!mounted) return;
      // Why: learn briefings auto-verify when the companion signals done —
      // removes always-on Mark as read mistaps mid-chat.
      // A finished briefing never re-verifies from chat, and the turn that
      // reopens it must not also finish it. Act-contract steps also need gate.
      if (_isLearnBriefing &&
          reply.stageComplete &&
          _actGateSatisfied &&
          !reply.reopenBriefing &&
          !_learnFinalised &&
          !_busy &&
          !_learnCompleting) {
        await _completeLearnTask();
      }
    } catch (e) {
      debugPrint('journey_companion_failed: $e');
      if (!mounted) return;
      setState(() {
        _clearCompanionReveal();
        _companionBusy = false;
        _error = 'Companion unavailable right now. Try again in a moment.';
      });
      _refocusCompanionComposer();
    } finally {
      // Why: never leave Send stuck on Thinking… after network/auth hangs.
      if (mounted && _companionBusy) {
        setState(() {
          _clearCompanionReveal();
          _companionBusy = false;
        });
        _refocusCompanionComposer();
      }
    }
  }

  String get _primaryLabel {
    if (widget.isBackfill) return 'Save my timeline';
    switch (def.kind) {
      case JourneyTaskKind.learn:
        // Why: learn uses Finish briefing escape, not this filled label.
        return 'Finish briefing';
      case JourneyTaskKind.advisorCheckpoint:
        return 'Open Plan / book advisor';
      default:
        return 'Submit for a check';
    }
  }

  Future<void> _confirmFinishBriefing() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Finish this briefing?'),
        content: const Text(
          'This marks the step complete so you can continue. '
          'Only finish if you are done with this briefing.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep going'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Finish'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await _completeLearnTask();
    }
  }

  Future<void> _completeLearnTask() async {
    if (_busy || _learnCompleting || _learnFinalised) return;
    if (def.kind != JourneyTaskKind.learn) return;
    setState(() {
      _busy = true;
      _learnCompleting = true;
      _error = null;
    });
    try {
      await widget.journeyService.submitTask(
        session: widget.session,
        task: widget.task,
        submissionText: _text.text.trim(),
        attachedFileUrl: _fileUrl,
        calculatorChoiceTrackValue: _trackChoice,
      );
      if (!mounted) return;
      // Why: keep chat open so the member can read the closing reply; they exit.
      setState(() {
        _busy = false;
        _learnCompleting = false;
        _briefingReopened = false;
        _learnCompletedThisOpen = true;
      });
      _notifyEmbeddedCompletedIfNeeded();
      _maybeShowImpactNotice();
    } catch (e) {
      setState(() {
        _error = e.toString().contains('coming_soon')
            ? 'This stage is Coming soon.'
            : 'Could not submit. Check your connection and try again.';
        _busy = false;
        _learnCompleting = false;
      });
      debugPrint('learn_complete_failed: $e');
    }
  }

  String get _submissionSectionTitle {
    switch (def.kind) {
      case JourneyTaskKind.calculator:
        return 'Your notes for this step';
      case JourneyTaskKind.submitFile:
        return 'Your upload for this step';
      case JourneyTaskKind.submitText:
      case JourneyTaskKind.learn:
      case JourneyTaskKind.advisorCheckpoint:
        return 'Your answer for this step';
    }
  }

  List<Widget> _inputSection(ThemeData theme) {
    switch (def.kind) {
      case JourneyTaskKind.learn:
        return const [];
      case JourneyTaskKind.advisorCheckpoint:
        return [
          Text(
            'This step books a human advisor. It opens Plan for corridor billing.',
            style: GudGideChromeText.body(context),
          ),
        ];
      case JourneyTaskKind.calculator:
      case JourneyTaskKind.submitText:
      case JourneyTaskKind.submitFile:
        return [
          AppSectionCard(
            title: _submissionSectionTitle,
            bottomPadding: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _submissionStepDone
                      ? 'This is the draft for this step. A copy lives in '
                          'Workspace → Notes after you saved it.'
                      : 'The companion fills this when the step is ready. '
                          'Check, edit, or ignore — Submit for a check when you '
                          'are ready. A saved copy lives in Workspace → Notes.',
                  style: GudGideChromeText.description(context),
                ),
                const SizedBox(height: 12),
                ..._submissionFields(theme),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                // Why: keep Submit under the draft fields, away from Reply here.
                const SizedBox(height: 12),
                _primaryActionButton(),
                if (_canSelfAttest) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: (_busy || _submissionStepDone)
                        ? null
                        : _onSelfAttest,
                    child: const Text('Self-attest this step (no medal weight)'),
                  ),
                ],
              ],
            ),
          ),
        ];
    }
  }

  bool get _canSelfAttest =>
      FeatureFlags.journeySelfAttest &&
      (widget.isBackfill ||
          widget.session.journey?.statusFor(def.stageId) ==
              JourneyStageUiStatus.skippedUnverified);

  String _revisionBannerCopy() {
    final sev = widget.task.revisionSeverity;
    if (sev == RevisionSeverity.cosmetic) {
      return 'Small tweak suggested — you can keep working other steps.';
    }
    if (sev == RevisionSeverity.corrective) {
      return 'Rewrite carefully as what you completed, then submit again.';
    }
    return 'Add more detail, then submit again. Other Journey steps stay open.';
  }

  Future<void> _onSelfAttest() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.journeyService.selfAttestTask(
        session: widget.session,
        task: widget.task,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _submissionCompletedThisOpen = true;
      });
      _notifyEmbeddedCompletedIfNeeded();
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'Could not self-attest. Check your connection and try again.';
      });
      debugPrint('self_attest_failed: $e');
    }
  }

  List<Widget> _submissionFields(ThemeData theme) {
    final readOnly = _submissionStepDone;
    switch (def.kind) {
      case JourneyTaskKind.learn:
      case JourneyTaskKind.advisorCheckpoint:
        return const [];
      case JourneyTaskKind.calculator:
        // Why: a single chip is not a choice — companion + notes cover intent.
        final trackOptions = _trackOptions();
        final showTrackPicker = trackOptions.length > 1;
        return [
          if (showTrackPicker) ...[
            Text(
              'Choose your path',
              style: GudGideChromeText.sectionTitle(context),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: trackOptions
                  .map(
                    (o) => ChoiceChip(
                      label: Text(o.$2),
                      selected: _trackChoice == o.$1,
                      onSelected: readOnly
                          ? null
                          : (_) => setState(() => _trackChoice = o.$1),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _text,
            readOnly: readOnly,
            maxLength: 5000,
            buildCounter: nearLimitCounter,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              border: OutlineInputBorder(),
            ),
          ),
        ];
      case JourneyTaskKind.submitText:
        return [
          TextField(
            controller: _text,
            readOnly: readOnly,
            maxLength: 5000,
            buildCounter: nearLimitCounter,
            minLines: 4,
            maxLines: 8,
            decoration: InputDecoration(
              labelText: widget.isBackfill
                  ? 'Rough timeline (for example: 3 months)'
                  : 'Your answer',
              border: const OutlineInputBorder(),
            ),
          ),
          ..._tier2ConfirmationFields(readOnly),
        ];
      case JourneyTaskKind.submitFile:
        return [
          TextField(
            controller: _text,
            readOnly: readOnly,
            maxLength: 5000,
            buildCounter: nearLimitCounter,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Caption / notes (optional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: (readOnly || _busy) ? null : _pickFile,
            icon: const AppIcon(GudgideIcon.uploadFile),
            label: Text(
              _fileUrl == null ? 'Upload to Relocation vault' : 'Replace file',
            ),
          ),
          if (_fileUrl != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Attached', style: theme.textTheme.bodySmall),
            ),
          ..._tier2ConfirmationFields(readOnly),
        ];
    }
  }

  List<Widget> _tier2ConfirmationFields(bool readOnly) {
    if (!FeatureFlags.journeyTier2Scaffolding) return const [];
    return [
      const SizedBox(height: 12),
      TextField(
        controller: _tier2Ref,
        readOnly: readOnly,
        maxLength: 24,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(
          labelText: 'Booking / clinic ref (optional)',
          helperText:
              'Airline PNR or VAC/clinic style reference — Tier 2 scaffold',
          border: OutlineInputBorder(),
        ),
        onChanged: (v) {
          if (FeatureFlags.journeyTier2Scaffolding &&
              v.trim().isNotEmpty &&
              !looksLikeAirlineBookingRef(v) &&
              !looksLikeClinicOrVacRef(v)) {
            // Soft hint only — finalize still validates.
          }
        },
      ),
    ];
  }

  List<(String, String)> _trackOptions() {
    final key = def.setsTrackKey;
    if (key == 'funding_track') {
      return const [
        ('self_funded', 'Self-funded'),
        ('capital_sponsorship', 'Capital / sponsorship'),
      ];
    }
    if (key == 'arrival_track') {
      return const [('solo', 'Solo arrival'), ('family', 'Family arrival')];
    }
    if (key == 'career_track') {
      return const [
        ('corporate_clinical', 'Corporate / clinical'),
        ('side_hustle', 'Side-hustle / contracting'),
      ];
    }
    if (key == 'citizen_track') {
      return const [
        ('first_move', 'First move to the UK'),
        ('returning', 'Returning after living abroad'),
      ];
    }
    final fallback = def.setsTrackValue ?? 'default';
    return [(fallback, fallback.replaceAll('_', ' '))];
  }

  Future<void> _pickFile() async {
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      // Why: Journey file steps share the Upload document sheet with Documents.
      final captureKind =
          await WorkspaceDocumentPickers.promptCaptureKind(context);
      if (captureKind == null || !mounted) {
        setState(() => _busy = false);
        return;
      }
      final kind = workspaceDocCaptureKindFromChoice(captureKind);
      final captured = await WorkspaceDocumentScanFlow.captureAndEdit(
        context,
        kind: kind,
        editTitle: 'Edit attachment',
      );
      if (captured == null || captured.bytes.isEmpty || !mounted) {
        setState(() => _busy = false);
        return;
      }
      final url = await widget.journeyService.uploadVaultFile(
        bytes: captured.bytes,
        taskId: widget.task.id,
        contentType: captured.contentType,
        fileName: captured.fileName,
      );
      // Why: same vault as Workspace Documents — one store, two doors.
      // Lease feedback is conversation-only: companion / Private AI lists the
      // vault and calls analyse_workspace_document — no client auto-review.
      try {
        await WorkspaceService().upsertFromJourneyUpload(
          taskId: widget.task.id,
          downloadUrl: url,
          contentType: captured.contentType,
        );
      } catch (bridgeErr) {
        debugPrint('workspace_doc_bridge: $bridgeErr');
      }
      setState(() {
        _fileUrl = url;
        _busy = false;
      });
    } catch (e) {
      setState(() {
        _busy = false;
        _error = 'Upload failed. Try again or paste a note instead.';
      });
      debugPrint('vault_upload_failed: $e');
    }
  }

  /// Why: durable shelf for the step draft — auto-organized into Smart Notes.
  Future<void> _handoffDraftToWorkspaceNotes() async {
    if (_workspaceNoteHandedOff) return;
    final body = _text.text.trim();
    if (body.isEmpty) return;
    _workspaceNoteHandedOff = true;
    try {
      await WorkspaceService().organizeNote(
        draftText: 'Journey · ${def.title}\n\n$body',
      );
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Saved to Workspace → Notes (private — your details stay).',
          ),
        ),
      );
    } catch (e) {
      _workspaceNoteHandedOff = false;
      debugPrint('journey_workspace_note_handoff_failed: $e');
    }
  }

  Future<void> _onPrimary() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (def.kind == JourneyTaskKind.advisorCheckpoint) {
        await widget.journeyService.completeAdvisorCheckpoint(
          session: widget.session,
          task: widget.task,
        );
        if (!mounted) return;
        Navigator.of(context).pop();
        await PlanScreen.open(context, widget.session);
        return;
      }

      // Why: auditJourneyTask rejects answers under 12 chars as needsRevision and
      // the Stages list shows pending (…) — block empty/thin Draft before cloud.
      if (!widget.isBackfill &&
          def.kind == JourneyTaskKind.submitText &&
          _text.text.trim().length < 12) {
        setState(() {
          _busy = false;
          _error =
              'Add a short answer (at least a sentence), then Submit for a check.';
        });
        return;
      }

      if (widget.isBackfill) {
        await widget.journeyService.submitBackfill(
          session: widget.session,
          task: widget.task,
          submissionText: _text.text.trim(),
        );
      } else {
        await widget.journeyService.submitTask(
          session: widget.session,
          task: widget.task,
          submissionText: _text.text.trim(),
          attachedFileUrl: _fileUrl,
          calculatorChoiceTrackValue: _trackChoice,
          externalConfirmationRef: _tier2Ref.text.trim(),
        );
      }
      if (!mounted) return;
      // Why: only verified earns Step complete + list checkmark. needsRevision
      // must keep Submit usable — never pretend the step finished as (…).
      final verified = widget.task.status == JourneyTaskStatus.verified ||
          widget.task.status == JourneyTaskStatus.selfAttested;
      setState(() {
        _busy = false;
        if (verified) {
          _submissionCompletedThisOpen = true;
        } else {
          final feedback =
              scrubJourneyAiAuditFeedback(widget.task.aiAuditFeedback);
          _error = feedback.isNotEmpty
              ? feedback
              : 'Add more detail, then submit again for a check.';
        }
      });
      if (!verified) return;
      _notifyEmbeddedCompletedIfNeeded();
      unawaited(_handoffDraftToWorkspaceNotes());
      _maybeShowImpactNotice();
    } catch (e) {
      setState(() {
        _error = e.toString().contains('coming_soon')
            ? 'This stage is Coming soon.'
            : 'Could not submit. Check your connection and try again.';
        _busy = false;
      });
      debugPrint('task_submit_failed: $e');
    }
  }
}

/// Onboarding-style typing dots for Journey companion reveals.
class _CompanionTypingDots extends StatefulWidget {
  const _CompanionTypingDots({required this.color});

  final Color color;

  @override
  State<_CompanionTypingDots> createState() => _CompanionTypingDotsState();
}

class _CompanionTypingDotsState extends State<_CompanionTypingDots>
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
                    color: widget.color.withValues(alpha: 0.45 + 0.45 * lift),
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
