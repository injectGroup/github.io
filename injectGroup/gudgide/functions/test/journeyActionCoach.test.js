const test = require("node:test");
const assert = require("node:assert/strict");
const {
  buildSystemInstruction,
  isJourneyActionCoachTask,
  scrubDocumentsVaultBrandText,
} = require("../lib/vertexAgent");

const BASE = { companionHint: "agency", corridor: "UK" };

test("isJourneyActionCoachTask covers flights, TB, VAC, filing packs", () => {
  assert.equal(isJourneyActionCoachTask("s3-flights-book"), true);
  assert.equal(isJourneyActionCoachTask("s3-landing-cash"), true);
  assert.equal(isJourneyActionCoachTask("s3-tb-test"), true);
  assert.equal(isJourneyActionCoachTask("s3-ng-visa-appointment"), true);
  assert.equal(isJourneyActionCoachTask("s3-learn-visa"), true);
  assert.equal(isJourneyActionCoachTask("s3-students-cas"), true);
  assert.equal(isJourneyActionCoachTask("s4-healthcare"), true);
  assert.equal(isJourneyActionCoachTask("s5-students-work-rules"), true);
  assert.equal(isJourneyActionCoachTask("s1-scam-visa-fraud"), false);
});

test("flights prompt keeps apply-with-you open when profile fields are filled", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-flights-book",
    journeyTaskTitle: "Book your flight",
    journeyTaskKind: "submitText",
    journeyCollectFields: ["timelineNote", "otherNote"],
    relocationProfile: {
      timelineNote: "Aiming for September",
      otherNote: "Looking at BA",
    },
  });
  assert.match(prompt, /Action-coach step: YES/);
  assert.match(prompt, /Act-contract gate: YES/);
  assert.match(prompt, /ACT-MODE/);
  assert.match(prompt, /APPLY-WITH-YOU LOOP/);
  assert.match(prompt, /do NOT close yet/);
  assert.match(prompt, /preferred/);
  assert.match(prompt, /default reminder datetime/);
  assert.match(prompt, /stuck-help invite|get stuck/i);
  assert.doesNotMatch(
    prompt,
    /Interview for this task is COMPLETE — do not invent new questions\. Close the process/
  );
});

test("TB learn prompt is act-mode and forbids close-on-link", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-tb-test",
    journeyTaskTitle: "Book your TB test if required",
    journeyTaskKind: "learn",
    journeyCollectFields: [],
  });
  assert.match(prompt, /Action-coach step: YES/);
  assert.match(prompt, /ACT-MODE/);
  assert.match(prompt, /milestone key: tb_test/i);
  assert.match(prompt, /APPLY-WITH-YOU still applies/);
  assert.match(prompt, /preferred/);
  assert.match(prompt, /default reminder datetime/);
  assert.match(prompt, /stuck-help invite|get stuck/i);
  assert.match(
    prompt,
    /Never set stageComplete=true merely because you shared a link/
  );
});

test("VAC biometrics prompt requires full pack, TB when needed, and calendar", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-ng-visa-appointment",
    journeyTaskTitle: "Prepare for your visa biometrics appointment",
    journeyTaskKind: "learn",
    journeyCollectFields: [],
    relocationMilestones: {
      tb_test: { status: "booked", targetWindow: "1 Dec", note: "" },
    },
  });
  assert.match(prompt, /Action-coach step: YES/);
  assert.match(prompt, /ACT-MODE/);
  assert.match(prompt, /VAC \/ BIOMETRICS APPOINTMENT/);
  assert.match(prompt, /TB certificate/);
  assert.match(prompt, /Never set stageComplete=true on the date alone/);
  assert.match(prompt, /fill JSON "checklist"/i);
  assert.match(prompt, /tickable/i);
  assert.match(prompt, /add_event critical=true/);
  assert.match(prompt, /preferred/);
  assert.match(prompt, /remindAt|default reminder datetime/);
  assert.match(prompt, /stuck-help invite|get stuck/i);
  assert.match(prompt, /YES — this step/);
  assert.match(prompt, /ALREADY CONFIRMED ON WORKING LOGISTICS PLAN: no/);
});

test("already confirmed TB milestone skips re-book instruct", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-tb-test",
    journeyTaskTitle: "Book your TB test if required",
    journeyTaskKind: "learn",
    journeyCollectFields: [],
    relocationMilestones: {
      tb_test: { status: "booked", targetWindow: "12 Dec 10am", note: "" },
    },
  });
  assert.match(prompt, /ACT-MODE/);
  assert.match(prompt, /ALREADY CONFIRMED ON WORKING LOGISTICS PLAN: YES/);
  assert.match(prompt, /Do NOT re-instruct/);
  assert.match(prompt, /window: 12 Dec 10am/);
  assert.match(prompt, /nothing unique remains/i);
});

test("already confirmed VAC adjusts to remaining pack work", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-ng-visa-appointment",
    journeyTaskTitle: "Prepare for your visa biometrics appointment",
    journeyTaskKind: "learn",
    journeyCollectFields: [],
    relocationMilestones: {
      vac_biometrics: { status: "booked", targetWindow: "5 Jan", note: "" },
      tb_test: { status: "done", targetWindow: "", note: "" },
    },
  });
  assert.match(prompt, /ALREADY CONFIRMED ON WORKING LOGISTICS PLAN: YES/);
  assert.match(prompt, /Appointment already confirmed/);
  assert.match(prompt, /do NOT re-ask them to book/i);
  assert.match(prompt, /bring-pack/i);
});

test("Journey-wide prepare→instruct and Apple-safe deferrals are in the prompt", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s1-learn-overview",
    journeyTaskKind: "learn",
    journeyCollectFields: [],
  });
  assert.match(prompt, /PREPARE → INSTRUCT/);
  assert.match(prompt, /LONG RUNWAY/);
  assert.match(prompt, /Never unlock paid human advisors/);
});

test("move-in pack coach urges capture with prefer-attach and decline OK", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s4-housing",
    journeyTaskTitle: "Move-in day pack",
    journeyTaskKind: "submitText",
    journeyCollectFields: ["otherNote"],
  });
  assert.match(prompt, /MOVE-IN DAY PACK/);
  assert.match(prompt, /ACT PROOF POLICY/);
  assert.match(prompt, /Reply here \(paperclip\)/i);
  assert.match(prompt, /decline upload|clear confirmation/i);
  assert.match(
    prompt,
    /Go capture your move-in evidence now|prefer chat-attached inventory/i
  );
});

test("ACT proof policy guides prefer attach, decline OK, and appointment remind", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-flights-book",
    journeyTaskTitle: "Book your flight",
    journeyTaskKind: "submitText",
    journeyCollectFields: ["timelineNote", "otherNote"],
  });
  assert.match(prompt, /ACT PROOF POLICY/);
  assert.match(prompt, /GUIDED FREEDOM/i);
  assert.match(prompt, /PREFER MEDIA WHEN IT HELPS/i);
  assert.match(prompt, /DECLINE \/ SKIP UPLOAD IS FINE/i);
  assert.match(prompt, /APPOINTMENTS \/ DATED ACTIONS/i);
  assert.match(prompt, /preferred remind/i);
  assert.match(prompt, /Do not invent a mandatory upload gate/i);
});

test("landing-cash coach skips closed TB/VAC and stays on cash", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    pathway: "students",
    journeyTaskId: "s3-landing-cash",
    journeyTaskTitle: "90-day landing cash plan",
    journeyTaskKind: "submitText",
    journeyCollectFields: ["fundingSource", "otherNote"],
    relocationMilestones: {
      tb_test: { status: "booked", targetWindow: "12 Dec", note: "" },
      vac_biometrics: { status: "done", targetWindow: "20 Dec", note: "" },
      flight: { status: "booked", targetWindow: "5 Jan", note: "" },
    },
  });
  assert.match(prompt, /LANDING-CASH/);
  // Why: transit (Citymapper / black cab) lives on s3-airport-transit — cash coach
  // must not re-open TB/VAC when those keys are CLOSED.
  assert.match(prompt, /s3-airport-transit/);
  assert.match(prompt, /orientation/i);
  assert.match(prompt, /CLOSED/);
  assert.match(prompt, /never lead with TB\/VAC/i);
  assert.match(prompt, /Meet & Greet/i);
  assert.match(prompt, /If tb_test is absent from OPEN/i);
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

test("documents vault prompt hides institution and forbids Aptech labels", () => {
  const prompt = buildSystemInstruction({
    ...BASE,
    surface: "journey",
    journeyTaskId: "s3-documents-vault",
    journeyTaskTitle: "Save your papers in Documents",
    journeyTaskKind: "submitText",
    journeyCollectFields: ["otherNote"],
    relocationProfile: {
      institution: "Aptech",
      otherNote: "Passport saved",
    },
  });
  assert.match(prompt, /DOCUMENTS VAULT/);
  assert.match(prompt, /Say "credentials"/);
  assert.match(prompt, /NEVER name the school/);
  assert.doesNotMatch(prompt, /institution: Aptech/);
  assert.match(prompt, /otherNote: Passport saved/);
});

test("scrubDocumentsVaultBrandText rewrites Aptech paper labels", () => {
  const out = scrubDocumentsVaultBrandText(
    "With your Aptech diploma and WAEC slip, open Documents.",
    { institution: "Aptech" }
  );
  assert.match(out, /credentials/i);
  assert.doesNotMatch(out, /aptech/i);
});
