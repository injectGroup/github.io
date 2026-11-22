import 'package:gudgide/features/journey/journey_collect_fields.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Synthetic kickoff the sheet sends to `ragChat` so the companion hosts the
/// step. Never shown as a user bubble — only the model reply is persisted.
const kJourneyHostStartMessage =
    '[JOURNEY_HOST_START] You host this Journey step. Acknowledge known '
    'profile facts, ask only the first missing process question for this '
    'task, and stay inside this step.';

/// Synthetic notice when the member edits Your answer / Notes outside chat.
/// Never shown as a user bubble — only the model reply is persisted.
const kJourneyFormUpdateMessage =
    '[JOURNEY_FORM_UPDATE] The member changed the Journey form draft '
    '(Your answer / Notes). Read JOURNEY FORM DRAFT, acknowledge the change '
    'conversationally, and set extract.autofillText only if you are revising it.';

/// Local (zero Vertex) opening beats for a Journey task companion thread.
///
/// Why: catalogue [JourneyTaskDef.whyItMatters] / [JourneyTaskDef.learnBody] are
/// script + RAG fuel — never sheet chrome. Structure is:
/// welcome → scope. The companion LLM asks every process question after this
/// (bootstrap via [kJourneyHostStartMessage]). Catalogue [JourneyTaskDef.openingAsk]
/// is LLM fuel only — never a canned third beat.
List<String> buildJourneyOpeningBeats({
  required JourneyTaskDef def,
  required bool isBackfill,
  Map<String, String> knownProfile = const {},
}) {
  // Why: [knownProfile] stays on the signature for callers; the LLM host turn
  // uses harvest / prior answers for no-repeat questions.
  final title = isBackfill ? 'catching up on this stage' : def.title.trim();
  final customWelcome = isBackfill ? '' : (def.openingWelcome?.trim() ?? '');
  final welcome = customWelcome.isNotEmpty
      ? customWelcome
      : title.isEmpty
          ? 'Welcome to this Journey step.'
          : 'Welcome to $title.';

  final scope = _scopeBeat(def);
  return [welcome, scope];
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

/// Rewrites stale opening welcome / scope turns to match the current catalogue.
///
/// Also drops a legacy canned third-beat [JourneyTaskDef.openingAsk] when the
/// member has not replied yet, so the LLM can host the first question instead.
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

  // Why: older builds stored catalogue openingAsk as beat 3. Drop it before
  // any user reply so the companion LLM owns the interview.
  final userHasReplied = out.any((t) => t['role'] == 'user');
  if (!userHasReplied &&
      out.length >= 3 &&
      out[2]['role'] == 'model' &&
      _looksLikeLegacyCannedAsk(out[2]['text'] ?? '', def)) {
    out.removeAt(2);
    changed = true;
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

bool _looksLikeLegacyCannedAsk(String text, JourneyTaskDef def) {
  final t = text.trim();
  if (t.isEmpty) return false;
  final ask = def.openingAsk?.trim() ?? '';
  if (ask.isNotEmpty && (t == ask || t == '$ask?')) return true;
  // Why: brief personalised opens from the prior no-repeat patch.
  if (t.toLowerCase().startsWith('you mentioned ') && t.endsWith('?')) {
    return true;
  }
  if (t.toLowerCase().startsWith('i already ') && t.endsWith('?')) {
    return true;
  }
  if (t.toLowerCase().startsWith('thanks — i have your timeline')) {
    return true;
  }
  return false;
}

/// True when the thread still needs the companion LLM to ask the first question.
bool journeyNeedsHostBootstrap(List<Map<String, String>> history) {
  if (history.any((t) => t['role'] == 'user')) return false;
  final models = history.where((t) => t['role'] == 'model').toList();
  if (models.isEmpty) return true;
  // Welcome (+ optional scope) only — no hosted question yet.
  if (models.length <= 2) {
    final last = models.last['text']?.trim() ?? '';
    if (_looksLikeWelcome(last)) return true;
    // Scope beats are statements, not interview questions — still bootstrap.
    if (!last.endsWith('?')) return true;
    return false;
  }
  return false;
}

/// Builds a no-repeat gap hint for prompts / tests when profile facts are known.
///
/// The live companion owns wording; this is fuel, not a canned sheet beat.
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

  if (def.id == 's1-students-school-apply') {
    final uni = value('institution');
    if (uni != null) {
      return 'You mentioned $uni — have you applied there yet, and is any '
          'offer conditional or unconditional?';
    }
  }

  if (def.id == 's1-students-roi') {
    final uni = value('institution');
    final course = value('course');
    if (uni != null || course != null) {
      final bits = <String>[
        ?course,
        if (uni != null) 'at $uni',
      ];
      return 'You mentioned ${bits.join(' ')}. How will you fund study, and '
          'what career are you aiming for after?';
    }
  }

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
