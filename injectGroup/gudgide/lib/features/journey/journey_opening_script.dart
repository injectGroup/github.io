import 'package:gudgide/features/journey/journey_collect_fields.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Synthetic kickoff the sheet sends to `ragChat` so the companion hosts the
/// step. Never shown as a user bubble — only the model reply is persisted.
const kJourneyHostStartMessage =
    '[JOURNEY_HOST_START] You host this Journey step. Open with character '
    '(callback, curiosity, or a short scene — never "Welcome to…"). '
    'Acknowledge known facts, ask only the first missing process question, '
    'and stay inside this step.';

/// Server hollow stub when Vertex returns empty/truncated JSON.
/// Keep in sync with `HOLLOW_GROUNDED_FALLBACK` in `functions/lib/vertexAgent.js`.
const kHollowGroundedFallback =
    'I could not draft a grounded answer. Please check the official GOV.UK '
    'sources below.';

bool isHollowCompanionReply(String? text) {
  final t = (text ?? '').trim();
  return t.isEmpty || t == kHollowGroundedFallback;
}

/// Synthetic notice when the member edits Your answer / Notes outside chat.
/// Never shown as a user bubble — only the model reply is persisted.
const kJourneyFormUpdateMessage =
    '[JOURNEY_FORM_UPDATE] The member changed the Journey form draft '
    '(Your answer / Notes). Read JOURNEY FORM DRAFT, acknowledge the change '
    'conversationally, and set extract.autofillText only if you are revising it.';

/// True when any other Journey task already has companion chat.
///
/// Why: the Journey is welcomed once; later steps cold-open without another
/// "Welcome to…" so the path feels like one ongoing conversation.
bool journeyHasPriorCompanionChat(
  JourneyProgress? journey, {
  String? excludeTaskId,
}) {
  if (journey == null) return false;
  for (final task in journey.tasks) {
    if (excludeTaskId != null && task.id == excludeTaskId) continue;
    if (task.companionHistory.isNotEmpty) return true;
    if (task.companionHostStarted) return true;
  }
  return false;
}

/// Local (zero Vertex) opening beats — lean by design.
///
/// - First companion chat in the whole Journey: at most one welcome beat
///   (platform `openingWelcome` when set, else a short Journey greeting).
/// - Later steps / backfill: **no** local beats — the LLM cold-opens.
/// - Catalogue why / learnBody / openingAsk are LLM fuel only (never dumped
///   as a second briefing before the host speaks).
List<String> buildJourneyOpeningBeats({
  required JourneyTaskDef def,
  required bool isBackfill,
  bool isFirstJourneyCompanion = true,
  Map<String, String> knownProfile = const {},
}) {
  // knownProfile kept for call-site stability; host turn uses harvest.
  assert(() {
    knownProfile;
    return true;
  }());

  if (isBackfill || !isFirstJourneyCompanion) {
    return const [];
  }

  final customWelcome = def.openingWelcome?.trim() ?? '';
  if (customWelcome.isNotEmpty) {
    return [customWelcome];
  }
  // Why: one Journey-level greeting only — never "Welcome to {task title}".
  return const [
    'Good to have you here. I will walk this Journey with you, one step at '
        'a time — ask me anything as we go.',
  ];
}

/// True when [scope] is the old forced-stem “In this step we will …” chrome.
bool isLegacyForcedStemScopeBeat(String scope) {
  return scope.trim().startsWith('In this step we will ');
}

bool looksLikeJourneyWelcome(String text) {
  final t = text.trim().toLowerCase();
  return t.startsWith('welcome to') ||
      t.startsWith('good to have you here');
}

bool _looksLikeLegacyCannedAsk(String text, JourneyTaskDef def) {
  final t = text.trim();
  if (t.isEmpty) return false;
  final ask = def.openingAsk?.trim() ?? '';
  if (ask.isNotEmpty && (t == ask || t == '$ask?')) return true;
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

bool _looksLikeLegacyScopeBeat(String text, JourneyTaskDef def) {
  final t = text.trim();
  if (t.isEmpty) return false;
  if (isLegacyForcedStemScopeBeat(t)) return true;
  // Why: old whyItMatters purpose paragraphs were injected as scope beats —
  // strip declarative non-ask model lines before host bootstrap on heal.
  if (_looksLikeLegacyCannedAsk(t, def) || looksLikeJourneyWelcome(t)) {
    return false;
  }
  if (!t.contains('?') && t.length > 40 && t.length < 400) return true;
  return false;
}

/// Heals legacy welcome/scope/canned-ask chrome; strips per-step Welcome when
/// the Journey has already been welcomed elsewhere.
List<Map<String, String>> healJourneyOpeningBeats({
  required List<Map<String, String>> history,
  required JourneyTaskDef def,
  required bool isBackfill,
  bool isFirstJourneyCompanion = true,
  Map<String, String> knownProfile = const {},
}) {
  if (history.isEmpty) return history;
  if (history.first['role'] != 'model') return history;

  final userHasReplied = history.any((t) => t['role'] == 'user');
  var changed = false;
  final out = <Map<String, String>>[
    for (final turn in history) Map<String, String>.from(turn),
  ];

  // Why: after the Journey-level welcome, drop leftover "Welcome to {title}"
  // chrome on later tasks before the member has spoken.
  if (!userHasReplied && (!isFirstJourneyCompanion || isBackfill)) {
    while (out.isNotEmpty &&
        out.first['role'] == 'model' &&
        looksLikeJourneyWelcome(out.first['text'] ?? '')) {
      out.removeAt(0);
      changed = true;
    }
    while (out.isNotEmpty &&
        out.first['role'] == 'model' &&
        (_looksLikeLegacyScopeBeat(out.first['text'] ?? '', def) ||
            _looksLikeLegacyCannedAsk(out.first['text'] ?? '', def))) {
      out.removeAt(0);
      changed = true;
    }
    return changed ? out : history;
  }

  final beats = buildJourneyOpeningBeats(
    def: def,
    isBackfill: isBackfill,
    isFirstJourneyCompanion: isFirstJourneyCompanion,
    knownProfile: knownProfile,
  );

  if (beats.isEmpty) {
    return changed ? out : history;
  }

  if (out.isNotEmpty &&
      out[0]['role'] == 'model' &&
      out[0]['text'] != beats[0] &&
      looksLikeJourneyWelcome(out[0]['text'] ?? '')) {
    out[0]['text'] = beats[0];
    changed = true;
  }

  // Drop legacy scope / canned ask that followed the welcome.
  if (!userHasReplied && out.length >= 2 && out[1]['role'] == 'model') {
    if (_looksLikeLegacyScopeBeat(out[1]['text'] ?? '', def) ||
        _looksLikeLegacyCannedAsk(out[1]['text'] ?? '', def) ||
        isLegacyForcedStemScopeBeat(out[1]['text'] ?? '')) {
      out.removeAt(1);
      changed = true;
    }
  }
  if (!userHasReplied &&
      out.length >= 2 &&
      out[1]['role'] == 'model' &&
      _looksLikeLegacyCannedAsk(out[1]['text'] ?? '', def)) {
    out.removeAt(1);
    changed = true;
  }

  return changed ? out : history;
}

/// Backward-compatible alias — prefer [healJourneyOpeningBeats].
List<Map<String, String>> healLegacyJourneyOpeningScope({
  required List<Map<String, String>> history,
  required JourneyTaskDef def,
  required bool isBackfill,
  bool isFirstJourneyCompanion = true,
  Map<String, String> knownProfile = const {},
}) =>
    healJourneyOpeningBeats(
      history: history,
      def: def,
      isBackfill: isBackfill,
      isFirstJourneyCompanion: isFirstJourneyCompanion,
      knownProfile: knownProfile,
    );

/// Documents vault task — school brands must not appear as paper labels.
const kDocumentsVaultTaskId = 's3-documents-vault';

final _aptechBrandRe = RegExp(
  r'\b[Aa]ptech(?:\s+(?:software\s+engineering\s+)?)?(?:diploma|credentials?|certificate|papers?)?\b',
);

/// Rewrites Aptech / school-brand paper labels to "credentials".
String scrubDocumentsVaultBrandText(String text, {String? institution}) {
  var next = text.replaceAllMapped(_aptechBrandRe, (_) => 'credentials');
  final inst = (institution ?? '').trim();
  if (inst.isNotEmpty && inst.toLowerCase() != 'credentials') {
    next = next.replaceAllMapped(
      RegExp(
        '\\b${RegExp.escape(inst)}(?:\\s+(?:diploma|credentials?|certificate|papers?))?\\b',
        caseSensitive: false,
      ),
      (_) => 'credentials',
    );
  }
  return next.replaceAll(
    RegExp(r'\bcredentials\s+credentials\b', caseSensitive: false),
    'credentials',
  );
}

/// Rewrites school-brand callbacks on Documents vault model turns to "credentials".
///
/// Why: profile memory + VOICE callbacks kept saying "Aptech credentials" even
/// after catalogue copy said otherwise; stored bubbles stay on screen until healed.
List<Map<String, String>> healDocumentsVaultBrandNames({
  required List<Map<String, String>> history,
  required String taskId,
  String? institution,
}) {
  if (taskId != kDocumentsVaultTaskId || history.isEmpty) return history;

  var changed = false;
  final out = <Map<String, String>>[];
  for (final turn in history) {
    final role = turn['role'] ?? '';
    final text = turn['text'] ?? '';
    if (role != 'model' || text.isEmpty) {
      out.add(Map<String, String>.from(turn));
      continue;
    }
    final next = scrubDocumentsVaultBrandText(text, institution: institution);
    if (next != text) changed = true;
    out.add({...turn, 'text': next});
  }
  return changed ? out : history;
}

final _tbBookingNagRe = RegExp(
  r'[^.!?\n]*\b(?:IOM|TB\s*tests?|tuberculosis)\b[^.!?\n]*\b(?:book|booking|appoint(?:ment)?|slot|clinic|watchful|keep\s+an?\s+eye|remind|schedule|arrange)\b[^.!?\n]*[.!?]?',
  caseSensitive: false,
);

final _vacBookingNagRe = RegExp(
  r'[^.!?\n]*\b(?:VAC|visa\s+(?:application\s+)?cent(?:re|er)|biometric(?:s)?)\b[^.!?\n]*\b(?:book|booking|appoint(?:ment)?|slot|watchful|keep\s+an?\s+eye|remind|schedule|arrange)\b[^.!?\n]*[.!?]?',
  caseSensitive: false,
);

final _visaInterviewNagRe = RegExp(
  r'[^.!?\n]*\b(?:visa|credibility)\s+interview\b[^.!?\n]*\b(?:provisional|window|keep(?:ing)?\s+an?\s+eye|watchful|book|booking|appoint(?:ment)?|slot|remind|schedule|arrange|upcoming|awaiting)\b[^.!?\n]*[.!]?'
  r'|[^.!?\n]*\b(?:provisional|keep(?:ing)?\s+an?\s+eye|watchful)\b[^.!?\n]*\b(?:visa|credibility)\s+interview\b[^.!?\n]*[.!]?',
  caseSensitive: false,
);

/// Strips book-TB / VAC / visa-interview nag sentences from stored companion bubbles.
///
/// Why: FX and other later steps persisted cold-opens that still urge IOM TB
/// after `s3-tb-test` is verified — and housing kept citing a provisional
/// Dec interview window after `s3-visa-decision` verified.
String scrubClosedLogisticsReminderText(
  String text, {
  required bool scrubTb,
  required bool scrubVac,
  bool scrubVisaInterview = false,
}) {
  var next = text;
  if (scrubTb) {
    next = next.replaceAll(_tbBookingNagRe, ' ').replaceAll(RegExp(r' {2,}'), ' ');
  }
  if (scrubVac) {
    next = next.replaceAll(_vacBookingNagRe, ' ').replaceAll(RegExp(r' {2,}'), ' ');
  }
  if (scrubVisaInterview) {
    next = next
        .replaceAll(_visaInterviewNagRe, ' ')
        .replaceAll(RegExp(r' {2,}'), ' ');
  }
  return next
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Short offline recovery when a Journey step stored a long disclaimer dump.
const kJourneyOfflineRecoveryCopy =
    'Guide is temporarily unavailable. Send another message to try again.';

final _journeyPublishedRulesFooterRe = RegExp(
  r'(?:\n+|\s*)This is information about published (?:rules|process)'
  r'[^.!\n]*[.!]?\s*',
  caseSensitive: false,
);

final _journeyCaseSpecificAdviceRe = RegExp(
  r'(?:\n+|\s*)Case-specific immigration advice needs[^.!\n]*[.!]?\s*',
  caseSensitive: false,
);

final _journeyHitlFeeDisclaimerRe = RegExp(
  r'(?:\n+|\s*)Check the official source before you pay fees[^.!\n]*[.!]?\s*',
  caseSensitive: false,
);

final _journeyOfflineDisclaimerDumpRe = RegExp(
  r'^(?:AI offline\.[^\n]*|Guide is temporarily unavailable\.[^\n]*)'
  r'(?:\s+(?:Until then,\s*)?cached (?:travel logistics|factual guidance)'
  r'[^\n]*)?$',
  caseSensitive: false,
);

/// Strips Path A disclaimer footers / offline advice dumps from Journey chat.
///
/// Why: members asked for Progress → companion only — stored bubbles still end
/// with “published rules / regulated adviser” boilerplate on many steps.
String scrubJourneyDisclaimerFooterText(String text) {
  var next = text.trim();
  if (next.isEmpty) return next;
  if (_journeyOfflineDisclaimerDumpRe.hasMatch(next) ||
      (RegExp(
            r'cached travel logistics only|Case-specific immigration advice needs',
            caseSensitive: false,
          ).hasMatch(next) &&
          RegExp(
            r'AI offline|Guide is temporarily unavailable|Showing cached',
            caseSensitive: false,
          ).hasMatch(next))) {
    return kJourneyOfflineRecoveryCopy;
  }
  next = next.replaceAll(_journeyPublishedRulesFooterRe, '\n\n');
  next = next.replaceAll(_journeyCaseSpecificAdviceRe, '\n\n');
  next = next.replaceAll(_journeyHitlFeeDisclaimerRe, '\n\n');
  next = next.replaceAll(
    RegExp(
      r'(?:\n+|\s*)gudgide does not give personalised immigration advice\.[^.!\n]*[.!]?\s*',
      caseSensitive: false,
    ),
    '\n\n',
  );
  next = next.replaceAll(
    RegExp(
      r'(?:\n+|\s*)I am an AI and cannot give personalised immigration advice\.[^.!\n]*[.!]?\s*',
      caseSensitive: false,
    ),
    '\n\n',
  );
  return next
      .replaceAll(RegExp(r'[ \t]+\n'), '\n')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}

/// Clears legacy Path A verify boilerplate from Journey sheet AI verification.
///
/// Why: deterministic audits appended “Re-check live GOV.UK… irreversible
/// payments” above companion — Progress → companion must not show that chrome.
String scrubJourneyAiAuditFeedback(String feedback) {
  final raw = feedback.trim();
  if (raw.isEmpty) return '';
  if (RegExp(
    r'Re-check live GOV\.UK|irreversible payments|for a fresh audit',
    caseSensitive: false,
  ).hasMatch(raw)) {
    return '';
  }
  // Why: the remaining “Verified for Journey task …” line is still sheet chrome.
  if (RegExp(
    r'^Verified for Journey task\b',
    caseSensitive: false,
  ).hasMatch(raw)) {
    return '';
  }
  // Why: old audit freeze said “Automation is paused” with no resubmit path —
  // rewrite so members never feel stuck when a prior response is still cached.
  if (RegExp(
    r'personalised immigration advice|Automation is paused',
    caseSensitive: false,
  ).hasMatch(raw)) {
    return 'Rewrite your answer as what you completed for this step '
        '(not a personal case question), then Submit for a check again.';
  }
  return scrubJourneyDisclaimerFooterText(raw);
}

bool journeyAiAuditFeedbackIsDisclaimerBoilerplate(String feedback) =>
    scrubJourneyAiAuditFeedback(feedback).isEmpty && feedback.trim().isNotEmpty;

List<Map<String, String>> healJourneyDisclaimerFooters({
  required List<Map<String, String>> history,
}) {
  if (history.isEmpty) return history;
  var changed = false;
  final out = <Map<String, String>>[];
  for (final turn in history) {
    final role = turn['role'] ?? '';
    final text = turn['text'] ?? '';
    if (role != 'model' || text.isEmpty) {
      out.add(Map<String, String>.from(turn));
      continue;
    }
    final next = scrubJourneyDisclaimerFooterText(text);
    if (next != text.trim()) changed = true;
    if (next.isEmpty) {
      changed = true;
      continue;
    }
    out.add({...turn, 'text': next});
  }
  return changed ? out : history;
}

List<Map<String, String>> healClosedLogisticsReminders({
  required List<Map<String, String>> history,
  required String taskId,
  required bool tbStepVerified,
  required bool vacStepVerified,
  bool visaDecisionVerified = false,
}) {
  if (history.isEmpty) return history;
  final scrubTb = tbStepVerified && taskId != 's3-tb-test';
  final scrubVac = vacStepVerified &&
      taskId != 's3-ng-visa-appointment' &&
      taskId != 's3-family-ihs' &&
      taskId != 's3-visitors-border';
  final scrubVisaInterview = visaDecisionVerified &&
      taskId != 's3-asylum-interview' &&
      taskId != 's3-visa-decision';
  if (!scrubTb && !scrubVac && !scrubVisaInterview) return history;

  var changed = false;
  final out = <Map<String, String>>[];
  for (final turn in history) {
    final role = turn['role'] ?? '';
    final text = turn['text'] ?? '';
    if (role != 'model' || text.isEmpty) {
      out.add(Map<String, String>.from(turn));
      continue;
    }
    final next = scrubClosedLogisticsReminderText(
      text,
      scrubTb: scrubTb,
      scrubVac: scrubVac,
      scrubVisaInterview: scrubVisaInterview,
    );
    if (next != text.trim()) changed = true;
    if (next.isEmpty) {
      // Why: drop empty model bubbles so FX re-bootstraps cleanly.
      changed = true;
      continue;
    }
    out.add({...turn, 'text': next});
  }
  return changed ? out : history;
}

/// Whether the companion still needs to deliver the first hosted question.
bool journeyNeedsHostBootstrap({
  required List<Map<String, String>> history,
  bool companionHostStarted = false,
}) {
  if (companionHostStarted) return false;
  if (history.any((t) => t['role'] == 'user')) return false;
  // Only welcome chrome (or empty) → still need the host open.
  final models = history.where((t) => t['role'] == 'model').toList();
  if (models.isEmpty) return true;
  if (models.every((t) => looksLikeJourneyWelcome(t['text'] ?? ''))) {
    return true;
  }
  // Any non-welcome model line means the host already spoke (or legacy ask).
  return false;
}

/// Gap hint for prompts / tests when profile facts are known (LLM fuel only).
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
