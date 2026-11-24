// Helpers for Journey Your answer draft application.
// Why: when extract.autofillText is present the client may also append a
// "Suggested draft:" block in chat — salvage that body if needed. Chat prose
// alone must never unlock the form.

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
