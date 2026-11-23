const test = require("node:test");
const assert = require("node:assert/strict");
const {
  MAX_STRIKES,
  STAGE,
  STRIKE_COOLDOWN_MS,
  planStrike,
  stageForStrike,
  staffAlertReasonFor,
} = require("../lib/strikes");
const { applyDelta, applyStrikePenalty, trustScoreFor } = require("../lib/reputation");

const NOW = 1_800_000_000_000;
const REASON = "contact_exfiltration";

test("three strikes: warning, final warning, ban", () => {
  assert.equal(MAX_STRIKES, 3);
  assert.equal(stageForStrike(1), STAGE.WARNING);
  assert.equal(stageForStrike(2), STAGE.FINAL_WARNING);
  assert.equal(stageForStrike(3), STAGE.BANNED);
});

test("strike 1 warns and floors trust when there is no earned help", () => {
  const plan = planStrike({}, NOW, REASON);
  assert.equal(plan.counted, true);
  assert.equal(plan.strikeCount, 1);
  assert.equal(plan.stage, STAGE.WARNING);
  assert.equal(plan.banned, false);
  // Building members start at 0 earned; strike penalty hits the floor (10).
  assert.equal(plan.trustScore, 10);
  assert.equal(plan.reputation.strikes, 1);
  assert.equal(staffAlertReasonFor(plan.stage), null);
  assert.match(plan.notice, /strike 1 of 3/);
});

test("strike 1 on a helper with evidence recalculates trust with the penalty", () => {
  const plan = planStrike(
    {
      reputation: {
        helpfulCount: 20,
        aiVerifiedCount: 5,
        trustScore: trustScoreFor(20, 5, 0),
        strikes: 0,
      },
    },
    NOW,
    REASON
  );
  assert.equal(plan.counted, true);
  assert.equal(plan.strikeCount, 1);
  assert.equal(plan.trustScore, trustScoreFor(20, 5, 1));
  assert.equal(plan.reputation.helpfulCount, 20);
  assert.ok(plan.trustDelta < 0);
});

test("strike 2 is a final warning and alerts staff", () => {
  const plan = planStrike(
    { banStrikes: 1, lastStrikeAtMs: NOW - STRIKE_COOLDOWN_MS - 1 },
    NOW,
    REASON
  );
  assert.equal(plan.strikeCount, 2);
  assert.equal(plan.stage, STAGE.FINAL_WARNING);
  assert.equal(plan.trustScore, 10);
  assert.equal(staffAlertReasonFor(plan.stage), "strike_final_warning");
  assert.match(plan.notice, /Final warning/);
});

test("strike 3 bans, keeps trust at the floor and alerts staff", () => {
  const plan = planStrike(
    { banStrikes: 2, lastStrikeAtMs: NOW - 3_600_000 },
    NOW,
    REASON
  );
  assert.equal(plan.strikeCount, 3);
  assert.equal(plan.banned, true);
  assert.equal(plan.stage, STAGE.BANNED);
  assert.equal(plan.trustScore, 10);
  assert.equal(staffAlertReasonFor(plan.stage), "strike_ban");
  assert.match(plan.notice, /access has been removed/);
});

test("a repeat inside the cooldown is not counted", () => {
  const plan = planStrike(
    { banStrikes: 1, lastStrikeAtMs: NOW - 5_000 },
    NOW,
    REASON
  );
  assert.equal(plan.counted, false);
  assert.equal(plan.skipped, "cooldown");
  assert.equal(plan.strikeCount, 1);
});

test("a banned member gains no more strikes", () => {
  const plan = planStrike({ banStrikes: 3, banned: true }, NOW, REASON);
  assert.equal(plan.counted, false);
  assert.equal(plan.skipped, "already_banned");
  assert.equal(plan.banned, true);
});

test("strike penalty keeps earned help but never drops below the floor", () => {
  assert.equal(trustScoreFor(0, 0, 0), 0);
  assert.equal(trustScoreFor(0, 0, 9), 10);
  assert.equal(trustScoreFor(500, 500, 1), 61.5);
  const struck = applyStrikePenalty({ helpfulCount: 0, aiVerifiedCount: 0 }, 2);
  assert.equal(struck.trustScore, 10);
  const helped = applyDelta(struck, { delta: 1, peerHelpful: true });
  assert.equal(helped.strikes, 2);
  assert.equal(helped.trustScore, 10);
});
