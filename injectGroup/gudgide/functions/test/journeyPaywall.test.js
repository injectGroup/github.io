const test = require("node:test");
const assert = require("node:assert/strict");
const {
  AI_QUOTA,
  QUOTA_REASON,
  decideJourneyGate,
  normalizeUsage,
  quotaMessage,
} = require("../lib/aiQuota");

const NOW = new Date("2026-11-19T10:00:00Z");
const freshUsage = () => normalizeUsage(null, NOW);

test("Plus member is never gated on the Journey companion", () => {
  const gate = decideJourneyGate({
    tier: "plus",
    taskId: "s4-first-90-days",
    usage: freshUsage(),
  });
  assert.equal(gate.allowed, true);
});

test("Free member can use the companion on a Stage 1 task", () => {
  const gate = decideJourneyGate({
    tier: "free",
    taskId: "s1-learn-overview",
    usage: freshUsage(),
  });
  assert.equal(gate.allowed, true);
});

test("Free member is denied the companion on Stage 2+ tasks", () => {
  for (const taskId of ["s2-capital-plan", "s5-career-pivot", "s7-wealth"]) {
    const gate = decideJourneyGate({ tier: "free", taskId, usage: freshUsage() });
    assert.equal(gate.allowed, false, taskId);
    assert.equal(gate.reason, QUOTA_REASON.journeyPlusRequired);
  }
});

test("missing or malformed task ids fail closed for Free members", () => {
  for (const taskId of [null, undefined, "", "../s1-x", "s1-x/../../users", "x".repeat(200)]) {
    const gate = decideJourneyGate({ tier: "free", taskId, usage: freshUsage() });
    assert.equal(gate.allowed, false, String(taskId));
    assert.equal(gate.reason, QUOTA_REASON.journeyPlusRequired);
  }
});

test("Free Stage 1 companion stops after the per-task turn cap", () => {
  const cap = AI_QUOTA.journeyStage1CompanionTurnsPerTask;
  const usage = normalizeUsage(
    { companionTurnsByTask: { "s1-learn-overview": cap } },
    NOW
  );
  const capped = decideJourneyGate({
    tier: "free",
    taskId: "s1-learn-overview",
    usage,
  });
  assert.equal(capped.allowed, false);
  assert.equal(capped.reason, QUOTA_REASON.journeyStage1TurnCap);

  // The cap is per task, so another Stage 1 step still works.
  const other = decideJourneyGate({
    tier: "free",
    taskId: "s1-students-roi",
    usage,
  });
  assert.equal(other.allowed, true);
});

test("per-task turn counters survive a new month and drop malformed rows", () => {
  const usage = normalizeUsage(
    {
      monthKey: "2026-10",
      companionTurnsByTask: {
        "s1-learn-overview": 2,
        "not-a-stage-one-id": 9,
        "s1-bad": "lots",
        "s1-negative": -4,
      },
    },
    NOW
  );
  assert.deepEqual(usage.companionTurnsByTask, { "s1-learn-overview": 2 });
});

test("the Journey cap and reasons have user-facing copy without advisor or booking promises", () => {
  for (const reason of [
    QUOTA_REASON.journeyPlusRequired,
    QUOTA_REASON.journeyStage1TurnCap,
  ]) {
    const copy = quotaMessage(reason);
    assert.ok(copy.length > 0);
    assert.doesNotMatch(copy, /advis|book/i);
  }
});
