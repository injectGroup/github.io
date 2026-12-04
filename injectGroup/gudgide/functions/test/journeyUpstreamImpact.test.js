const test = require("node:test");
const assert = require("node:assert/strict");
const { buildSystemInstruction } = require("../lib/vertexAgent");

const BASE = { companionHint: "agency", corridor: "UK" };

test("journey prompt includes upstream impact advisory when provided", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-flights-book",
    journeyTaskKind: "submitText",
    journeyImpactAdvisory:
      'Upstream step "Visa decision" changed. Member should revisit, in order:\n1. Book flights (Journey → s3-flights-book)',
  });
  assert.match(prompt, /UPSTREAM IMPACT ADVISORY/);
  assert.match(prompt, /Visa decision/);
  assert.match(prompt, /which later steps need a revisit/);
});

test("journey prompt shows n\/a when no impact advisory", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s1-learn-overview",
    journeyTaskKind: "learn",
  });
  assert.match(prompt, /UPSTREAM IMPACT ADVISORY[\s\S]*n\/a/);
});
