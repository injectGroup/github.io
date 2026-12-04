const test = require("node:test");
const assert = require("node:assert/strict");
const {
  sanitizeRelocationMilestones,
  mergeRelocationMilestones,
  formatLogisticsPlanBlock,
  heuristicMilestonesFromText,
  closeMilestonesForVerifiedActTasks,
  scrubClosedLogisticsReminders,
} = require("../lib/relocationMilestones");
const { buildSystemInstruction } = require("../lib/vertexAgent");

test("sanitize keeps only known milestone ids and statuses", () => {
  const clean = sanitizeRelocationMilestones({
    tb_test: { status: "provisional", targetWindow: "December 2026", note: "x" },
    fake: { status: "booked", targetWindow: "now" },
    vac_biometrics: { status: "BOOKED", targetWindow: "Jan" },
    visa_interview: { status: "nope", targetWindow: "x" },
  });
  assert.equal(clean.tb_test.status, "provisional");
  assert.equal(clean.vac_biometrics.status, "booked");
  assert.equal(clean.fake, undefined);
  assert.equal(clean.visa_interview, undefined);
});

test("merge softens invented booked to provisional when no prior milestone", () => {
  const merged = mergeRelocationMilestones(
    {},
    {
      tb_test: {
        status: "booked",
        targetWindow: "December",
        note: "model invented",
      },
    },
    { allowInventBooked: false }
  );
  assert.equal(merged.tb_test.status, "provisional");
  assert.match(merged.tb_test.targetWindow, /December/i);
});

test("merge allows booked when allowInventBooked is true", () => {
  const merged = mergeRelocationMilestones(
    {},
    {
      tb_test: { status: "booked", targetWindow: "12 Dec", note: "" },
    },
    { allowInventBooked: true }
  );
  assert.equal(merged.tb_test.status, "booked");
});

test("merge advances provisional to booked and rejects downgrade", () => {
  const existing = {
    visa_interview: {
      status: "booked",
      targetWindow: "December",
      note: "VAC done",
    },
  };
  const merged = mergeRelocationMilestones(
    existing,
    {
      visa_interview: {
        status: "provisional",
        targetWindow: "January",
        note: "oops",
      },
    },
    { allowInventBooked: false }
  );
  assert.equal(merged.visa_interview.status, "booked");
  assert.match(merged.visa_interview.targetWindow, /January/i);
});

test("formatLogisticsPlanBlock includes Path A framing and milestones", () => {
  const block = formatLogisticsPlanBlock(
    {
      tb_test: {
        status: "provisional",
        targetWindow: "December 2026",
        note: "before January move",
      },
    },
    "one month for visa interview and TB test"
  );
  assert.match(block, /WORKING ACT \/ LOGISTICS PLAN/);
  assert.match(block, /NOT immigration advice/i);
  assert.match(block, /tb_test: provisional/);
  assert.match(block, /timelineNote/);
  assert.match(block, /OPEN/);
});

test("formatLogisticsPlanBlock marks booked/done as CLOSED for landing-cash", () => {
  const block = formatLogisticsPlanBlock(
    {
      tb_test: { status: "booked", targetWindow: "12 Dec", note: "" },
      vac_biometrics: { status: "done", targetWindow: "20 Dec", note: "" },
      flight: { status: "booked", targetWindow: "5 Jan", note: "" },
    },
    ""
  );
  assert.match(block, /CLOSED/);
  assert.match(block, /do NOT remind/i);
  assert.match(block, /s3-landing-cash/);
  assert.match(block, /tb_test: booked/);
  assert.doesNotMatch(block, /OPEN \(still need action[\s\S]*tb_test/);
});

test("heuristicMilestonesFromText extracts TB and visa interview windows", () => {
  const digest =
    "[s1-learn-overview] user: Doing a top up at Middlesex. One month for visa interview and TB test in December.";
  const m = heuristicMilestonesFromText(digest, {});
  assert.equal(m.tb_test.status, "provisional");
  assert.equal(m.visa_interview.status, "provisional");
  assert.match(m.tb_test.targetWindow || "", /December|one month/i);
});

test("closeMilestonesForVerifiedActTasks closes TB and VAC when steps verified", () => {
  const { milestones, changed } = closeMilestonesForVerifiedActTasks(
    {
      tb_test: {
        status: "provisional",
        targetWindow: "December",
        note: "Mentioned",
      },
    },
    ["s3-tb-test", "s3-ng-visa-appointment"]
  );
  assert.equal(changed, true);
  assert.equal(milestones.tb_test.status, "done");
  assert.equal(milestones.vac_biometrics.status, "done");
  assert.match(milestones.tb_test.targetWindow || "", /December/i);
});

test("heuristic does not reopen TB when s3-tb-test is verified", () => {
  const digest =
    "[s1-learn-overview] user: One month for visa interview and TB test in December.";
  const m = heuristicMilestonesFromText(
    digest,
    { tb_test: { status: "done", targetWindow: "December", note: "Closed" } },
    { verifiedActTaskIds: ["s3-tb-test"] }
  );
  assert.equal(m.tb_test.status, "done");
  assert.equal(m.visa_interview.status, "provisional");
});

test("heuristic skips creating provisional TB when act step verified", () => {
  const digest =
    "[s1-learn-overview] user: One month for visa interview and TB test.";
  const m = heuristicMilestonesFromText(digest, {}, {
    verifiedActTaskIds: ["s3-tb-test"],
  });
  assert.equal(m.tb_test, undefined);
  assert.equal(m.visa_interview.status, "provisional");
});

test("formatLogisticsPlanBlock forbids inventing TB booking when not OPEN", () => {
  const block = formatLogisticsPlanBlock(
    {
      tb_test: { status: "done", targetWindow: "", note: "Closed when verified" },
    },
    "one month for visa interview and TB test"
  );
  assert.match(block, /If tb_test is absent from OPEN/i);
  assert.match(block, /even if timelineNote/i);
  assert.doesNotMatch(block, /OPEN \(still need action[\s\S]*tb_test/);
});

test("scrubClosedLogisticsReminders strips IOM TB booking nags on FX", () => {
  const text =
    "With your 28 November flight locked in and your BSc IT top-up at Middlesex University London on the horizon, do keep a watchful eye on booking your IOM TB test and visa appointment slots in Lagos or Abuja, as year-end appointments fill up rapidly.\n\n" +
    "Now, between now and your arrival in London, currency fluctuations can quietly eat into your landing runway.";
  const out = scrubClosedLogisticsReminders(text, {
    journeyTaskId: "s3-fx-transfer",
    milestones: {
      tb_test: { status: "done", targetWindow: "", note: "" },
      vac_biometrics: { status: "done", targetWindow: "", note: "" },
    },
  });
  assert.doesNotMatch(out, /IOM|TB\s*test/i);
  assert.match(out, /currency fluctuations/i);
});

test("scrubClosedLogisticsReminders leaves TB language on the TB step", () => {
  const text = "Shall we book your TB test at an approved clinic?";
  const out = scrubClosedLogisticsReminders(text, {
    journeyTaskId: "s3-tb-test",
    milestones: {
      tb_test: { status: "done", targetWindow: "", note: "" },
    },
  });
  assert.match(out, /TB\s*test/i);
});

test("closeMilestonesForVerifiedActTasks cascades visa_interview with visa decision", () => {
  const { milestones, changed } = closeMilestonesForVerifiedActTasks(
    {
      visa_interview: {
        status: "provisional",
        targetWindow: "30 December",
        note: "Mentioned in Journey chat",
      },
    },
    ["s3-visa-decision"]
  );
  assert.equal(changed, true);
  assert.equal(milestones.visa_decision.status, "done");
  assert.equal(milestones.visa_interview.status, "done");
  assert.match(milestones.visa_interview.targetWindow || "", /30 December/i);
});

test("merge closes provisional visa_interview when visa_decision becomes done", () => {
  const merged = mergeRelocationMilestones(
    {
      visa_interview: {
        status: "provisional",
        targetWindow: "30 December",
        note: "Mentioned in Journey chat",
      },
    },
    {
      visa_decision: {
        status: "done",
        targetWindow: "",
        note: "Interview passed — waiting travel",
      },
    },
    { allowInventBooked: true }
  );
  assert.equal(merged.visa_decision.status, "done");
  assert.equal(merged.visa_interview.status, "done");
});

test("heuristic does not reopen visa_interview when s3-visa-decision is verified", () => {
  const digest =
    "[s1-learn-overview] user: One month for visa interview and TB test in December.";
  const m = heuristicMilestonesFromText(
    digest,
    {
      visa_decision: {
        status: "done",
        targetWindow: "",
        note: "Closed when Journey step verified",
      },
    },
    { verifiedActTaskIds: ["s3-visa-decision"] }
  );
  assert.equal(m.visa_decision.status, "done");
  assert.equal(m.visa_interview.status, "done");
});

test("scrubClosedLogisticsReminders strips provisional visa interview on housing", () => {
  const text =
    "While keeping an eye on your provisional 30 December visa interview window, we need to make sure your accommodation plans stay completely protected from overseas rental fraud.\n\n" +
    "Even though you have lined up a private room in a shared house for your Middlesex studies, keep these essential watch-fors front and centre:";
  const out = scrubClosedLogisticsReminders(text, {
    journeyTaskId: "s3-scam-housing",
    milestones: {
      visa_decision: { status: "done", targetWindow: "", note: "" },
      visa_interview: {
        status: "provisional",
        targetWindow: "30 December",
        note: "Mentioned",
      },
    },
  });
  assert.doesNotMatch(out, /visa interview/i);
  assert.doesNotMatch(out, /30 December/i);
  assert.match(out, /accommodation plans|watch-fors|Middlesex/i);
});

test("formatLogisticsPlanBlock hides OPEN visa_interview after visa_decision CLOSED", () => {
  const block = formatLogisticsPlanBlock(
    {
      visa_decision: { status: "done", targetWindow: "", note: "" },
      visa_interview: {
        status: "provisional",
        targetWindow: "30 December",
        note: "Mentioned",
      },
    },
    "one month for visa interview"
  );
  assert.match(block, /visa_interview: done/i);
  assert.doesNotMatch(block, /OPEN \(still need action[\s\S]*visa_interview/);
  assert.match(block, /visa_decision is CLOSED/i);
});

test("closeMilestonesForVerifiedActTasks leaves booked alone", () => {
  const { milestones, changed } = closeMilestonesForVerifiedActTasks(
    {
      tb_test: { status: "booked", targetWindow: "12 Dec", note: "" },
      vac_biometrics: { status: "done", targetWindow: "20 Dec", note: "" },
    },
    ["s3-tb-test", "s3-ng-visa-appointment"]
  );
  assert.equal(changed, false);
  assert.equal(milestones.tb_test.status, "booked");
  assert.equal(milestones.vac_biometrics.status, "done");
});

test("formatLogisticsPlanBlock forbids TB/VAC reminders when CLOSED", () => {
  const block = formatLogisticsPlanBlock(
    {
      tb_test: { status: "done", targetWindow: "", note: "" },
      vac_biometrics: { status: "done", targetWindow: "", note: "" },
    },
    ""
  );
  assert.match(block, /After tb_test is CLOSED/i);
  assert.match(block, /After vac_biometrics is CLOSED/i);
  assert.doesNotMatch(block, /OPEN \(still need action[\s\S]*tb_test/);
  assert.doesNotMatch(block, /OPEN \(still need action[\s\S]*vac_biometrics/);
});

test("Journey prompt includes logistics plan and lead-time on empty collectFields", () => {
  const prompt = buildSystemInstruction({
    surface: "journey",
    companionHint: "agency",
    corridor: "NG",
    pathway: "students",
    journeyTaskId: "s1-scam-visa-fraud",
    journeyTaskTitle: "Spot visa and document fraud",
    journeyTaskLearnBody: "Know the warning signs.",
    journeyTaskKind: "learn",
    journeyCollectFields: [],
    relocationProfile: {
      institution: "Middlesex University",
      timelineNote: "one month for visa interview and TB test",
    },
    relocationMilestones: {
      tb_test: {
        status: "provisional",
        targetWindow: "December",
        note: "Mentioned in Journey chat",
      },
      visa_interview: {
        status: "provisional",
        targetWindow: "December",
        note: "Mentioned in Journey chat",
      },
    },
    priorJourneyAnswers: "",
  });
  assert.match(prompt, /WORKING LOGISTICS PLAN/);
  assert.match(prompt, /TIMELINE OWNERSHIP/);
  assert.match(prompt, /LEAD-TIME REALISM/);
  assert.match(prompt, /tb_test: provisional/);
  assert.match(prompt, /propose_workspace_action/);
  assert.match(prompt, /bridge beat/i);
  assert.match(prompt, /NOT immigration advice/i);
});
