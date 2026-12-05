const { test } = require("node:test");
const assert = require("node:assert/strict");
const {
  journeyActContractFor,
  journeyActMilestoneSatisfied,
  memberStatedActBooking,
  applyJourneyActCompletionGate,
  ACT_MILESTONE_KEYS,
} = require("../lib/journeyActContracts");
const {
  sanitizeRelocationMilestones,
} = require("../lib/relocationMilestones");

test("act contracts cover Stage 3 appointments and Stage 4–7 ACTs", () => {
  assert.equal(journeyActContractFor("s3-tb-test")?.milestoneKey, "tb_test");
  assert.equal(journeyActContractFor("s3-flights-book")?.milestoneKey, "flight");
  assert.equal(
    journeyActContractFor("s3-visa-decision")?.milestoneKey,
    "visa_decision"
  );
  assert.equal(
    journeyActContractFor("s3-purpose-prep")?.milestoneKey,
    "purpose_start"
  );
  assert.equal(
    journeyActContractFor("s3-students-purpose-prep")?.milestoneKey,
    "purpose_start"
  );
  assert.equal(
    journeyActContractFor("s3-workers-purpose-prep")?.milestoneKey,
    "purpose_start"
  );
  assert.equal(
    journeyActContractFor("s3-housing-search")?.milestoneKey,
    "housing_search"
  );
  assert.equal(
    journeyActContractFor("s3-scam-housing")?.milestoneKey,
    "scam_housing_search"
  );
  assert.equal(
    journeyActContractFor("s3-scam-housing")?.proofMode,
    "completion"
  );
  assert.equal(
    journeyActContractFor("s3-housing-lease")?.milestoneKey,
    "housing_lease"
  );
  assert.equal(
    journeyActContractFor("s3-housing-lease")?.proofMode,
    "completion"
  );
  assert.equal(
    journeyActContractFor("s3-fx-transfer")?.milestoneKey,
    "fx_transfer"
  );
  assert.equal(
    journeyActContractFor("s3-housing-move-in")?.milestoneKey,
    "housing_move_in"
  );
  assert.equal(
    journeyActContractFor("s3-travel-day")?.milestoneKey,
    "travel_day"
  );
  assert.equal(
    journeyActContractFor("s3-airport-transit")?.proofMode,
    "completion"
  );
  assert.equal(
    journeyActContractFor("s3-confirm-arrived")?.milestoneKey,
    "arrived"
  );
  assert.equal(
    journeyActContractFor("s3-ng-visa-appointment")?.milestoneKey,
    "vac_biometrics"
  );
  assert.match(
    journeyActContractFor("s3-ng-visa-appointment")?.proofHint || "",
    /docs-ready/i
  );
  assert.match(
    journeyActContractFor("s3-ng-visa-appointment")?.command || "",
    /bring-pack|TB certificate/i
  );
  assert.equal(
    journeyActContractFor("s3-asylum-interview")?.milestoneKey,
    "visa_interview"
  );
  assert.equal(
    journeyActContractFor("s4-housing")?.milestoneKey,
    "move_in_pack"
  );
  assert.equal(journeyActContractFor("s4-housing")?.proofMode, "completion");
  assert.match(
    journeyActContractFor("s4-housing")?.command || "",
    /Reply here \(paperclip\)/i
  );
  assert.match(
    journeyActContractFor("s4-housing")?.command || "",
    /capture your move-in evidence now/i
  );
  assert.match(
    journeyActContractFor("s4-housing")?.command || "",
    /rather not upload|clear confirmation/i
  );
  assert.match(
    journeyActContractFor("s4-housing")?.proofHint || "",
    /prefer chat-attached inventory|decline upload/i
  );
  assert.equal(
    journeyActContractFor("s5-students-work-rules")?.milestoneKey,
    "student_work_rules"
  );
  assert.equal(
    journeyActContractFor("s5-students-sponsor-ready")?.milestoneKey,
    "sponsor_ready"
  );
  assert.equal(
    journeyActContractFor("s6-scam-investment")?.milestoneKey,
    "scam_investment"
  );
  assert.equal(
    journeyActContractFor("s7-wealth-plan")?.milestoneKey,
    "wealth_plan"
  );
  assert.equal(journeyActContractFor("s3-landing-cash"), null);
  assert.equal(journeyActContractFor("s3-students-cas"), null);
  assert.ok(ACT_MILESTONE_KEYS.includes("housing_lease"));
  assert.ok(ACT_MILESTONE_KEYS.includes("move_in_pack"));
  assert.ok(ACT_MILESTONE_KEYS.includes("student_work_rules"));
});

test("conditional settle/career proofHints accept N/A outcomes", () => {
  assert.match(
    journeyActContractFor("s4-council-tax")?.proofHint || "",
    /landlord\/halls covers|exemption/i
  );
  assert.match(
    journeyActContractFor("s4-tenancy-rights")?.proofHint || "",
    /halls|no deposit|no private tenancy/i
  );
  assert.match(
    journeyActContractFor("s4-dentist")?.proofHint || "",
    /deferred|already covered/i
  );
  assert.match(
    journeyActContractFor("s5-license")?.proofHint || "",
    /not needed for my role/i
  );
  assert.match(
    journeyActContractFor("s5-pension")?.proofHint || "",
    /no UK employer yet/i
  );
  assert.match(
    journeyActContractFor("s5-payslip")?.proofHint || "",
    /not on UK payroll yet/i
  );
  assert.match(
    journeyActContractFor("s5-tax-code")?.proofHint || "",
    /not on UK payroll yet/i
  );
  assert.match(
    journeyActContractFor("s6-family-sponsor")?.proofHint || "",
    /not planning to sponsor now/i
  );
  assert.match(
    journeyActContractFor("s6-citizen-sponsor-family")?.proofHint || "",
    /not planning to sponsor now/i
  );
  assert.match(
    journeyActContractFor("s6-ilr-tracker")?.proofHint || "",
    /not aiming at ILR yet/i
  );
  assert.match(
    journeyActContractFor("s4-family-school")?.proofHint || "",
    /not needed yet/i
  );
});

test("sanitize accepts Stage 4–7 act milestone keys", () => {
  const clean = sanitizeRelocationMilestones({
    housing_lease: { status: "done", note: "viewed" },
    move_in_pack: { status: "done", note: "meters" },
    land_job_search: { status: "provisional", targetWindow: "this week" },
  });
  assert.equal(clean.housing_lease.status, "done");
  assert.equal(clean.move_in_pack.status, "done");
  assert.equal(clean.land_job_search.status, "provisional");
});

test("allowInventBooked accepts completion proof language", () => {
  assert.equal(
    memberStatedActBooking("I booked for 15 December at 10am", "s3-tb-test"),
    true
  );
  assert.equal(
    memberStatedActBooking("I registered with the Oak Tree GP", "s4-healthcare"),
    true
  );
  assert.equal(
    memberStatedActBooking(
      "Term-time 20 hours, holidays full time",
      "s5-students-work-rules"
    ),
    true
  );
  assert.equal(
    memberStatedActBooking("tell me more about clinics", "s3-tb-test"),
    false
  );
});

test("act completion gate blocks stageComplete without booked milestone", () => {
  const blocked = applyJourneyActCompletionGate(
    {
      stageComplete: true,
      extract: {
        relocationMilestones: {
          tb_test: { status: "provisional" },
        },
      },
    },
    { taskId: "s3-tb-test", milestones: {} }
  );
  assert.equal(blocked.stageComplete, false);

  const open = applyJourneyActCompletionGate(
    {
      stageComplete: true,
      extract: {
        relocationMilestones: {
          move_in_pack: { status: "done" },
        },
      },
    },
    { taskId: "s4-housing", milestones: {} }
  );
  assert.equal(open.stageComplete, true);
  assert.equal(journeyActMilestoneSatisfied("done"), true);

  const leaseOpen = applyJourneyActCompletionGate(
    {
      stageComplete: true,
      extract: {
        relocationMilestones: {
          housing_lease: { status: "done" },
        },
      },
    },
    { taskId: "s3-housing-lease", milestones: {} }
  );
  assert.equal(leaseOpen.stageComplete, true);
});
