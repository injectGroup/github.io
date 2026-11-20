const test = require("node:test");
const assert = require("node:assert/strict");
const { buildSystemInstruction, toolDeclarations } = require("../lib/vertexAgent");

const BASE = { companionHint: "general", corridor: "UK" };

test("setup prompt carries the live status and the safety rules", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "setup",
    setupStatus: { primaryCountry: "uk", missing: ["UK phone"] },
  });
  assert.match(prompt, /"missing":\["UK phone"\]/);
  assert.match(prompt, /update_profile_field/);
  assert.match(prompt, /userConfirmedValue=true/);
  assert.match(prompt, /CANNOT upload photos/);
  assert.doesNotMatch(prompt, /PROFILE LOCK/);
});

test("community prompt never mentions the setup edit tool", () => {
  const prompt = buildSystemInstruction({ ...BASE, surface: "community" });
  assert.doesNotMatch(prompt, /update_profile_field/);
  assert.match(prompt, /PROFILE LOCK/);
});

test("update_profile_field is declared once and requires a field", () => {
  const decls = toolDeclarations.filter((t) => t.name === "update_profile_field");
  assert.equal(decls.length, 1);
  assert.deepEqual(decls[0].parameters.required, ["field"]);
});
