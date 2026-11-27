"use strict";

const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  salvagePartialAgentJson,
  isIncompleteCompanionReply,
  parseJsonLoose,
} = require("../lib/vertexAgent");

describe("incomplete companion reply (MAX_TOKENS mid-text)", () => {
  it("marks unclosed text as incomplete and never stageComplete", () => {
    const raw =
      '{"text": "We need to ensure your front door is open so your travel';
    const salvaged = salvagePartialAgentJson(raw);
    assert.ok(salvaged);
    assert.match(salvaged.text, /travel…$/);
    assert.equal(salvaged.textIncomplete, true);
    assert.equal(salvaged.stageComplete, false);
  });

  it("detects incomplete salvage for silent retry", () => {
    const raw =
      '{"text": "Keep an eye on official booking queues for your visa interview preparation so your travel';
    const salvaged = salvagePartialAgentJson(raw);
    assert.equal(
      isIncompleteCompanionReply(salvaged, "MAX_TOKENS", raw),
      true
    );
  });

  it("does not flag a finished short reply", () => {
    const whole = JSON.stringify({
      text: "Confirm your landlord move-in date matches your flight — what date is on the contract?",
      companion: "agency",
      stageComplete: false,
    });
    const parsed = parseJsonLoose(whole);
    assert.equal(isIncompleteCompanionReply(parsed, "STOP", whole), false);
    assert.equal(parsed.textIncomplete, undefined);
  });
});
