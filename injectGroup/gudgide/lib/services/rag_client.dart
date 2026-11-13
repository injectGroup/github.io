import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:gudgide/services/companion_router.dart';
import 'package:gudgide/services/moderation.dart';

class RagReply {
  RagReply({
    required this.text,
    required this.citations,
    required this.companion,
    this.checklist = const [],
    this.hitl = false,
    this.escalationId,
    this.extract,
    this.offline = false,
    this.mode = 'rag',
  });

  final String text;
  final List<Map<String, String>> citations;
  final List<String> checklist;
  final bool hitl;
  final String? escalationId;
  final GuideCompanion companion;
  final Map<String, String>? extract;
  final bool offline;
  final String mode;
}

class RagAskContext {
  const RagAskContext({
    this.surface = 'community',
    this.stage,
    this.corridor,
    this.pathway,
    this.history = const [],
  });

  final String surface;
  final String? stage;
  final String? corridor;
  final String? pathway;
  final List<Map<String, String>> history;
}

/// Calls Cloud Function `ragChat` (Vertex Gemini). Always falls back if slow/offline.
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

  /// Onboarding must feel instant — short timeout then offline reply.
  static const onboardingTimeout = Duration(seconds: 12);

  /// Community can wait longer for search + tools.
  static const communityTimeout = Duration(seconds: 45);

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
        if (context.history.isNotEmpty) 'history': context.history,
      };
      final result = await callable.call(payload).timeout(timeout);
      final data = Map<String, dynamic>.from(result.data as Map);
      return _fromFunctionData(data, fallbackCompanion: companionHint);
    } on FirebaseFunctionsException catch (e) {
      if (isOnboarding) {
        return _offlineOnboarding(message, context.stage, companionHint);
      }
      return _offlineCommunity(
        message,
        companionHint,
        note: 'AI offline (${e.code}). Showing cached factual guidance.',
      );
    } catch (_) {
      if (isOnboarding) {
        return _offlineOnboarding(message, context.stage, companionHint);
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

    final text = (data['text'] as String?)?.trim();
    return RagReply(
      text: (text != null && text.isNotEmpty) ? text : 'No reply from the guide.',
      citations: citations.isEmpty ? sources : citations,
      checklist: checklist,
      companion: companion,
      hitl: data['hitl'] == true,
      escalationId: data['escalationId']?.toString(),
      extract: extract,
      offline: data['mode'] == 'offline',
      mode: data['mode']?.toString() ?? 'rag',
    );
  }

  RagReply _offlineOnboarding(
    String message,
    String? stage,
    GuideCompanion companion,
  ) {
    final extract = <String, String>{};
    final trimmed = message.trim();
    if (stage == 'firstName') {
      final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
      final list = parts.toList();
      extract['firstName'] = list.isNotEmpty ? list.first : trimmed;
      if (list.length > 1) {
        extract['lastName'] = list.sublist(1).join(' ');
      }
      final first = extract['firstName'] ?? '';
      return RagReply(
        companion: GuideCompanion.general,
        text: first.length >= 2
            ? 'Nice to meet you, $first. What’s your last name?'
            : 'Please enter your first name (at least 2 characters).',
        citations: const [],
        checklist: const [],
        extract: extract.isEmpty ? null : extract,
        offline: true,
        mode: 'offline',
      );
    }
    if (stage == 'lastName') {
      extract['lastName'] = trimmed;
      return RagReply(
        companion: GuideCompanion.general,
        text: trimmed.length >= 2
            ? 'Thanks. What email address should we use for your account?'
            : 'Please enter your last name (at least 2 characters).',
        citations: const [],
        checklist: const [],
        extract: extract,
        offline: true,
        mode: 'offline',
      );
    }
    if (stage == 'email') {
      extract['email'] = trimmed;
      return RagReply(
        companion: GuideCompanion.general,
        text:
            'Got it. Create a password (at least 8 characters). '
            'It stays private — we never show it in community chat.',
        citations: const [],
        checklist: const [],
        extract: extract,
        offline: true,
        mode: 'offline',
      );
    }

    return RagReply(
      companion: GuideCompanion.general,
      text: 'Thanks — continue with the next step when you are ready.',
      citations: const [],
      checklist: const [],
      extract: extract.isEmpty ? null : extract,
      offline: true,
      mode: 'offline',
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
