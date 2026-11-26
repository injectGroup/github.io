const test = require("node:test");
const assert = require("node:assert/strict");
const {
  companionTextClaimsFormDraftReady,
  salvageDraftBodyFromText,
  stripFalseDraftClaim,
  repairJourneyDraftReveal,
  buildSystemInstruction,
} = require("../lib/vertexAgent");

test("detects companion claims that Your answer / step sheet has a draft", () => {
  assert.equal(
    companionTextClaimsFormDraftReady(
      "I have prepared your complete CAS draft directly in the step sheet so you can review and save it."
    ),
    true
  );
  assert.equal(
    companionTextClaimsFormDraftReady(
      "Your answer now has the draft — edit and Submit for a check."
    ),
    true
  );
  assert.equal(
    companionTextClaimsFormDraftReady("What is still missing from your dossier?"),
    false
  );
});

test("salvages Suggested draft and headed dossier bodies", () => {
  assert.equal(
    salvageDraftBodyFromText("Hi.\n\n—\nSuggested draft:\nLine one\nLine two"),
    "Line one\nLine two"
  );
  const headed = salvageDraftBodyFromText(
    "Here you go.\n\n## CAS and credibility prep\n- Passport copy\n- CAS letter\n- Bank statements covering 28 days\n- TB certificate plan\n- First 90 days cash buffer"
  );
  assert.match(headed, /CAS and credibility prep/);
  assert.equal(salvageDraftBodyFromText("Short note only."), null);
});

test("repairJourneyDraftReveal fills autofillText when claim omitted extract", () => {
  const repaired = repairJourneyDraftReveal({
    surface: "journey",
    journeyTaskKind: "submitText",
    text:
      "I have prepared your complete CAS draft directly in the step sheet.\n\n## CAS and credibility prep\n- Passport\n- CAS\n- Funds evidence\n- TB plan\n- Landing cash",
    extract: null,
    stageComplete: false,
  });
  assert.equal(repaired.stageComplete, true);
  assert.match(String(repaired.extract?.autofillText || ""), /CAS and credibility prep/);
});

test("repairJourneyDraftReveal salvages CAS prose claim into autofillText", () => {
  const text = `For your CAS shield, precision is everything. Verify every character matches your passport and that tuition reflects any scholarship.

When it comes to credibility interview prep, speak naturally about why this course fits your career and how your funds cover maintenance.

According to Student visa rules verified on GOV.UK, interviewers assess genuine intention. I have prepared your complete CAS and credibility prep draft directly in the step sheet so you can review and save it.

This is information about published rules, not personalised immigration advice.`;
  const repaired = repairJourneyDraftReveal({
    surface: "journey",
    journeyTaskKind: "submitText",
    journeyTaskId: "s3-students-cas",
    text,
    extract: null,
    stageComplete: false,
  });
  assert.equal(repaired.stageComplete, true);
  assert.ok(String(repaired.extract?.autofillText || "").length >= 120);
  assert.match(String(repaired.extract?.autofillText || ""), /CAS shield/);
  assert.doesNotMatch(repaired.text, /step sheet/i);
  assert.match(repaired.text, /Draft \(next to Report/i);
});

test("repairJourneyDraftReveal strips false claims when nothing to salvage", () => {
  const repaired = repairJourneyDraftReveal({
    surface: "journey",
    journeyTaskKind: "submitText",
    text: "I have prepared your draft in the step sheet so you can review and save it.",
    extract: null,
    stageComplete: false,
  });
  assert.equal(repaired.stageComplete, false);
  assert.equal(repaired.extract?.autofillText, undefined);
  assert.match(repaired.text, /Draft/i);
  assert.doesNotMatch(repaired.text, /step sheet/i);
  assert.doesNotMatch(
    repaired.text,
    /I have prepared your draft in the step sheet/i
  );
});

test("repairJourneyDraftReveal ignores learn kinds and mid-chat headings", () => {
  const learn = repairJourneyDraftReveal({
    surface: "journey",
    journeyTaskKind: "learn",
    text: "I have prepared a draft in Your answer.",
    extract: null,
    stageComplete: false,
  });
  assert.equal(learn.stageComplete, false);
  assert.equal(learn.extract, null);

  const mid = repairJourneyDraftReveal({
    surface: "journey",
    journeyTaskKind: "submitText",
    text:
      "Let’s list what you need.\n\n## CAS and credibility prep\n- Passport\n- CAS\n- Funds evidence\n- TB plan\n- Landing cash",
    extract: null,
    stageComplete: false,
  });
  assert.equal(mid.stageComplete, false);
  assert.equal(mid.extract, null);
});

test("stripFalseDraftClaim leaves honest follow-up copy", () => {
  const out = stripFalseDraftClaim(
    "Great work. I have prepared your draft in the step sheet. Ask if stuck."
  );
  assert.match(out, /put the draft in Draft/i);
});

test("journey prompt still requires autofillText on submit closing turns", () => {
  const prompt = buildSystemInstruction({
    companionHint: "agency",
    corridor: "UK",
    surface: "journey",
    journeyTaskId: "s3-learn-visa",
    journeyTaskKind: "submitText",
  });
  assert.match(prompt, /extract\.autofillText/);
  assert.match(prompt, /Draft is always next to Report/);
  assert.match(prompt, /Never claim the draft is ready unless extract\.autofillText/);
});
