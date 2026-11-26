const test = require("node:test");
const assert = require("node:assert/strict");
const {
  buildSystemInstruction,
  isJourneyActionCoachTask,
} = require("../lib/vertexAgent");

const BASE = { companionHint: "agency", corridor: "UK" };

test("isJourneyActionCoachTask covers landing plan, TB, VAC, filing packs", () => {
  assert.equal(isJourneyActionCoachTask("s3-landing-plan"), true);
  assert.equal(isJourneyActionCoachTask("s3-citizen-landing-plan"), true);
  assert.equal(isJourneyActionCoachTask("s3-tb-test"), true);
  assert.equal(isJourneyActionCoachTask("s3-ng-visa-appointment"), true);
  assert.equal(isJourneyActionCoachTask("s3-learn-visa"), true);
  assert.equal(isJourneyActionCoachTask("s3-students-cas"), true);
  assert.equal(isJourneyActionCoachTask("s1-scam-visa-fraud"), false);
  assert.equal(isJourneyActionCoachTask("s4-healthcare"), false);
});

test("landing-plan prompt keeps apply-with-you open when profile fields are filled", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-landing-plan",
    journeyTaskTitle: "Flight, TB test, and 90-day landing cash plan",
    journeyTaskKind: "submitText",
    journeyCollectFields: ["timelineNote", "fundingSource", "otherNote"],
    relocationProfile: {
      timelineNote: "Aiming for September",
      fundingSource: "Family savings",
      otherNote: "Rough landing cash still open",
    },
  });
  assert.match(prompt, /Action-coach step: YES/);
  assert.match(prompt, /APPLY-WITH-YOU LOOP/);
  assert.match(prompt, /WATCH-FORS/);
  assert.match(prompt, /do NOT close yet/);
  assert.doesNotMatch(
    prompt,
    /Interview for this task is COMPLETE — do not invent new questions\. Close the process/
  );
  assert.match(prompt, /Landing-plan drafts/);
});

test("TB learn prompt is action-coach and forbids close-on-link", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-tb-test",
    journeyTaskTitle: "Complete your TB test if required",
    journeyTaskKind: "learn",
    journeyCollectFields: [],
  });
  assert.match(prompt, /Action-coach step: YES/);
  assert.match(prompt, /APPLY-WITH-YOU still applies/);
  assert.match(
    prompt,
    /Never set stageComplete=true merely because you shared a link/
  );
});

test("non action-coach interview-complete still closes", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s2-funding-self",
    journeyTaskKind: "submitText",
    journeyCollectFields: ["fundingSource", "timelineNote"],
    relocationProfile: {
      fundingSource: "Savings",
      timelineNote: "2026",
    },
  });
  assert.match(prompt, /Action-coach step: no/);
  assert.match(
    prompt,
    /Interview for this task is COMPLETE — do not invent new questions\. Close the process/
  );
});
