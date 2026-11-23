#!/usr/bin/env node
/**
 * Smoke: truncated Journey companion JSON (MAX_TOKENS) still yields text.
 */
const assert = require("assert");
const {
  parseJsonLoose,
  salvagePartialAgentJson,
  isHollowCompanionText,
  HOLLOW_GROUNDED_FALLBACK,
} = require("../lib/vertexAgent");

const truncated = `{
  "text": "### Proof of funds\\n\\nHold the money for 28 days without unauthori`;

const salvaged = salvagePartialAgentJson(truncated);
assert.ok(salvaged, "salvage should return an object");
assert.match(salvaged.text, /Proof of funds/);
assert.match(salvaged.text, /…$/);

const parsed = parseJsonLoose(truncated);
assert.ok(parsed?.text, "parseJsonLoose should salvage truncated JSON");
assert.match(parsed.text, /Proof of funds/);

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

// Why: truncate before "text" cannot be salvaged — hollow detect must fire.
const beforeText = `{"companion":"agency","citations":[{"title":"GOV.UK","url":"https://www.gov.uk/`;
assert.strictEqual(salvagePartialAgentJson(beforeText), null);
assert.strictEqual(parseJsonLoose(beforeText), null);
assert.ok(isHollowCompanionText(""));
assert.ok(isHollowCompanionText(HOLLOW_GROUNDED_FALLBACK));
assert.ok(!isHollowCompanionText("Here is a real opening."));

console.log("testParseJsonLoose: ok");
