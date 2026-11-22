import 'package:gudgide/features/journey/journey_collect_fields.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Local (zero Vertex) opening beats for a Journey task companion thread.
///
/// Why: catalogue [JourneyTaskDef.whyItMatters] / [JourneyTaskDef.learnBody] are
/// script + RAG fuel — never sheet chrome. Structure is always:
/// welcome → scope → reply trigger (short question/request only; sheet owns CTA).
/// Prefer [JourneyTaskDef.openingAsk] for the third beat when set.
///
/// When [knownProfile] already covers this task's collect fields, the third beat
/// acknowledges those facts and asks only the remaining gap so members are not
/// re-interrogated.
List<String> buildJourneyOpeningBeats({
  required JourneyTaskDef def,
  required bool isBackfill,
  Map<String, String> knownProfile = const {},
}) {
  final title = isBackfill ? 'catching up on this stage' : def.title.trim();
  final customWelcome = isBackfill ? '' : (def.openingWelcome?.trim() ?? '');
  final welcome = customWelcome.isNotEmpty
      ? customWelcome
      : title.isEmpty
          ? 'Welcome to this Journey step.'
          : 'Welcome to $title.';

  final scope = _scopeBeat(def);
  final trigger = _replyTrigger(
    def: def,
    isBackfill: isBackfill,
    knownProfile: knownProfile,
  );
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
/// current catalogue (including legacy forced-stem scope) and known profile.
///
/// Returns a new list when healed; otherwise returns [history] unchanged.
List<Map<String, String>> healJourneyOpeningBeats({
  required List<Map<String, String>> history,
  required JourneyTaskDef def,
  required bool isBackfill,
  Map<String, String> knownProfile = const {},
}) {
  if (history.isEmpty) return history;
  if (history.first['role'] != 'model') return history;

  final beats = buildJourneyOpeningBeats(
    def: def,
    isBackfill: isBackfill,
    knownProfile: knownProfile,
  );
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
  Map<String, String> knownProfile = const {},
}) =>
    healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: isBackfill,
      knownProfile: knownProfile,
    );

bool _looksLikeWelcome(String text) {
  final t = text.trim().toLowerCase();
  return t.startsWith('welcome to');
}

String _replyTrigger({
  required JourneyTaskDef def,
  required bool isBackfill,
  Map<String, String> knownProfile = const {},
}) {
  // Why: sheet owns CTAs (learn auto-complete / Finish briefing / Submit) —
  // chat only needs a short process-relevant question or request.
  if (isBackfill) {
    return 'About how long did this stage take you — weeks or months is fine?';
  }
  final personalised = personaliseJourneyOpeningAsk(
    def: def,
    knownProfile: knownProfile,
  );
  if (personalised != null && personalised.trim().isNotEmpty) {
    return _ensureSentenceEnd(personalised.trim());
  }
  final ask = def.openingAsk?.trim() ?? '';
  if (ask.isNotEmpty) {
    return _ensureSentenceEnd(ask);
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

String _ensureSentenceEnd(String ask) =>
    ask.endsWith('?') || ask.endsWith('.') || ask.endsWith('!')
        ? ask
        : '$ask?';

/// Builds a no-repeat reply trigger when [knownProfile] already covers part of
/// this task's collect contract. Returns null to keep the catalogue ask.
String? personaliseJourneyOpeningAsk({
  required JourneyTaskDef def,
  required Map<String, String> knownProfile,
}) {
  if (knownProfile.isEmpty) return null;
  final fields = resolveJourneyCollectFields(def);
  if (fields.isEmpty) return null;

  String? value(String key) {
    final v = knownProfile[key]?.trim() ?? '';
    return v.isEmpty ? null : v;
  }

  final knownForTask = <String, String>{};
  for (final key in fields) {
    final v = value(key);
    if (v != null) knownForTask[key] = v;
  }
  if (knownForTask.isEmpty) return null;

  final missing = [
    for (final key in fields)
      if (value(key) == null) key,
  ];

  // Shortlist / school apply — never re-ask "which universities" when known.
  if (def.id == 's1-students-school-apply') {
    final uni = value('institution');
    if (uni != null) {
      return 'You mentioned $uni — have you applied there yet, and is any '
          'offer conditional or unconditional?';
    }
  }

  // Course / career options when institution or course already volunteered.
  if (def.id == 's1-students-roi') {
    final uni = value('institution');
    final course = value('course');
    if (uni != null || course != null) {
      final bits = <String>[
        if (course != null) course,
        if (uni != null) 'at $uni',
      ];
      return 'You mentioned ${bits.join(' ')}. How will you fund study, and '
          'what career are you aiming for after?';
    }
  }

  // Overview timeline — if they already gave a tight plan, ask destinations only.
  if (def.id == 's1-learn-overview') {
    final timeline = value('timelineNote');
    final open = value('openToOtherDestinations');
    if (timeline != null && open == null) {
      return 'Thanks — I have your timeline notes. Should we also consider '
          'other destinations if they fit better?';
    }
    if (timeline != null && open != null) {
      return 'I already have your timeline and destination preferences. '
          'Anything to add or correct before we continue?';
    }
  }

  if (missing.isEmpty) {
    final sample = knownForTask.values.take(2).join(' · ');
    return 'I already have your notes for this step ($sample). '
        'Anything to add or correct before we continue?';
  }

  final ack = knownForTask.values.take(2).join(' · ');
  final next = missing.first;
  return 'I already noted $ack. ${_askForMissingKey(next)}';
}

String _askForMissingKey(String key) {
  switch (key) {
    case 'institution':
      return 'Which university or school are you focusing on?';
    case 'course':
      return 'What course or level are you aiming for?';
    case 'fundingSource':
      return 'How will you fund this step?';
    case 'timelineNote':
      return 'How firm is your timeline for the next steps?';
    case 'openToOtherDestinations':
      return 'Should we also consider other destinations if they fit better?';
    case 'englishScore':
      return 'Do you already have an English test score?';
    case 'targetJob':
      return 'What role are you aiming for afterwards?';
    case 'otherNote':
      return 'Anything else important for this step?';
    default:
      return 'What else should we capture for this step?';
  }
}
