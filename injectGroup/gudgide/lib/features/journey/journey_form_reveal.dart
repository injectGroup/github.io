// Heuristics for unlocking the Journey Your answer / Notes box.
// Why: the companion sometimes claims a draft is ready in chat prose while
// omitting extract.autofillText / stageComplete — the form must still appear.

/// True when companion chat claims the submission draft is ready to review.
bool companionTextClaimsFormDraftReady(String text) {
  final t = text.trim();
  if (t.isEmpty) return false;
  return RegExp(
    r'suggested draft|'
    r'prepared.{0,80}(draft|your answer)|'
    r'(draft|your answer).{0,80}(ready|prepared)|'
    r'review and save|'
    r'in your answer|'
    r'draft (for|on) this (step|journey)',
    caseSensitive: false,
  ).hasMatch(t);
}

/// Pull a draft body from an in-chat "Suggested draft:" block when present.
String? companionSuggestedDraftFromText(String text) {
  final match = RegExp(
    r'(?:—\s*)?Suggested draft:\s*\n([\s\S]+)$',
    caseSensitive: false,
  ).firstMatch(text.trim());
  final body = match?.group(1)?.trim() ?? '';
  if (body.isEmpty) return null;
  return body;
}

/// Whether the Your answer / Notes form should unlock for this reply.
bool companionProcessReadyFromSignals({
  required bool stageComplete,
  String? autofillText,
  String? modelText,
}) {
  if (stageComplete) return true;
  if ((autofillText ?? '').trim().isNotEmpty) return true;
  return companionTextClaimsFormDraftReady(modelText ?? '');
}
