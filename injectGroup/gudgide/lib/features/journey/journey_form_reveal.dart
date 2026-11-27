// Helpers for Journey Draft application / salvage.
// Why: when extract.autofillText is present the client may also append a
// "Suggested draft:" block in chat — salvage that body if needed. Models also
// dump prep notes as prose then claim a step sheet; recover that body on reopen.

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

/// True when companion chat claims Draft / a step sheet is ready.
bool companionTextClaimsFormDraftReady(String text) {
  return RegExp(
    r'suggested draft|'
    r'prepared[\s\S]{0,100}(draft|your answer|step sheet|draft sheet)|'
    r'(draft|your answer|step sheet).{0,80}(ready|prepared)|'
    r'your answer now has|'
    r'draft \(next to report|'
    r'next to report[\s\S]{0,40}draft|'
    r'review and save|'
    r'in your answer|'
    r'draft (for|on|in) this (step|journey)|'
    r'directly in the (step|draft) sheet',
    caseSensitive: false,
  ).hasMatch(text);
}

/// Recover draft body from a claim turn that never set autofillText.
String? companionSalvageDraftFromClaimText(String text) {
  final raw = text.trim();
  if (raw.isEmpty) return null;

  final suggested = companionSuggestedDraftFromText(raw);
  if (suggested != null && suggested.isNotEmpty) return suggested;

  if (!companionTextClaimsFormDraftReady(raw)) return null;

  var body = raw
      .replaceFirst(
        RegExp(
          r"\n*According to[\s\S]{0,500}?\bI(?:'ve| have) prepared\b[\s\S]*$",
          caseSensitive: false,
        ),
        '',
      )
      .replaceFirst(
        RegExp(
          r"\n*\bI(?:'ve| have) prepared\b[\s\S]*$",
          caseSensitive: false,
        ),
        '',
      )
      .replaceFirst(
        RegExp(
          r'\n*This is information about published rules[\s\S]*$',
          caseSensitive: false,
        ),
        '',
      )
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
  if (body.length < 120) return null;
  return body;
}
