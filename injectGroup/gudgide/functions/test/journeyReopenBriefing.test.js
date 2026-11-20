const test = require("node:test");
const assert = require("node:assert/strict");
const { buildSystemInstruction } = require("../lib/vertexAgent");

const BASE = { companionHint: "agency", corridor: "UK" };

test("journey prompt lets the companion reopen a finished briefing", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "stage-1-learn",
    journeyTaskKind: "learn",
  });
  assert.match(prompt, /REVISITING A FINISHED BRIEFING/);
  assert.match(prompt, /reopenBriefing=true ONLY/);
  assert.match(prompt, /"reopenBriefing": boolean/);
});

test("non-journey prompts never mention reopening a briefing", () => {
  const prompt = buildSystemInstruction({ ...BASE, surface: "community" });
  assert.doesNotMatch(prompt, /REVISITING A FINISHED BRIEFING/);
});
