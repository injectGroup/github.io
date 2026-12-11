import 'dart:convert';
import 'dart:math';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/core/onboarding_actions.dart';
import 'package:gudgide/services/ai_consent_store.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/moderation.dart';

/// Shown when Community / Journey / Workspace fall back without a live model.
///
/// Why: members need an obvious next step (send again) — not only “AI offline”.
const String kGuideOfflineRecoveryCopy =
    'Guide is temporarily unavailable. Send another message to try again.';

/// Onboarding guide could not be reached (timeout, Functions error, Vertex down).
///
/// Why: onboarding must not impersonate the guide with canned chat — callers
/// show an honest message with Retry and keep the user's input unsaved.
class RagUnavailableException implements Exception {
  const RagUnavailableException(this.cause);

  final String cause;

  @override
  String toString() => 'RagUnavailableException($cause)';
}

/// Onboarding hit a per-session or per-device limit (not an outage).
///
/// Why: retrying cannot help, so the UI must say so instead of offering Retry.
class RagLimitReachedException extends RagUnavailableException {
  const RagLimitReachedException(this.userMessage)
      : super('resource-exhausted');

  /// Server-written copy, safe to show to the member.
  final String userMessage;
}

/// Pending or applied Workspace mutation suggested by the Vertex agent.
class WorkspaceAiAction {
  const WorkspaceAiAction({
    this.actionId,
    this.op,
    this.summary,
    this.needsConfirmation = false,
    this.applied = false,
  });

  final String? actionId;
  final String? op;
  final String? summary;
  final bool needsConfirmation;
  final bool applied;

  factory WorkspaceAiAction.fromMap(Map<dynamic, dynamic> data) {
    return WorkspaceAiAction(
      actionId: data['actionId']?.toString(),
      op: data['op']?.toString(),
      summary: data['summary']?.toString(),
      needsConfirmation: data['needsConfirmation'] == true,
      applied: data['applied'] == true,
    );
  }
}

/// `ragChat` surface for the private profile-setup assistant. It never
/// publishes to a room and does not use the member's free AI credits.
const kSetupSurface = 'setup';

class RagReply {
  RagReply({
    required this.text,
    required this.citations,
    required this.companion,
    this.checklist = const [],
    this.appActions = const [],
    this.hitl = false,
    this.escalationId,
    this.extract,
    this.stageComplete = false,
    this.reopenBriefing = false,
    this.offline = false,
    this.mode = 'rag',
    this.documentControl,
    this.roomMessageId,
    this.replyClientId,
    this.workspaceActions = const [],
    this.onboardingActions = const [],
    this.profileChanges = const [],
    this.toolsUsed = const [],
    this.proposals = const [],
    this.adminAgentSessionId,
    this.adminAgentTurnId,
  });

  final String text;
  final List<Map<String, String>> citations;

  /// In-app deep links: `{target, label}` matching [AppNavCatalog] ids.
  final List<Map<String, String>> appActions;
  final List<String> checklist;
  final bool hitl;
  final String? escalationId;
  final GuideCompanion companion;
  final Map<String, String>? extract;
  /// True only when the LLM (or careful offline) decided the field is ready.
  final bool stageComplete;

  /// Journey learn only: the member asked to revisit a finished briefing, so
  /// the sheet may unlock Finish briefing for one more submit.
  final bool reopenBriefing;
  final bool offline;
  final String mode;

  /// ISO Document Control metadata from the grounding doc (Tier 1 preferred).
  final Map<String, String>? documentControl;

  /// When community `roomId` was set, Admin SDK doc id for the AI room line.
  final String? roomMessageId;

  /// Stable client id used for optimistic → server merge.
  final String? replyClientId;

  /// Calendar/note proposals from propose_workspace_action.
  final List<WorkspaceAiAction> workspaceActions;

  /// Setup assistant only: profile fields the server just saved (for example
  /// `phoneNg`). The client reloads the profile when this is not empty.
  final List<String> profileChanges;

  /// Onboarding only: state changes the guide proposes. Not applied until the
  /// client policy ([OnboardingPolicy.review]) accepts them.
  final List<OnboardingAction> onboardingActions;

  /// Staff Insights: tool names used this turn (visible chips).
  final List<String> toolsUsed;

  /// Staff Insights: draft proposals (build-spec / knowledge review).
  final List<Map<String, dynamic>> proposals;

  final String? adminAgentSessionId;
  final String? adminAgentTurnId;

  /// Journey companion autofill payload when present on extract.
  String? get autofillText => extract?['autofillText'];
}

class RagAskContext {
  const RagAskContext({
    this.surface = 'community',
    this.stage,
    this.corridor,
    this.pathway,
    this.readinessStage,
    this.journeyEntryStageId,
    this.passportNationality,
    this.nationalities,
    this.travelPassportNationality,
    this.travelPassportNationalities,
    this.currentResidenceCountry,
    this.destinationCountry,
    this.householdStatus,
    this.futureFamilySponsorship,
    this.locationContextNote,
    this.history = const [],
    this.authEvent,
    this.onboardingState,
    this.journeyTaskId,
    this.journeyTaskTitle,
    this.journeyTaskLearnBody,
    this.journeyTaskKind,
    this.journeyPrimaryAction,
    this.journeyFormDraft,
    this.journeyCollectFields = const [],
    this.journeyProcessMap,
    this.journeyOpeningAskHint,
    this.journeyImpactAdvisory,
    this.roomId,
    this.replyClientId,
    this.insightsFilters,
    this.adminAgentSessionId,
  });

  final String surface;
  final String? stage;
  final String? corridor;
  final String? pathway;
  final String? readinessStage;
  final String? journeyEntryStageId;
  final String? passportNationality;
  final List<String>? nationalities;
  final String? travelPassportNationality;
  final List<String>? travelPassportNationalities;
  final String? currentResidenceCountry;
  final String? destinationCountry;
  final String? householdStatus;
  final String? futureFamilySponsorship;
  final String? locationContextNote;
  final List<Map<String, String>> history;

  /// Client-side Auth outcome for the LLM (never includes passwords).
  /// e.g. `{outcome: signed_in|wrong_password|registered|…, email: …}`.
  final Map<String, String>? authEvent;

  /// Onboarding snapshot ([OnboardingSnapshot.toMap]): collected fields, stage,
  /// allowed actions. Never includes passwords or confirmation codes.
  final Map<String, dynamic>? onboardingState;

  /// Journey companion: scoped to the open task workspace.
  final String? journeyTaskId;
  final String? journeyTaskTitle;
  final String? journeyTaskLearnBody;

  /// Task kind name (`learn`, `submitText`, …) for end-of-process coaching.
  final String? journeyTaskKind;

  /// Exact primary-button label on the sheet (e.g. Submit for a check).
  final String? journeyPrimaryAction;

  /// Live Your answer / Notes text on the Journey sheet (not the chat Reply).
  final String? journeyFormDraft;

  /// Subset of relocationProfile keys this task may ask/extract.
  final List<String> journeyCollectFields;

  /// Stage → step outline for this member's pathway (companion process drift).
  final String? journeyProcessMap;

  /// Catalogue openingAsk as theme fuel only — the LLM paraphrases; never recite.
  final String? journeyOpeningAskHint;

  /// Ordered downstream revisit advice after an upstream re-finish.
  final String? journeyImpactAdvisory;

  /// When set, `ragChat` also publishes the AI reply into this Tier 1 room.
  final String? roomId;

  /// Stable id so optimistic AI bubbles merge with the published room doc.
  final String? replyClientId;

  /// Admin Ask Insights: corridor / lifecycle / timeframe filters.
  final Map<String, String>? insightsFilters;

  /// Admin Ask Insights: stable session id for analytics logging.
  final String? adminAgentSessionId;
}

/// A question the member asked before agreeing to AI processing.
class _PendingQuestion {
  const _PendingQuestion({required this.message, required this.context});

  final String message;
  final RagAskContext context;
}

/// Calls Cloud Function `ragChat` (Vertex Gemini). Conversational — not a form parser.
class RagClient {
  RagClient({
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
    AiConsentStore? consentStore,
    AiConsentProfileStore? consentProfile,
  })  : _functionsOverride = functions,
        _authOverride = auth,
        _consentStore = consentStore ?? AiConsentStore(),
        _consentProfile = consentProfile ?? AiConsentProfileStore();

  final FirebaseFunctions? _functionsOverride;
  final FirebaseAuth? _authOverride;
  final AiConsentStore _consentStore;
  final AiConsentProfileStore _consentProfile;

  /// Why: the member's first question waits here while the consent prompt is
  /// answered, so it is answered after "I agree" rather than lost.
  _PendingQuestion? _pendingQuestion;

  FirebaseFunctions get _functions =>
      _functionsOverride ?? FirebaseFunctions.instance;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  /// Give Vertex time to reason; offline only after this.
  static const onboardingTimeout = Duration(seconds: 40);

  /// Why: ties registration turns together so the server can cap a session.
  /// Not a secret — the per-IP cap bounds anyone who rotates it.
  static final String _onboardingSessionId = _newSessionId();

  static String _newSessionId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  static const communityTimeout = Duration(seconds: 55);

  /// Why: Journey often does Search + tool rounds + freedom/hollow retry;
  /// a 55s client cut shows “Guide temporarily unavailable” while the
  /// server is still recovering a valid reply.
  static const journeyTimeout = Duration(seconds: 90);

  static final _questionLike = RegExp(
    r"(\?|^(can|could|what|why|how|do|does|is|are|will|would|should|may|i)\b)",
    caseSensitive: false,
  );

  static final _guideMention = RegExp(
    r'@\s*(ai|gudgide|guide)\b',
    caseSensitive: false,
  );

  /// Why: AI-first community — questions and @gudgide prompts get an in-room
  /// guide reply; plain chatter stays peer-to-peer (audit still runs async).
  static bool wantsCommunityGuideReply(String message) {
    final text = message.trim();
    if (text.isEmpty) return false;
    if (_guideMention.hasMatch(text)) return true;
    return _questionLike.hasMatch(text);
  }

  /// Why: Free Community Lounge spends starter credits only on explicit
  /// @gudgide / @ai / @guide — not on every question-shaped peer post.
  static bool wantsLoungeGuideReply(String message) {
    final text = message.trim();
    if (text.isEmpty) return false;
    return _guideMention.hasMatch(text);
  }

  /// Every AI turn goes through here. The member must agree to AI processing
  /// first; until then the guide sends only fixed copy and no model call.
  ///
  /// Why: Apple 5.1.2(i) needs explicit permission before personal data goes to
  /// a third-party AI, and a refusal must stop the calls, not just hide them.
  Future<RagReply> ask(
    String message, {
    RagAskContext context = const RagAskContext(),
  }) async {
    final uid = _currentUid();
    final record = await _loadConsentRecord(uid);
    final reply = classifyAiConsentReply(message);
    final pending = _pendingQuestion;
    _pendingQuestion = null;
    final action = nextAiConsentAction(
      status: record?.status ?? AiConsentStatus.unknown,
      hasPendingQuestion: pending != null,
      reply: reply,
    );

    switch (action) {
      case AiConsentAction.answer:
        return _callRagChat(message, context);
      case AiConsentAction.acceptAndAnswerPending:
        await _recordConsentDecision(granted: true, uid: uid);
        return _callRagChat(pending!.message, pending.context);
      case AiConsentAction.acceptOnly:
        await _recordConsentDecision(granted: true, uid: uid);
        return _consentReply(AiConsentCopy.agreed);
      case AiConsentAction.declineAck:
        await _recordConsentDecision(granted: false, uid: uid);
        return _consentReply(AiConsentCopy.declined);
      case AiConsentAction.declinedSilence:
        return _consentReply(AiConsentCopy.declined);
      case AiConsentAction.unclearAskAgain:
        _pendingQuestion = pending;
        return _consentReply(AiConsentCopy.unclear);
      case AiConsentAction.promptMember:
        // Why: only a real question is held. A bare "yes" is not a question.
        _pendingQuestion = reply == AiConsentReply.unclear
            ? _PendingQuestion(message: message, context: context)
            : null;
        return _consentReply(AiConsentCopy.prompt);
    }
  }

  /// Settings switch: the member turns the AI guide on or off.
  Future<void> setAiConsent({required bool granted}) =>
      _recordConsentDecision(granted: granted, uid: _currentUid());

  /// Why: without a signed-in user (or before Firebase starts) the decision is
  /// kept on the device only and copied to the account on a later message.
  String? _currentUid() {
    try {
      return _auth.currentUser?.uid;
    } catch (e) {
      debugPrint('ai_consent: auth unavailable (${e.runtimeType})');
      return null;
    }
  }

  /// Whether the member has agreed for the current notice version.
  ///
  /// Why: reads the same record the chat gate uses (device, then the account
  /// copy), so Settings never shows "off" for a member the server will answer.
  Future<bool> aiConsentGranted() async {
    final record = await _loadConsentRecord(_currentUid());
    return record?.status == AiConsentStatus.granted;
  }

  /// Reads the device decision, or the saved one on the account when this is a
  /// new device. Pushes a decision that has not reached the account yet.
  Future<AiConsentRecord?> _loadConsentRecord(String? uid) async {
    var record = await _consentStore.load();
    if (record == null && uid != null) {
      try {
        final remote = await _consentProfile.read(uid);
        if (remote != null) {
          await _consentStore.save(remote);
          record = remote;
        }
      } catch (e) {
        debugPrint('ai_consent: could not read account copy (${e.runtimeType})');
      }
    }
    if (record != null && !record.synced && uid != null) {
      record = await _syncConsent(uid, record);
    }
    return record;
  }

  Future<void> _recordConsentDecision({
    required bool granted,
    required String? uid,
  }) async {
    final record = AiConsentRecord(
      granted: granted,
      version: aiConsentVersion,
      decidedAt: DateTime.now(),
    );
    await _consentStore.save(record);
    if (uid != null) await _syncConsent(uid, record);
  }

  /// Returns the synced record, or the unsynced one if the write failed. The
  /// failure is logged and retried on the next message, so it is not hidden.
  Future<AiConsentRecord> _syncConsent(String uid, AiConsentRecord record) async {
    try {
      await _consentProfile.write(uid, record);
    } catch (e) {
      debugPrint('ai_consent: account sync failed (${e.runtimeType}); will retry');
      return record;
    }
    final synced = record.markSynced();
    await _consentStore.save(synced);
    return synced;
  }

  RagReply _consentReply(String text) => RagReply(
        text: text,
        citations: const [],
        companion: GuideCompanion.general,
      );

  Future<RagReply> _callRagChat(String message, RagAskContext context) async {
    final companionHint = CompanionRouter.forMessage(message);
    final isOnboarding = context.surface == 'onboarding';
    final isSetup = context.surface == kSetupSurface;
    final isJourney = context.surface == 'journey';
    final timeout = isOnboarding
        ? onboardingTimeout
        : isJourney
            ? journeyTimeout
            : communityTimeout;

    try {
      final callable = _functions.httpsCallable(
        'ragChat',
        options: HttpsCallableOptions(timeout: timeout),
      );
      final payload = <String, dynamic>{
        'message': message,
        'surface': context.surface,
        'companionHint': companionHint.name,
        // Why: the server refuses the call unless this matches its own version.
        'aiConsentVersion': aiConsentVersion,
        if (isOnboarding) 'sessionId': _onboardingSessionId,
        if (context.stage != null) 'stage': context.stage,
        if (context.corridor != null) 'corridor': context.corridor,
        if (context.pathway != null) 'pathway': context.pathway,
        if (context.readinessStage != null)
          'readinessStage': context.readinessStage,
        if (context.journeyEntryStageId != null)
          'journeyEntryStageId': context.journeyEntryStageId,
        if (context.passportNationality != null)
          'passportNationality': context.passportNationality,
        if (context.nationalities != null && context.nationalities!.isNotEmpty)
          'nationalities': context.nationalities,
        if (context.travelPassportNationality != null)
          'travelPassportNationality': context.travelPassportNationality,
        if (context.travelPassportNationalities != null &&
            context.travelPassportNationalities!.isNotEmpty)
          'travelPassportNationalities': context.travelPassportNationalities,
        if (context.currentResidenceCountry != null)
          'currentResidenceCountry': context.currentResidenceCountry,
        if (context.destinationCountry != null)
          'destinationCountry': context.destinationCountry,
        if (context.householdStatus != null)
          'householdStatus': context.householdStatus,
        if (context.futureFamilySponsorship != null)
          'futureFamilySponsorship': context.futureFamilySponsorship,
        if (context.locationContextNote != null)
          'locationContextNote': context.locationContextNote,
        if (context.history.isNotEmpty) 'history': context.history,
        if (context.journeyTaskId != null) 'journeyTaskId': context.journeyTaskId,
        if (context.journeyTaskTitle != null)
          'journeyTaskTitle': context.journeyTaskTitle,
        if (context.journeyTaskLearnBody != null)
          'journeyTaskLearnBody': context.journeyTaskLearnBody,
        if (context.journeyTaskKind != null)
          'journeyTaskKind': context.journeyTaskKind,
        if (context.journeyPrimaryAction != null)
          'journeyPrimaryAction': context.journeyPrimaryAction,
        if (context.journeyFormDraft != null)
          'journeyFormDraft': context.journeyFormDraft,
        if (context.journeyCollectFields.isNotEmpty)
          'journeyCollectFields': context.journeyCollectFields,
        if (context.journeyProcessMap != null)
          'journeyProcessMap': context.journeyProcessMap,
        if (context.journeyOpeningAskHint != null)
          'journeyOpeningAskHint': context.journeyOpeningAskHint,
        if (context.journeyImpactAdvisory != null &&
            context.journeyImpactAdvisory!.trim().isNotEmpty)
          'journeyImpactAdvisory': context.journeyImpactAdvisory!.trim(),
        if (context.authEvent != null && context.authEvent!.isNotEmpty)
          'authEvent': context.authEvent,
        if (context.onboardingState != null)
          'onboardingState': context.onboardingState,
        if (context.roomId != null && context.roomId!.trim().isNotEmpty)
          'roomId': context.roomId!.trim(),
        if (context.replyClientId != null &&
            context.replyClientId!.trim().isNotEmpty)
          'replyClientId': context.replyClientId!.trim(),
        if (context.insightsFilters != null &&
            context.insightsFilters!.isNotEmpty)
          'insightsFilters': context.insightsFilters,
        if (context.adminAgentSessionId != null &&
            context.adminAgentSessionId!.trim().isNotEmpty)
          'adminAgentSessionId': context.adminAgentSessionId!.trim(),
      };
      final result = await callable.call(payload).timeout(timeout);
      final data = Map<String, dynamic>.from(result.data as Map);
      return _fromFunctionData(data, fallbackCompanion: companionHint);
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'failed-precondition' &&
          e.message == aiConsentRequiredMessage) {
        // Why: the server's copy of consent is missing, so the member is asked
        // again. Falling back to the offline guide would answer without consent.
        await _consentStore.clear();
        _pendingQuestion = _PendingQuestion(message: message, context: context);
        return _consentReply(AiConsentCopy.consentNotConfirmed);
      }
      if (e.code == 'resource-exhausted') {
        final copy = e.message?.trim() ?? '';
        if (isOnboarding) throw RagLimitReachedException(copy);
        if (isSetup) return _setupReply(copy);
        return _allowanceReply(copy, companionHint);
      }
      if (isOnboarding) {
        return _onboardingUnavailable(
          message,
          authEvent: context.authEvent,
          cause: e.code,
        );
      }
      if (isSetup) return _setupReply('');
      // Why: Journey process chat must not dump Path A disclaimer paragraphs offline.
      if (context.surface == 'journey') {
        return RagReply(
          companion: companionHint,
          text: kGuideOfflineRecoveryCopy,
          citations: const [],
          offline: true,
          mode: 'offline',
        );
      }
      return _offlineCommunity(
        message,
        companionHint,
        note: kGuideOfflineRecoveryCopy,
      );
    } catch (e) {
      if (isOnboarding) {
        return _onboardingUnavailable(
          message,
          authEvent: context.authEvent,
          cause: e.runtimeType.toString(),
        );
      }
      if (isSetup) return _setupReply('');
      if (context.surface == 'journey') {
        return RagReply(
          companion: companionHint,
          text: kGuideOfflineRecoveryCopy,
          citations: const [],
          offline: true,
          mode: 'offline',
        );
      }
      return _offlineCommunity(
        message,
        companionHint,
        note: kGuideOfflineRecoveryCopy,
      );
    }
  }

  RagReply _fromFunctionData(
    Map<String, dynamic> data, {
    required GuideCompanion fallbackCompanion,
  }) {
    final companionName = data['companion'] as String?;
    final companion = companionName == 'agency'
        ? GuideCompanion.agency
        : companionName == 'general'
            ? GuideCompanion.general
            : fallbackCompanion;

    final rawCitations = data['citations'];
    final citations = <Map<String, String>>[];
    if (rawCitations is List) {
      for (final c in rawCitations) {
        if (c is Map) {
          final title = c['title']?.toString() ?? 'Source';
          final url = c['url']?.toString() ?? '';
          if (url.isEmpty) continue;
          final stale = c['stale'] == true;
          citations.add({
            'title': stale ? '$title (may be outdated)' : title,
            'url': url,
          });
        }
      }
    }

    final checklist = <String>[];
    final rawChecklist = data['checklist'];
    if (rawChecklist is List) {
      for (final s in rawChecklist) {
        checklist.add(s.toString());
      }
    }

    Map<String, String>? extract;
    final rawExtract = data['extract'];
    if (rawExtract is Map) {
      extract = <String, String>{};
      for (final entry in rawExtract.entries) {
        final key = entry.key.toString();
        final value = entry.value;
        if (value == null) continue;
        // Why: keep autofillText / string leaves; JSON-encode nested maps so
        // act-loop milestones remain parseable on the Journey sheet.
        var asText = value is String ? value : value.toString();
        if (value is Map || value is List) {
          try {
            asText = jsonEncode(value);
          } catch (_) {
            asText = value.toString();
          }
        }
        if (asText.trim().isEmpty) continue;
        extract[key] = asText;
      }
      if (extract.isEmpty) extract = null;
    }
    // Why: some callable payloads surface autofillText at the top level when
    // nested extract was truncated — still unlock Journey Your answer.
    final topAutofill = data['autofillText']?.toString().trim();
    if (topAutofill != null && topAutofill.isNotEmpty) {
      extract = {...?extract, 'autofillText': topAutofill};
    }

    // Why: web callable payloads sometimes surface non-String JSON values.
    final text = data['text']?.toString().trim();
    // Why: explicit true wins (Journey ready-to-submit may omit extract).
    // Also accept string "true" from odd web/callable serialisation.
    final rawComplete = data['stageComplete'];
    final stageComplete = rawComplete == true ||
        rawComplete == 'true' ||
        ((rawComplete != false && rawComplete != 'false') && extract != null);

    Map<String, String>? documentControl;
    final rawControl = data['documentControl'];
    if (rawControl is Map) {
      documentControl = rawControl.map(
        (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
      )..removeWhere((k, v) => v.trim().isEmpty);
      if (documentControl.isEmpty) documentControl = null;
    }

    final workspaceActions = <WorkspaceAiAction>[];
    final rawActions = data['workspaceActions'];
    if (rawActions is List) {
      for (final item in rawActions) {
        if (item is Map) {
          workspaceActions.add(WorkspaceAiAction.fromMap(item));
        }
      }
    }

    final appActions = <Map<String, String>>[];
    final rawAppActions = data['appActions'];
    if (rawAppActions is List) {
      for (final item in rawAppActions) {
        if (item is! Map) continue;
        final target = item['target']?.toString().trim() ?? '';
        if (target.isEmpty) continue;
        final label = item['label']?.toString().trim() ?? '';
        appActions.add({
          'target': target,
          if (label.isNotEmpty) 'label': label,
        });
      }
    }

    final onboardingActions = <OnboardingAction>[];
    final rawOnboardingActions = data['onboardingActions'];
    if (rawOnboardingActions is List) {
      for (final item in rawOnboardingActions) {
        final action = OnboardingAction.fromMap(item);
        if (action != null) onboardingActions.add(action);
      }
    }

    final profileChanges = <String>[];
    final rawChanges = data['profileChanges'];
    if (rawChanges is List) {
      for (final item in rawChanges) {
        if (item is Map && item['applied'] == true) {
          final field = item['field']?.toString().trim() ?? '';
          if (field.isNotEmpty) profileChanges.add(field);
        }
      }
    }

    final toolsUsed = <String>[];
    final rawTools = data['toolsUsed'];
    if (rawTools is List) {
      for (final t in rawTools) {
        final s = t.toString().trim();
        if (s.isNotEmpty) toolsUsed.add(s);
      }
    }

    final proposals = <Map<String, dynamic>>[];
    final rawProposals = data['proposals'];
    if (rawProposals is List) {
      for (final item in rawProposals) {
        if (item is Map) {
          proposals.add(Map<String, dynamic>.from(item));
        }
      }
    }

    return RagReply(
      text: (text != null && text.isNotEmpty) ? text : 'No reply from the guide.',
      // Why: empty citations is valid — never pad with a shared visas/sponsor pack.
      citations: citations,
      appActions: appActions,
      checklist: checklist,
      companion: companion,
      hitl: data['hitl'] == true,
      escalationId: data['escalationId']?.toString(),
      extract: extract,
      // Why: Journey end-of-process sets stageComplete without extract.
      stageComplete: data['stageComplete'] == true ? true : stageComplete,
      reopenBriefing: data['reopenBriefing'] == true,
      offline: data['mode'] == 'offline',
      mode: data['mode']?.toString() ?? 'rag',
      documentControl: documentControl,
      roomMessageId: data['roomMessageId']?.toString(),
      replyClientId: data['replyClientId']?.toString(),
      workspaceActions: workspaceActions,
      onboardingActions: onboardingActions,
      profileChanges: profileChanges,
      toolsUsed: toolsUsed,
      proposals: proposals,
      adminAgentSessionId: data['adminAgentSessionId']?.toString(),
      adminAgentTurnId: data['adminAgentTurnId']?.toString(),
    );
  }

  /// Onboarding never fakes the guide: known Auth outcomes get a template,
  /// everything else surfaces as [RagUnavailableException] so the UI can offer
  /// Retry without advancing or saving anything.
  RagReply _onboardingUnavailable(
    String message, {
    Map<String, String>? authEvent,
    required String cause,
  }) {
    final templated = _offlineAuthNarration(message, authEvent);
    if (templated != null) return templated;
    throw RagUnavailableException(cause);
  }

  /// Templated narration for Auth outcomes the client already knows (signed in,
  /// registered, code matched, …). Returns null for anything conversational —
  /// the guide must not be faked when Vertex is down.
  RagReply? _offlineAuthNarration(
    String message,
    Map<String, String>? authEvent,
  ) {
    final outcome = authEvent?['outcome']?.trim() ?? '';

    RagReply templated(
      String text, {
      required bool stageComplete,
      Map<String, String>? extract,
    }) {
      return RagReply(
        companion: GuideCompanion.general,
        text: text,
        citations: const [],
        stageComplete: stageComplete,
        extract: extract,
        offline: true,
        mode: 'offline',
      );
    }

    switch (outcome) {
      case 'signed_in':
        final verified = authEvent?['emailVerified'] == 'true';
        return templated(
          verified
              ? 'Welcome back — you’re signed in. Let’s keep going with your guide.'
              : 'Welcome back — you’re signed in. Please enter the confirmation '
                  'number we email you so we can verify this account.',
          stageComplete: true,
          extract: {'intent': verified ? 'continue' : 'awaitOtp'},
        );
      case 'registered':
        return templated(
          'Account created. Check your inbox for a confirmation number, then '
          'type it here.',
          stageComplete: true,
          extract: {'intent': 'awaitOtp'},
        );
      case 'otp_verified':
        return templated(
          'Email confirmed — that code matched. You’re verified; let’s keep '
          'going with your guide.',
          stageComplete: true,
          extract: {'intent': 'continue'},
        );
      case 'otp_failed':
        return templated(
          'That code did not match. Please check your email and try the '
          '6-digit confirmation number again.',
          stageComplete: false,
          extract: {'intent': 'awaitOtp'},
        );
      case 'wrong_password':
        final typed = message.trim();
        if (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(typed)) {
          return templated(
            'Got it — we’ll use ${typed.toLowerCase()} for a new account. '
            'Create a password (at least 8 characters). Your details are secure.',
            stageComplete: true,
            extract: {'intent': 'switchEmail', 'email': typed.toLowerCase()},
          );
        }
        final emailHint = authEvent?['email']?.trim();
        return templated(
          emailHint == null || emailHint.isEmpty
              ? 'That password didn’t match. Enter the correct password for this '
                  'email, or type a different email to create a new account.'
              : 'That password didn’t match $emailHint. Enter the correct '
                  'password, or type a different email to sign up instead.',
          stageComplete: false,
          extract: {'intent': 'retryPassword'},
        );
    }
    return null;
  }

  /// Setup helper unavailable or capped for the day. Why not the community
  /// offline guide: factual immigration copy is no use here, and the member can
  /// always finish by hand on Profile.
  RagReply _setupReply(String serverCopy) {
    return RagReply(
      companion: GuideCompanion.general,
      text: serverCopy.isNotEmpty
          ? serverCopy
          : 'Setup help is not available right now. You can finish everything '
              'yourself on Profile.',
      citations: const [],
      appActions: const [
        {'target': 'profile.identity', 'label': 'Open Profile'},
      ],
      mode: 'setup_unavailable',
    );
  }

  /// Shown as the guide's bubble when the AI allowance is used up, with a
  /// chip to the Plan screen. Why a reply (not an exception): every caller
  /// already renders a [RagReply], so the member sees it in place.
  RagReply _allowanceReply(String serverCopy, GuideCompanion companion) {
    return RagReply(
      companion: companion,
      text: serverCopy.isNotEmpty
          ? serverCopy
          : "Oops — looks like you're out of AI messages 💬 "
              'Open [Plan](app:plan.home) when you are ready for more.',
      citations: const [],
      // Why: Plan is underlined inside the bubble via AiMessageText app links.
      appActions: const [],
      mode: 'quota',
    );
  }

  RagReply _offlineCommunity(
    String message,
    GuideCompanion companion, {
    required String note,
  }) {
    if (ModerationService.looksLikePersonalAdvice(message)) {
      return RagReply(
        companion: GuideCompanion.agency,
        text:
            '$note I am an AI and cannot give personalised immigration advice. For your own circumstances, use an adviser regulated by the Immigration Advice Authority.',
        citations: const [
          {
            'title': 'Immigration Advice Authority — find an adviser',
            'url':
                'https://portal.immigrationadviceauthority.gov.uk/find-an-adviser',
          },
        ],
        hitl: true,
        escalationId: 'local-esc-${DateTime.now().millisecondsSinceEpoch}',
        offline: true,
        mode: 'hitl',
      );
    }

    if (companion == GuideCompanion.agency) {
      return RagReply(
        companion: GuideCompanion.agency,
        text:
            '$note Until then, keep appointment notes ready and use official booking channels only.',
        checklist: const [
          'Note the appointment you need and its deadline',
          'Keep passport / CoS or CAS details ready',
          'Use only official VFS/TLS / GOV.UK channels',
        ],
        // Why: offline recovery is not a grounded answer — no fake ref pack.
        citations: const [],
        offline: true,
        mode: 'offline',
      );
    }

    return RagReply(
      companion: GuideCompanion.general,
      text:
          '$note Until then, check GOV.UK for your route and prepare documents from published checklists.',
      checklist: const [
        'Confirm visa route on GOV.UK',
        'Verify sponsor on the official register',
        'Prepare financial evidence per published rules',
      ],
      citations: const [],
      offline: true,
      mode: 'offline',
    );
  }

  bool get isSignedIn => _auth.currentUser != null;
}
