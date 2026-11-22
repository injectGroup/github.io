import 'package:gudgide/features/journey/journey_models.dart';

/// Lightweight client-side hints from earlier Journey answers.
///
/// Why: opening beats are local (zero Vertex). Without a quick scan of sibling
/// task chats / submissions, the canned [JourneyTaskDef.openingAsk] re-asks
/// facts the member already volunteered (e.g. Middlesex on the overview step).
Map<String, String> knownRelocationHintsFromJourney(
  JourneyProgress? journey, {
  String? excludeTaskId,
}) {
  if (journey == null) return const {};
  final buffer = StringBuffer();
  for (final task in journey.tasks) {
    if (excludeTaskId != null && task.id == excludeTaskId) continue;
    final submission = task.submissionText.trim();
    if (submission.isNotEmpty) {
      buffer.writeln(submission);
    }
    for (final turn in task.companionHistory) {
      if (turn.role != 'user') continue;
      final text = turn.text.trim();
      if (text.isEmpty) continue;
      buffer.writeln(text);
    }
  }
  return heuristicRelocationHintsFromText(buffer.toString());
}

/// Best-effort fill for known gap keys from free text (user words preferred).
///
/// Mirrors `functions/lib/journeyProfileHarvest.js` so opening personalisation
/// and server harvest stay aligned on common phrases.
Map<String, String> heuristicRelocationHintsFromText(
  String source, [
  Map<String, String> existing = const {},
]) {
  final out = <String, String>{
    for (final e in existing.entries)
      if (e.value.trim().isNotEmpty) e.key: e.value.trim(),
  };
  final src = source.trim();
  if (src.isEmpty) return Map<String, String>.unmodifiable(out);

  void setIfEmpty(String key, String? value) {
    final v = (value ?? '').trim();
    if (v.isEmpty) return;
    if ((out[key] ?? '').trim().isNotEmpty) return;
    out[key] = v.length > 500 ? v.substring(0, 500) : v;
  }

  final uniNamed = RegExp(
    r"\b(?:Middlesex|Imperial|UCL|King'?s|Kings|Manchester|Birmingham|"
    r'Edinburgh|Glasgow|Leeds|Sheffield|Nottingham|Warwick|Bath|Bristol|'
    r'Liverpool|Southampton|York|Leicester|Coventry|Brunel|City|Queen Mary|'
    r'LSE|SOAS|Goldsmiths|Kingston|Greenwich|Westminster|Roehampton|'
    r'Hertfordshire|Bedfordshire|De Montfort|Northumbria|Teesside|'
    r'Ulster|Cardiff|Swansea|Aberdeen|Dundee|Stirling|Strathclyde)\b'
    r'(?:\s+University|\s+Uni)?',
    caseSensitive: false,
  ).firstMatch(src);
  if (uniNamed != null) {
    setIfEmpty('institution', _tidyUni(uniNamed.group(0)!));
  }

  final uniOf = RegExp(
    r'\bUniversity\s+of\s+([A-Z][A-Za-z]+(?:\s+[A-Z][A-Za-z]+){0,2})\b',
  ).firstMatch(src);
  if (uniOf != null) {
    setIfEmpty('institution', 'University of ${uniOf.group(1)!.trim()}');
  }

  final uniSuffix = RegExp(
    r'\b([A-Z][A-Za-z]+(?:\s+[A-Z][A-Za-z]+){0,2})\s+University\b',
  ).firstMatch(src);
  if (uniSuffix != null) {
    setIfEmpty('institution', '${uniSuffix.group(1)!.trim()} University');
  }

  final topUp = RegExp(
    r'\b(?:top[\s-]?up|topup)\b[^.\n]{0,60}?\b(?:at|with|in)\s+'
    r'([A-Z][A-Za-z]+(?:\s+[A-Z][A-Za-z]+){0,3})',
    caseSensitive: false,
  ).firstMatch(src);
  if (topUp != null) {
    setIfEmpty('institution', _tidyUni(topUp.group(1)!));
    setIfEmpty('course', 'top-up');
  }

  final degree = RegExp(
    r"\b(BSc|BA|MSc|MA|PhD|HND|OND|Bachelor(?:'s)?|Master(?:'s)?|"
    r'top[\s-]?up)\b[^.\n]{0,80}',
    caseSensitive: false,
  ).firstMatch(src);
  if (degree != null) {
    setIfEmpty('highestQualification', degree.group(0)!.trim());
    if (RegExp(r'top[\s-]?up', caseSensitive: false)
        .hasMatch(degree.group(0)!)) {
      setIfEmpty('course', 'top-up');
    }
  }

  final timelineTight = RegExp(
    r'\b(?:(?:only\s+)?(?:one|1)\s+month|(?:\d+)\s+weeks?|'
    r'visa\s+interview|TB\s+test|biometric(?:s)?|'
    r'as soon as possible|ASAP|immediate(?:ly)?)\b',
    caseSensitive: false,
  ).firstMatch(src);
  if (timelineTight != null) {
    // Why: keep a short human slice so the companion can challenge realism.
    final start = timelineTight.start;
    final sliceStart = start > 40 ? start - 40 : 0;
    final sliceEnd =
        (timelineTight.end + 60).clamp(0, src.length).toInt();
    setIfEmpty(
      'timelineNote',
      src.substring(sliceStart, sliceEnd).replaceAll(RegExp(r'\s+'), ' ').trim(),
    );
  }

  final deadline = RegExp(
    r'\b(?:deadline|until|valid(?:ity)?)\s+(?:is\s+)?'
    r'([A-Za-z]+ \d{4}|\d{1,2}/\d{4})',
    caseSensitive: false,
  ).firstMatch(src);
  if (deadline != null) {
    setIfEmpty('timelineNote', deadline.group(0)!.trim());
  }

  return Map<String, String>.unmodifiable(out);
}

String _tidyUni(String raw) {
  var s = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (!RegExp(r'university|uni\b|college|school', caseSensitive: false)
      .hasMatch(s)) {
    s = '$s University';
  }
  return s;
}
