const test = require("node:test");
const assert = require("node:assert/strict");
const {
  journeyActContractFor,
  journeyActMilestoneSatisfied,
  memberStatedActBooking,
  applyJourneyActCompletionGate,
} = require("../lib/journeyActContracts");
const {
  sanitizeRelocationMilestones,
  mergeRelocationMilestones,
} = require("../lib/relocationMilestones");

test("act contracts cover TB, flights, VAC, interview, family, visitors", () => {
  assert.equal(journeyActContractFor("s3-tb-test")?.milestoneKey, "tb_test");
  assert.equal(journeyActContractFor("s3-flights-book")?.milestoneKey, "flight");
  assert.equal(
    journeyActContractFor("s3-ng-visa-appointment")?.milestoneKey,
    "vac_biometrics"
  );
  assert.equal(
    journeyActContractFor("s3-asylum-interview")?.milestoneKey,
    "visa_interview"
  );
  assert.equal(
    journeyActContractFor("s3-family-ihs")?.milestoneKey,
    "vac_biometrics"
  );
  assert.equal(
    journeyActContractFor("s3-visitors-border")?.milestoneKey,
    "vac_biometrics"
  );
  assert.equal(journeyActContractFor("s3-landing-cash"), null);
  assert.equal(journeyActContractFor("s3-students-cas"), null);
});

test("flight milestone sanitizes", () => {
  const clean = sanitizeRelocationMilestones({
    flight: { status: "booked", targetWindow: "12 Dec", note: "BA123" },
  });
  assert.equal(clean.flight.status, "booked");
  assert.match(clean.flight.targetWindow, /Dec/i);
});

test("allowInventBooked accepts first booked when member stated booking", () => {
  assert.equal(
    memberStatedActBooking("I booked for 15 December at 10am", "s3-tb-test"),
    true
  );
  assert.equal(
    memberStatedActBooking("I do not need a TB test", "s3-tb-test"),
    true
  );
  assert.equal(
    memberStatedActBooking("tell me more about clinics", "s3-tb-test"),
    false
  );

  const merged = mergeRelocationMilestones(
    {},
    {
      tb_test: {
        status: "booked",
        targetWindow: "15 December 10:00",
        note: "",
      },
    },
    { allowInventBooked: true }
  );
  assert.equal(merged.tb_test.status, "booked");
});

test("act completion gate blocks stageComplete without booked milestone", () => {
  const blocked = applyJourneyActCompletionGate(
    {
      stageComplete: true,
      extract: {
        relocationMilestones: {
          tb_test: { status: "provisional", targetWindow: "Dec", note: "" },
        },
      },
    },
    { taskId: "s3-tb-test", milestones: {} }
  );
  assert.equal(blocked.stageComplete, false);
  assert.equal(blocked.gated, true);

  const open = applyJourneyActCompletionGate(
    {
      stageComplete: true,
      extract: {
        relocationMilestones: {
          tb_test: { status: "booked", targetWindow: "15 Dec", note: "" },
        },
      },
    },
    { taskId: "s3-tb-test", milestones: {} }
  );
  assert.equal(open.stageComplete, true);
  assert.equal(open.gated, false);
  assert.equal(journeyActMilestoneSatisfied("done"), true);
});
