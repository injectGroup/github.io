import 'package:gudgide/features/journey/journey_models.dart';

/// Local (zero Vertex) opening beats for a Journey task companion thread.
///
/// Why: catalogue [JourneyTaskDef.whyItMatters] / [JourneyTaskDef.learnBody] are
/// script + RAG fuel — never sheet chrome. Structure is always:
/// welcome → scope → reply trigger (short question/request only; sheet owns CTA).
/// Prefer [JourneyTaskDef.openingAsk] for the third beat when set.
List<String> buildJourneyOpeningBeats({
  required JourneyTaskDef def,
  required bool isBackfill,
}) {
  final title = isBackfill ? 'catching up on this stage' : def.title.trim();
  final customWelcome = isBackfill ? '' : (def.openingWelcome?.trim() ?? '');
  final welcome = customWelcome.isNotEmpty
      ? customWelcome
      : title.isEmpty
          ? 'Welcome to this Journey step.'
          : 'Welcome to $title.';

  final scope = _scopeBeat(def);
  final trigger = _replyTrigger(def: def, isBackfill: isBackfill);
  return [welcome, scope, trigger];
}

String _scopeBeat(JourneyTaskDef def) {
  final why = def.whyItMatters.trim();
  final body = def.learnBody?.trim() ?? '';
  // Why: catalogue whyItMatters is already a full sentence. Do not force
  // "In this step we will " + lowercased lead — that produced broken chat
  // like "we will your savings timeline shows…".
  if (why.isEmpty && body.isEmpty) {
    return 'In this step we will work through what you need for this '
        'Journey process.';
  }
  final buffer = StringBuffer();
  if (why.isNotEmpty) {
    buffer.write(why);
    if (!_endsWithSentencePunctuation(why)) {
      buffer.write('.');
    }
  } else {
    buffer.write('In this step we will cover the details for this process.');
  }
  if (body.isNotEmpty) {
    buffer.write(' ');
    buffer.write(body);
    if (!_endsWithSentencePunctuation(body)) {
      buffer.write('.');
    }
  }
  return buffer.toString();
}

bool _endsWithSentencePunctuation(String text) =>
    text.endsWith('.') || text.endsWith('!') || text.endsWith('?');

/// True when [scope] is the old forced-stem join of [whyItMatters].
///
/// Used to heal persisted companionHistory written before the grammar fix.
bool isLegacyForcedStemScopeBeat(String scope, String whyItMatters) {
  final why = whyItMatters.trim();
  if (why.isEmpty) return false;
  if (!scope.startsWith('In this step we will ')) return false;
  final mangled = why[0].toLowerCase() + why.substring(1);
  final mangledCore = mangled.replaceFirst(RegExp(r'[.!?]$'), '');
  return scope.contains(mangledCore);
}

/// Rewrites stale opening welcome / scope / trigger turns to match the
/// current catalogue (including legacy forced-stem scope).
///
/// Returns a new list when healed; otherwise returns [history] unchanged.
List<Map<String, String>> healJourneyOpeningBeats({
  required List<Map<String, String>> history,
  required JourneyTaskDef def,
  required bool isBackfill,
}) {
  if (history.isEmpty) return history;
  if (history.first['role'] != 'model') return history;

  final beats = buildJourneyOpeningBeats(def: def, isBackfill: isBackfill);
  var changed = false;
  final out = <Map<String, String>>[
    for (final turn in history) Map<String, String>.from(turn),
  ];

  // Why: title rewrites (e.g. Self-funded fast-track → next steps) should
  // refresh the welcome without wiping later user turns.
  if (out[0]['text'] != beats[0] && _looksLikeWelcome(out[0]['text'] ?? '')) {
    out[0]['text'] = beats[0];
    changed = true;
  }

  if (out.length >= 2 && out[1]['role'] == 'model') {
    final scope = out[1]['text'] ?? '';
    final shouldHealScope = scope != beats[1] ||
        isLegacyForcedStemScopeBeat(scope, def.whyItMatters);
    if (shouldHealScope && scope != beats[1]) {
      out[1]['text'] = beats[1];
      changed = true;
    }
  }

  if (out.length >= 3 && out[2]['role'] == 'model') {
    final trigger = out[2]['text'] ?? '';
    if (trigger != beats[2]) {
      out[2]['text'] = beats[2];
      changed = true;
    }
  }

  return changed ? out : history;
}

/// Backward-compatible alias — prefer [healJourneyOpeningBeats].
List<Map<String, String>> healLegacyJourneyOpeningScope({
  required List<Map<String, String>> history,
  required JourneyTaskDef def,
  required bool isBackfill,
}) =>
    healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: isBackfill,
    );

bool _looksLikeWelcome(String text) {
  final t = text.trim().toLowerCase();
  return t.startsWith('welcome to');
}

String _replyTrigger({
  required JourneyTaskDef def,
  required bool isBackfill,
}) {
  // Why: sheet owns CTAs (learn auto-complete / Finish briefing / Submit) —
  // chat only needs a short process-relevant question or request.
  if (isBackfill) {
    return 'About how long did this stage take you — weeks or months is fine?';
  }
  final ask = def.openingAsk?.trim() ?? '';
  if (ask.isNotEmpty) {
    return ask.endsWith('?') ||
            ask.endsWith('.') ||
            ask.endsWith('!')
        ? ask
        : '$ask?';
  }
  switch (def.kind) {
    case JourneyTaskKind.learn:
      return 'Do you have any questions about this step, or are you ready to '
          'continue?';
    case JourneyTaskKind.submitText:
      return 'What is your answer for this step?';
    case JourneyTaskKind.submitFile:
      return 'Please upload the file for this step, or describe what you will '
          'attach.';
    case JourneyTaskKind.calculator:
      return 'Which option fits you best for this step?';
    case JourneyTaskKind.advisorCheckpoint:
      return 'Are you ready to book a human advisor for this checkpoint?';
  }
}
