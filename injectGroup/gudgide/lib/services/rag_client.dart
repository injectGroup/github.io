import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/moderation.dart';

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
    this.offline = false,
    this.mode = 'rag',
    this.documentControl,
    this.roomMessageId,
    this.replyClientId,
    this.workspaceActions = const [],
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
    this.currentResidenceCountry,
    this.destinationCountry,
    this.householdStatus,
    this.futureFamilySponsorship,
    this.locationContextNote,
    this.history = const [],
    this.authEvent,
    this.journeyTaskId,
    this.journeyTaskTitle,
    this.journeyTaskWhy,
    this.journeyTaskLearnBody,
    this.journeyTaskKind,
    this.journeyPrimaryAction,
    this.journeyCollectFields = const [],
    this.roomId,
    this.replyClientId,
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
  final String? currentResidenceCountry;
  final String? destinationCountry;
  final String? householdStatus;
  final String? futureFamilySponsorship;
  final String? locationContextNote;
  final List<Map<String, String>> history;

  /// Client-side Auth outcome for the LLM (never includes passwords).
  /// e.g. `{outcome: signed_in|wrong_password|registered|…, email: …}`.
  final Map<String, String>? authEvent;

  /// Journey companion: scoped to the open task workspace.
  final String? journeyTaskId;
  final String? journeyTaskTitle;
  final String? journeyTaskWhy;
  final String? journeyTaskLearnBody;

  /// Task kind name (`learn`, `submitText`, …) for end-of-process coaching.
  final String? journeyTaskKind;

  /// Exact primary-button label on the sheet (e.g. Submit for a check).
  final String? journeyPrimaryAction;

  /// Subset of relocationProfile keys this task may ask/extract.
  final List<String> journeyCollectFields;

  /// When set, `ragChat` also publishes the AI reply into this Tier 1 room.
  final String? roomId;

  /// Stable id so optimistic AI bubbles merge with the published room doc.
  final String? replyClientId;
}

/// Calls Cloud Function `ragChat` (Vertex Gemini). Conversational — not a form parser.
class RagClient {
  RagClient({
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
  })  : _functionsOverride = functions,
        _authOverride = auth;

  final FirebaseFunctions? _functionsOverride;
  final FirebaseAuth? _authOverride;

  FirebaseFunctions get _functions =>
      _functionsOverride ?? FirebaseFunctions.instance;

  FirebaseAuth get _auth => _authOverride ?? FirebaseAuth.instance;

  /// Give Vertex time to reason; offline only after this.
  static const onboardingTimeout = Duration(seconds: 40);

  static const communityTimeout = Duration(seconds: 55);

  static const sources = [
    {
      'title': 'UK visas and immigration',
      'url': 'https://www.gov.uk/browse/visas-immigration',
    },
    {
      'title': 'Register of licensed sponsors (workers)',
      'url':
          'https://www.gov.uk/government/publications/register-of-licensed-sponsors-workers',
    },
    {
      'title': 'Register of student sponsors',
      'url':
          'https://www.gov.uk/government/publications/register-of-licensed-sponsors-students',
    },
  ];

  static final _questionLike = RegExp(
    r"(\?|^(can|could|what|why|how|do|does|is|are|will|would|should|may|i)\b)",
    caseSensitive: false,
  );

  static final _guideMention = RegExp(
    r'@\s*(ai|gudgide|guide)\b',
    caseSensitive: false,
  );

  static final _nameToken = RegExp(r"^[A-Za-z][A-Za-z'\-]{1,39}$");

  /// Why: AI-first community — questions and @gudgide prompts get an in-room
  /// guide reply; plain chatter stays peer-to-peer (audit still runs async).
  static bool wantsCommunityGuideReply(String message) {
    final text = message.trim();
    if (text.isEmpty) return false;
    if (_guideMention.hasMatch(text)) return true;
    return _questionLike.hasMatch(text);
  }

  Future<RagReply> ask(
    String message, {
    RagAskContext context = const RagAskContext(),
  }) async {
    final companionHint = CompanionRouter.forMessage(message);
    final isOnboarding = context.surface == 'onboarding';
    final timeout = isOnboarding ? onboardingTimeout : communityTimeout;

    try {
      final callable = _functions.httpsCallable(
        'ragChat',
        options: HttpsCallableOptions(timeout: timeout),
      );
      final payload = <String, dynamic>{
        'message': message,
        'surface': context.surface,
        'companionHint': companionHint.name,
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
        if (context.journeyTaskWhy != null)
          'journeyTaskWhy': context.journeyTaskWhy,
        if (context.journeyTaskLearnBody != null)
          'journeyTaskLearnBody': context.journeyTaskLearnBody,
        if (context.journeyTaskKind != null)
          'journeyTaskKind': context.journeyTaskKind,
        if (context.journeyPrimaryAction != null)
          'journeyPrimaryAction': context.journeyPrimaryAction,
        if (context.journeyCollectFields.isNotEmpty)
          'journeyCollectFields': context.journeyCollectFields,
        if (context.authEvent != null && context.authEvent!.isNotEmpty)
          'authEvent': context.authEvent,
        if (context.roomId != null && context.roomId!.trim().isNotEmpty)
          'roomId': context.roomId!.trim(),
        if (context.replyClientId != null &&
            context.replyClientId!.trim().isNotEmpty)
          'replyClientId': context.replyClientId!.trim(),
      };
      final result = await callable.call(payload).timeout(timeout);
      final data = Map<String, dynamic>.from(result.data as Map);
      return _fromFunctionData(data, fallbackCompanion: companionHint);
    } on FirebaseFunctionsException catch (e) {
      if (isOnboarding) {
        return _offlineOnboarding(
          message,
          context.stage,
          companionHint,
          authEvent: context.authEvent,
        );
      }
      return _offlineCommunity(
        message,
        companionHint,
        note: 'AI offline (${e.code}). Showing cached factual guidance.',
      );
    } catch (_) {
      if (isOnboarding) {
        return _offlineOnboarding(
          message,
          context.stage,
          companionHint,
          authEvent: context.authEvent,
        );
      }
      return _offlineCommunity(
        message,
        companionHint,
        note: 'AI offline. Showing cached factual guidance.',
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
      extract = rawExtract.map(
        (k, v) => MapEntry(k.toString(), v?.toString() ?? ''),
      )..removeWhere((k, v) => v.trim().isEmpty);
      if (extract.isEmpty) extract = null;
    }

    // Why: web callable payloads sometimes surface non-String JSON values.
    final text = data['text']?.toString().trim();
    // Why: explicit true wins (Journey ready-to-submit may omit extract).
    final stageComplete = data['stageComplete'] == true ||
        (data['stageComplete'] != false && extract != null);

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

    return RagReply(
      text: (text != null && text.isNotEmpty) ? text : 'No reply from the guide.',
      citations: citations.isEmpty ? sources : citations,
      appActions: appActions,
      checklist: checklist,
      companion: companion,
      hitl: data['hitl'] == true,
      escalationId: data['escalationId']?.toString(),
      extract: extract,
      // Why: Journey end-of-process sets stageComplete without extract.
      stageComplete: data['stageComplete'] == true ? true : stageComplete,
      offline: data['mode'] == 'offline',
      mode: data['mode']?.toString() ?? 'rag',
      documentControl: documentControl,
      roomMessageId: data['roomMessageId']?.toString(),
      replyClientId: data['replyClientId']?.toString(),
      workspaceActions: workspaceActions,
    );
  }

  /// Offline must never invent a name from a question sentence.
  RagReply _offlineOnboarding(
    String message,
    String? stage,
    GuideCompanion companion, {
    Map<String, String>? authEvent,
  }) {
    final trimmed = message.trim();
    final outcome = authEvent?['outcome']?.trim() ?? '';

    if (outcome == 'signed_in') {
      final verified = authEvent?['emailVerified'] == 'true';
      return RagReply(
        companion: GuideCompanion.general,
        text: verified
            ? 'Welcome back — you’re signed in. Let’s keep going with your guide.'
            : 'Welcome back — you’re signed in. Please enter the confirmation '
                'number we email you so we can verify this account.',
        citations: const [],
        stageComplete: true,
        extract: {'intent': verified ? 'continue' : 'awaitOtp'},
        offline: true,
        mode: 'offline',
      );
    }
    if (outcome == 'registered') {
      return RagReply(
        companion: GuideCompanion.general,
        text:
            'Account created. Check your inbox for a confirmation number, then '
            'type it here.',
        citations: const [],
        stageComplete: true,
        extract: {'intent': 'awaitOtp'},
        offline: true,
        mode: 'offline',
      );
    }
    if (outcome == 'otp_verified') {
      return RagReply(
        companion: GuideCompanion.general,
        text:
            'Email confirmed — that code matched. You’re verified; let’s keep '
            'going with your guide.',
        citations: const [],
        stageComplete: true,
        extract: {'intent': 'continue'},
        offline: true,
        mode: 'offline',
      );
    }
    if (outcome == 'otp_failed' ||
        outcome == 'otp_invalid' ||
        stage == 'awaitOtp') {
      final invalidFormat = outcome == 'otp_invalid';
      return RagReply(
        companion: GuideCompanion.general,
        text: invalidFormat
            ? 'That doesn’t look like the 6-digit confirmation number from your '
                'email. Type just the digits and try again.'
            : 'That code did not match. Please check your email and try the '
                '6-digit confirmation number again.',
        citations: const [],
        stageComplete: false,
        extract: {'intent': 'awaitOtp'},
        offline: true,
        mode: 'offline',
      );
    }
    if (_questionLike.hasMatch(trimmed) &&
        outcome != 'signed_in' &&
        outcome != 'registered' &&
        outcome != 'otp_verified' &&
        outcome != 'otp_failed' &&
        outcome != 'otp_invalid') {
      final nudge = switch (stage) {
        'firstName' => 'When you’re ready, what’s your first name?',
        'lastName' => 'When you’re ready, what’s your last name?',
        'email' => 'When you’re ready, what email should we use?',
        'existingAccount' =>
          'Enter the correct password, or a different email to create a new account.',
        'awaitOtp' =>
          'When you’re ready, type the 6-digit confirmation number from your email.',
        _ => 'How else can I help with this step?',
      };
      return RagReply(
        companion: GuideCompanion.general,
        text:
            'Yes — I’m here to talk that through. You need a private account '
            '(name, email, password) to use gudgide. Your details are secure. '
            '$nudge',
        citations: const [],
        stageComplete: false,
        offline: true,
        mode: 'offline',
      );
    }

    if (outcome == 'wrong_password' || stage == 'existingAccount') {
      final emailHint = authEvent?['email']?.trim();
      if (trimmed.contains('@') &&
          RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(trimmed)) {
        return RagReply(
          companion: GuideCompanion.general,
          text:
              'Got it — we’ll use ${trimmed.toLowerCase()} for a new account. '
              'Create a password (at least 8 characters). Your details are secure.',
          citations: const [],
          stageComplete: true,
          extract: {
            'intent': 'switchEmail',
            'email': trimmed.toLowerCase(),
          },
          offline: true,
          mode: 'offline',
        );
      }
      return RagReply(
        companion: GuideCompanion.general,
        text: emailHint == null || emailHint.isEmpty
            ? 'That password didn’t match. Enter the correct password for this '
                'email, or type a different email to create a new account.'
            : 'That password didn’t match $emailHint. Enter the correct '
                'password, or type a different email to sign up instead.',
        citations: const [],
        stageComplete: false,
        extract: {'intent': 'retryPassword'},
        offline: true,
        mode: 'offline',
      );
    }

    final parts =
        trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final looksLikeNamePhrase = parts.isNotEmpty &&
        parts.length <= 3 &&
        parts.every(_nameToken.hasMatch);

    if (stage == 'firstName' && looksLikeNamePhrase) {
      final extract = <String, String>{'firstName': parts.first};
      if (parts.length > 1) {
        extract['lastName'] = parts.sublist(1).join(' ');
      }
      return RagReply(
        companion: GuideCompanion.general,
        text: parts.length > 1
            ? 'Nice to meet you, ${parts.first}. What email address should we use for your account?'
            : 'Nice to meet you, ${parts.first}. What’s your last name?',
        extract: extract,
        stageComplete: true,
        offline: true,
        mode: 'offline',
        citations: const [],
      );
    }
    if (stage == 'lastName' && looksLikeNamePhrase) {
      return RagReply(
        companion: GuideCompanion.general,
        text: 'Thanks. What email address should we use for your account?',
        extract: {'lastName': trimmed},
        stageComplete: true,
        offline: true,
        mode: 'offline',
        citations: const [],
      );
    }
    if (stage == 'email' && trimmed.contains('@')) {
      return RagReply(
        companion: GuideCompanion.general,
        text:
            'Got it. Create a password (at least 8 characters). '
            'Your details are secure.',
        extract: {'email': trimmed},
        stageComplete: true,
        offline: true,
        mode: 'offline',
        citations: const [],
      );
    }

    if (stage == 'clarifyProfile') {
      final lower = trimmed.toLowerCase();
      final isKickoff = lower.contains('profile conflict');
      if (isKickoff) {
        return RagReply(
          companion: GuideCompanion.general,
          text:
              'Your device location and that answer don’t quite match. '
              'Are you visiting, helping someone else, did you mistap, '
              'or is something else going on?',
          stageComplete: false,
          offline: true,
          mode: 'offline',
          citations: const [],
        );
      }
      if (RegExp(r'\b(mistap|wrong|change|correct|oops)\b', caseSensitive: false)
          .hasMatch(lower)) {
        return RagReply(
          companion: GuideCompanion.general,
          text: 'No problem — pick the right answer again.',
          extract: const {'intent': 'change'},
          stageComplete: true,
          offline: true,
          mode: 'offline',
          citations: const [],
        );
      }
      if (RegExp(
        r'\b(confirm|keep|sure|holiday|visit|travel|helping|someone else|temporary)\b',
        caseSensitive: false,
      ).hasMatch(lower)) {
        return RagReply(
          companion: GuideCompanion.general,
          text: 'Thanks for clarifying — I’ll keep your declared answer.',
          extract: {'intent': 'confirm', 'note': trimmed},
          stageComplete: true,
          offline: true,
          mode: 'offline',
          citations: const [],
        );
      }
      return RagReply(
        companion: GuideCompanion.general,
        text:
            'Got it — could you confirm whether we should keep your selection, '
            'or would you like to change it?',
        stageComplete: false,
        offline: true,
        mode: 'offline',
        citations: const [],
      );
    }

    final prompt = switch (stage) {
      'firstName' =>
        'Happy to chat — when you’re ready, please share your first name (just the name).',
      'lastName' =>
        'Happy to chat — when you’re ready, please share your last name.',
      'email' =>
        'Happy to chat — when you’re ready, share the email for your account.',
      'awaitOtp' =>
        'Type the 6-digit confirmation number from your email to verify your account.',
      _ => 'I’m here — tell me how I can help with this step.',
    };
    return RagReply(
      companion: GuideCompanion.general,
      text: prompt,
      stageComplete: false,
      offline: true,
      mode: 'offline',
      citations: const [],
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
            '$note I am an AI and cannot give personalised immigration advice. A human adviser should review this. Use official GOV.UK sources below.',
        citations: sources.take(2).toList(),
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
            '$note Agency desk — travel bookings, biometrics/TB appointments, and pre-departure logistics. Case-specific immigration advice escalates to a human.',
        checklist: const [
          'Share the booking or appointment you need',
          'Keep passport / CoS or CAS details ready',
          'Use only official VFS/TLS / GOV.UK channels',
        ],
        citations: sources,
        offline: true,
        mode: 'offline',
      );
    }

    return RagReply(
      companion: GuideCompanion.general,
      text:
          '$note General factual guidance only. Check your route on GOV.UK, verify sponsor registers, and prepare documents per published rules.',
      checklist: const [
        'Confirm visa route on GOV.UK',
        'Verify sponsor on the official register',
        'Prepare financial evidence per published rules',
      ],
      citations: sources,
      offline: true,
      mode: 'offline',
    );
  }

  bool get isSignedIn => _auth.currentUser != null;
}
