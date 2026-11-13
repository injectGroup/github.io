/**
 * Keyword companion hint — Flutter CompanionRouter mirror.
 * Why: LLM must receive a soft default persona; model may override with reason.
 */
const AGENCY_TOPIC =
  /\b(travel\s+agenc(?:y|ies)|travel\s+agent|book(?:ing|ed)?\s+(?:a\s+)?(?:flight|flights|ticket|tickets|hotel|hotels|travel)|(?:flight|flights|airfare|itinerary|ticket|tickets)\b|(?:airport\s+)?(?:pick[- ]?up|meet\s*(?:&|and)\s*greet)|biometrics?\s+(?:appointment|booking|vfs|tls)|(?:book|schedule|arrange)\s+(?:biometrics?|tb\s*test|tuberculosis)|tb\s*test\s+(?:appointment|booking|clinic)|visa\s+(?:appointment|application\s+pack|docs?\s+pack|packaging)|(?:submit|send)\s+(?:my\s+)?(?:documents?|docs|visa\s+pack)|pre[- ]?departure\s+(?:travel|flight|packing)|accommodation\s+booking|cos\s+(?:assigned|assign)|cas\s+(?:received|issued))\b/i;

function companionHintForMessage(text) {
  const trimmed = String(text || "").trim();
  if (!trimmed) return "general";
  if (AGENCY_TOPIC.test(trimmed)) return "agency";
  return "general";
}

module.exports = { companionHintForMessage, AGENCY_TOPIC };
