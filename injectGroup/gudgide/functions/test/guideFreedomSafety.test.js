"use strict";

const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  GUIDE_SAFETY_SETTINGS,
  isBlockedOrEmptyModelResult,
  buildSystemInstruction,
} = require("../lib/vertexAgent");

describe("guide freedom safety", () => {
  it("opens all standard harm categories with BLOCK_NONE", () => {
    assert.ok(Array.isArray(GUIDE_SAFETY_SETTINGS));
    assert.ok(GUIDE_SAFETY_SETTINGS.length >= 4);
    for (const row of GUIDE_SAFETY_SETTINGS) {
      assert.equal(row.threshold, "BLOCK_NONE");
      assert.match(String(row.category), /^HARM_CATEGORY_/);
    }
  });

  it("flags SAFETY finishReason and empty candidates for freedom retry", () => {
    assert.equal(
      isBlockedOrEmptyModelResult({ candidates: [{ content: {} }] }, "SAFETY"),
      true
    );
    assert.equal(
      isBlockedOrEmptyModelResult({ candidates: [] }, "STOP"),
      true
    );
    assert.equal(
      isBlockedOrEmptyModelResult(
        { promptFeedback: { blockReason: "SAFETY" }, candidates: [{}] },
        "STOP"
      ),
      true
    );
    assert.equal(
      isBlockedOrEmptyModelResult(
        { candidates: [{ content: { parts: [{ text: '{"text":"hi"}' }] } }] },
        "STOP"
      ),
      false
    );
  });

  it("embeds GUIDED FREEDOM charter in the system instruction", () => {
    const prompt = buildSystemInstruction({
      surface: "journey",
      companionHint: "agency",
      journeyTaskId: "s1-learn-overview",
      journeyTaskTitle: "How this journey works",
      journeyTaskKind: "learn",
    });
    assert.match(prompt, /GUIDED FREEDOM/i);
    assert.match(prompt, /I am not sponsoring anyone/i);
    assert.match(prompt, /never blank out/i);
  });
});
