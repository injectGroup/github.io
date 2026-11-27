#!/usr/bin/env node
/**
 * Smoke: truncated Journey companion JSON (MAX_TOKENS) still yields text.
 */
const assert = require("assert");
const {
  parseJsonLoose,
  salvagePartialAgentJson,
  isIncompleteCompanionReply,
  isHollowCompanionText,
  HOLLOW_GROUNDED_FALLBACK,
} = require("../lib/vertexAgent");

const truncated = `{
  "text": "### Proof of funds\\n\\nHold the money for 28 days without unauthori`;

const salvaged = salvagePartialAgentJson(truncated);
assert.ok(salvaged, "salvage should return an object");
assert.match(salvaged.text, /Proof of funds/);
assert.match(salvaged.text, /…$/);
assert.strictEqual(salvaged.textIncomplete, true);
assert.strictEqual(salvaged.stageComplete, false);
assert.ok(
  isIncompleteCompanionReply(salvaged, "MAX_TOKENS", truncated),
  "incomplete salvage must trigger retry detect"
);

const parsed = parseJsonLoose(truncated);
assert.ok(parsed?.text, "parseJsonLoose should salvage truncated JSON");
assert.match(parsed.text, /Proof of funds/);
assert.strictEqual(parsed.textIncomplete, true);

const whole = JSON.stringify({
  text: "Short answer.",
  companion: "general",
  citations: [],
  checklist: [],
  hitl: false,
  extract: null,
  appActions: [],
  stageComplete: false,
});
assert.strictEqual(parseJsonLoose(whole).text, "Short answer.");
assert.ok(
  !isIncompleteCompanionReply(parseJsonLoose(whole), "STOP", whole),
  "complete JSON must not look incomplete"
);

// Why: truncate before "text" cannot be salvaged — hollow detect must fire.
const beforeText = `{"companion":"agency","citations":[{"title":"GOV.UK","url":"https://www.gov.uk/`;
assert.strictEqual(salvagePartialAgentJson(beforeText), null);
assert.strictEqual(parseJsonLoose(beforeText), null);
assert.ok(
  isIncompleteCompanionReply({}, "MAX_TOKENS", beforeText),
  "MAX_TOKENS mid-object without closed brace is incomplete"
);
assert.ok(isHollowCompanionText(""));
assert.ok(isHollowCompanionText(HOLLOW_GROUNDED_FALLBACK));
assert.ok(!isHollowCompanionText("Here is a real opening."));

console.log("testParseJsonLoose: ok");
