const test = require("node:test");
const assert = require("node:assert/strict");
const {
  AI_QUOTA,
  QUOTA_REASON,
  creditsLeftFor,
  decideAiQuota,
  decideOnboardingTurn,
  decideSetupTurn,
  effectiveTier,
  normalizeUsage,
  planAccessTier,
  quotaMessage,
} = require("../lib/aiQuota");
const { PLUS_FOR_ALL_UNTIL_PAYMENTS } = require("../lib/featureFlags");

const NOW = new Date("2026-11-19T10:00:00Z");

test("new member starts with the starter credits", () => {
  const usage = normalizeUsage(null, NOW);
  assert.equal(usage.starterCreditsRemaining, AI_QUOTA.starterCredits);
  assert.equal(creditsLeftFor("free", usage), 10);
});

test("free member spends one starter credit per turn and never gets grounding", () => {
  const usage = normalizeUsage(null, NOW);
  const d = decideAiQuota({ tier: "free", usage });
  assert.equal(d.allowed, true);
  assert.equal(d.allowGrounding, false);
  assert.equal(d.creditsLeft, 9);
  assert.equal(d.next.starterCreditsRemaining, 9);
});

test("free member is denied once starter credits are gone, with no refill", () => {
  const usage = { ...normalizeUsage(null, NOW), starterCreditsRemaining: 0 };
  const d = decideAiQuota({ tier: "free", usage });
  assert.equal(d.allowed, false);
  assert.equal(d.reason, QUOTA_REASON.starterExhausted);
  // A new month must not refill the free pool.
  const later = normalizeUsage(
    { starterCreditsRemaining: 0, monthKey: "2026-10" },
    NOW
  );
  assert.equal(later.starterCreditsRemaining, 0);
});

test("Plus uses the monthly allowance and resets in a new month", () => {
  const usage = normalizeUsage(
    { monthKey: "2026-11", monthlyUsed: AI_QUOTA.plusMonthlyMessages - 1 },
    NOW
  );
  const last = decideAiQuota({ tier: "plus", usage });
  assert.equal(last.allowed, true);
  assert.equal(last.creditsLeft, 0);
  const over = decideAiQuota({ tier: "plus", usage: last.next });
  assert.equal(over.allowed, false);
  assert.equal(over.reason, QUOTA_REASON.monthlyExhausted);

  const nextMonth = normalizeUsage(
    { monthKey: "2026-11", monthlyUsed: 150, groundedUsed: 10 },
    new Date("2026-12-01T00:00:01Z")
  );
  assert.equal(nextMonth.monthlyUsed, 0);
  assert.equal(nextMonth.groundedUsed, 0);
});

test("Plus grounding is capped per month", () => {
  const open = decideAiQuota({
    tier: "plus",
    usage: normalizeUsage({ monthKey: "2026-11", groundedUsed: 9 }, NOW),
  });
  assert.equal(open.allowGrounding, true);
  const capped = decideAiQuota({
    tier: "plus",
    usage: normalizeUsage(
      { monthKey: "2026-11", groundedUsed: AI_QUOTA.plusMonthlyGrounded },
      NOW
    ),
  });
  assert.equal(capped.allowed, true);
  assert.equal(capped.allowGrounding, false);
});

test("an expired prepaid pass falls back to the free tier", () => {
  const live = { planTier: "plus", planExpiresAt: new Date("2026-12-01T00:00:00Z") };
  const expired = { planTier: "plus", planExpiresAt: new Date("2026-11-01T00:00:00Z") };
  assert.equal(effectiveTier(live, NOW), "plus");
  assert.equal(effectiveTier(expired, NOW), "free");
  assert.equal(effectiveTier({ planTier: "plus" }, NOW), "plus");
  assert.equal(effectiveTier({}, NOW), "free");
  assert.equal(effectiveTier(null, NOW), "free");
});

test("planAccessTier gives every member Plus while payments are not live", () => {
  const freeUser = { planTier: "free" };
  assert.equal(planAccessTier(freeUser, NOW, { plusForAll: true }), "plus");
  assert.equal(planAccessTier(null, NOW, { plusForAll: true }), "plus");
});

test("planAccessTier follows the stored plan when the switch is off", () => {
  const expired = { planTier: "plus", planExpiresAt: new Date("2026-11-01T00:00:00Z") };
  assert.equal(planAccessTier({ planTier: "free" }, NOW, { plusForAll: false }), "free");
  assert.equal(planAccessTier(expired, NOW, { plusForAll: false }), "free");
});

test("planAccessTier gifts Plus to staff and superAdmin without IAP", () => {
  assert.equal(
    planAccessTier(
      { planTier: "free", roles: ["staff"] },
      NOW,
      { plusForAll: false },
    ),
    "plus",
  );
  assert.equal(
    planAccessTier(
      { planTier: "free", roles: ["superAdmin"] },
      NOW,
      { plusForAll: false },
    ),
    "plus",
  );
  assert.equal(
    planAccessTier(
      { planTier: "free", roles: ["partner"] },
      NOW,
      { plusForAll: false },
    ),
    "free",
  );
});

test("planAccessTier defaults to the shared switch", () => {
  const expected = PLUS_FOR_ALL_UNTIL_PAYMENTS ? "plus" : "free";
  assert.equal(planAccessTier({ planTier: "free" }, NOW), expected);
});

test("onboarding caps message length, session turns and per-IP turns", () => {
  const ok = decideOnboardingTurn({ message: "Ada", sessionTurns: 0, ipTurnsToday: 0 });
  assert.equal(ok.allowed, true);

  const tooLong = decideOnboardingTurn({
    message: "x".repeat(AI_QUOTA.onboardingMaxMessageChars + 1),
    sessionTurns: 0,
    ipTurnsToday: 0,
  });
  assert.equal(tooLong.reason, QUOTA_REASON.onboardingTooLong);

  const session = decideOnboardingTurn({
    message: "hi",
    sessionTurns: AI_QUOTA.onboardingSessionTurns,
    ipTurnsToday: 0,
  });
  assert.equal(session.reason, QUOTA_REASON.onboardingSessionCap);

  const ip = decideOnboardingTurn({
    message: "hi",
    sessionTurns: 0,
    ipTurnsToday: AI_QUOTA.onboardingIpTurnsPerDay,
  });
  assert.equal(ip.reason, QUOTA_REASON.onboardingIpCap);
});

test("setup turns never spend starter or monthly credits", () => {
  const usage = normalizeUsage(null, NOW);
  const d = decideSetupTurn({ message: "my number is +2348012345678", usage });
  assert.equal(d.allowed, true);
  assert.equal(d.next.setupTurnsToday, 1);
  assert.equal(d.next.starterCreditsRemaining, AI_QUOTA.starterCredits);
  assert.equal(d.next.monthlyUsed, 0);
});

test("setup turns are capped per day and reset on a new UTC day", () => {
  const full = normalizeUsage(
    { setupDayKey: "2026-11-19", setupTurnsToday: AI_QUOTA.setupTurnsPerDay },
    NOW
  );
  const denied = decideSetupTurn({ message: "hi", usage: full });
  assert.equal(denied.allowed, false);
  assert.equal(denied.reason, QUOTA_REASON.setupDailyCap);

  const tomorrow = normalizeUsage(full, new Date("2026-11-20T00:00:01Z"));
  assert.equal(tomorrow.setupTurnsToday, 0);
  assert.equal(decideSetupTurn({ message: "hi", usage: tomorrow }).allowed, true);
});

test("setup turns reject over-long messages", () => {
  const usage = normalizeUsage(null, NOW);
  const d = decideSetupTurn({
    message: "x".repeat(AI_QUOTA.setupMaxMessageChars + 1),
    usage,
  });
  assert.equal(d.reason, QUOTA_REASON.setupTooLong);
});

test("quota messages never promise advisors or bookings", () => {
  for (const reason of Object.values(QUOTA_REASON)) {
    assert.doesNotMatch(quotaMessage(reason), /advis|book/i);
  }
});
