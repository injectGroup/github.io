import 'package:gudgide/features/journey/journey_models.dart';

/// Local (zero Vertex) opening beats for a Journey task companion thread.
///
/// Why: catalogue [JourneyTaskDef.whyItMatters] / [JourneyTaskDef.learnBody] are
/// script + RAG fuel — never sheet chrome. Structure is always:
/// welcome → scope → reply trigger (short question/request only; sheet owns CTA).
List<String> buildJourneyOpeningBeats({
  required JourneyTaskDef def,
  required bool isBackfill,
}) {
  final title = isBackfill ? 'catching up on this stage' : def.title.trim();
  final welcome = title.isEmpty
      ? 'Welcome to this Journey step.'
      : 'Welcome to $title.';

  final scope = _scopeBeat(def);
  final trigger = _replyTrigger(def: def, isBackfill: isBackfill);
  return [welcome, scope, trigger];
}

String _scopeBeat(JourneyTaskDef def) {
  final why = def.whyItMatters.trim();
  final body = def.learnBody?.trim() ?? '';
  // Why: catalogue whyItMatters is already a full sentence ("Your runway
  // shows…"). Do not force "In this step we will " + lowercased lead — that
  // produced broken chat like "we will your runway shows…".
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

/// Rewrites a legacy mangled opening scope turn in place when present.
///
/// Returns a new list when healed; otherwise returns [history] unchanged.
List<Map<String, String>> healLegacyJourneyOpeningScope({
  required List<Map<String, String>> history,
  required JourneyTaskDef def,
  required bool isBackfill,
}) {
  if (history.length < 2) return history;
  final second = history[1];
  if (second['role'] != 'model') return history;
  final scope = second['text'] ?? '';
  if (!isLegacyForcedStemScopeBeat(scope, def.whyItMatters)) {
    return history;
  }
  final beats = buildJourneyOpeningBeats(def: def, isBackfill: isBackfill);
  return [
    for (var i = 0; i < history.length; i++)
      if (i == 1)
        {'role': 'model', 'text': beats[1]}
      else
        Map<String, String>.from(history[i]),
  ];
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
  // Why: credential audits continue facts already shared in overview.
  if (def.id == 's1-workers-credential-audit') {
    return 'What is your highest qualification, and roughly what salary are you '
        'targeting?';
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
