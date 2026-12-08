/**
 * AI allowance metering (docs/design/pricing-and-billing.md).
 *
 * Why: every Vertex call costs money. Free members get a small one-time pool of
 * starter credits; Plus gets a monthly allowance. The decisions here are pure so
 * they can be unit-tested; the Firestore transactions below only apply them.
 *
 * Source of truth for plan tier is `users/{uid}.planTier` (+ optional
 * `planExpiresAt` for prepaid passes). Both are Functions-owned (firestore.rules).
 */
const { Timestamp, FieldValue } = require("firebase-admin/firestore");
const { createHash } = require("crypto");
const { PLUS_FOR_ALL_UNTIL_PAYMENTS } = require("./featureFlags");

const AI_QUOTA = Object.freeze({
  starterCredits: 10,
  plusMonthlyMessages: 150,
  // Why: live Google Search grounding costs about 7x a normal turn.
  plusMonthlyGrounded: 10,
  onboardingMaxMessageChars: 600,
  // Why: legitimate registration (names, email, OTP retries) stays well below this.
  onboardingSessionTurns: 30,
  // Why: mobile carriers share IPs across many people, so this is generous.
  onboardingIpTurnsPerDay: 300,
  // Why: Free members get a short taste of the Journey companion (Stage 1 only).
  // Plus has no per-task cap; it is limited by the monthly allowance instead.
  journeyStage1CompanionTurnsPerTask: 3,
  // Why: the setup assistant helps members finish their profile and never
  // spends starter credits, so it is bounded per day to stop it being used as
  // free general chat. 40 covers a full profile (~12 fields) with retries.
  setupTurnsPerDay: 40,
  setupMaxMessageChars: 600,
});

const QUOTA_REASON = Object.freeze({
  starterExhausted: "starter_exhausted",
  monthlyExhausted: "monthly_exhausted",
  onboardingTooLong: "onboarding_message_too_long",
  onboardingSessionCap: "onboarding_session_cap",
  onboardingIpCap: "onboarding_ip_cap",
  journeyPlusRequired: "journey_plus_required",
  journeyStage1TurnCap: "journey_stage1_turn_cap",
  setupTooLong: "setup_message_too_long",
  setupDailyCap: "setup_daily_cap",
});

// Why: Stage 1 task ids are catalogue ids prefixed `s1-` (journey_catalog.dart).
// The id is client-sent, but a forged id can only spend the 10 lifetime starter
// credits Free already allows, so the prefix check is a sufficient bound here.
const STAGE1_TASK_ID = /^s1-[a-z0-9-]{1,80}$/i;

function monthKeyFor(date) {
  const y = date.getUTCFullYear();
  const m = String(date.getUTCMonth() + 1).padStart(2, "0");
  return `${y}-${m}`;
}

function dayKeyFor(date) {
  return date.toISOString().slice(0, 10);
}

function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value.toDate === "function") return value.toDate();
  return null;
}

/** Plus only counts while a prepaid pass (if any) has not expired. */
function effectiveTier(userData, now) {
  const user = userData || {};
  if (String(user.planTier || "free") !== "plus") return "free";
  const expires = toDate(user.planExpiresAt);
  const passExpired = expires !== null && expires.getTime() <= now.getTime();
  return passExpired ? "free" : "plus";
}

/** Staff / superAdmin dual-hat — Plus without IAP (ops accounts only). */
function rolesGrantPlus(userData) {
  const roles = Array.isArray(userData?.roles)
    ? userData.roles.map(String)
    : [];
  return roles.includes("staff") || roles.includes("superAdmin");
}

/**
 * Tier used for every allowance decision. Stored plan is still read by
 * effectiveTier; this only widens access while payments are not live, and
 * for gudgide team roles (staff / superAdmin) who are subscription-exempt.
 */
function planAccessTier(
  userData,
  now,
  { plusForAll = PLUS_FOR_ALL_UNTIL_PAYMENTS } = {}
) {
  if (plusForAll || rolesGrantPlus(userData)) return "plus";
  return effectiveTier(userData, now);
}

function normalizeUsage(raw, now) {
  const usage = raw || {};
  const starter = Number.isFinite(usage.starterCreditsRemaining)
    ? Math.max(0, usage.starterCreditsRemaining)
    : AI_QUOTA.starterCredits;
  const sameMonth = usage.monthKey === monthKeyFor(now);
  return {
    starterCreditsRemaining: starter,
    monthKey: monthKeyFor(now),
    monthlyUsed: sameMonth ? Math.max(0, Number(usage.monthlyUsed) || 0) : 0,
    groundedUsed: sameMonth ? Math.max(0, Number(usage.groundedUsed) || 0) : 0,
    // Lifetime (not monthly): the Free Stage 1 companion turn cap per task.
    companionTurnsByTask: normalizeTurnCounts(usage.companionTurnsByTask),
    // Daily counter for the setup assistant; resets when the UTC day changes.
    setupDayKey: dayKeyFor(now),
    setupTurnsToday:
      usage.setupDayKey === dayKeyFor(now)
        ? Math.max(0, Math.floor(Number(usage.setupTurnsToday) || 0))
        : 0,
  };
}

/** Keeps only well-formed Stage 1 task counters; drops anything else. */
function normalizeTurnCounts(raw) {
  const counts = {};
  if (!raw || typeof raw !== "object") return counts;
  for (const [taskId, turns] of Object.entries(raw)) {
    if (!STAGE1_TASK_ID.test(taskId)) continue;
    const n = Number(turns);
    if (Number.isFinite(n) && n > 0) counts[taskId] = Math.floor(n);
  }
  return counts;
}

function creditsLeftFor(tier, usage) {
  return tier === "plus"
    ? Math.max(0, AI_QUOTA.plusMonthlyMessages - usage.monthlyUsed)
    : usage.starterCreditsRemaining;
}

/**
 * Decide whether one AI turn is allowed and what usage looks like afterwards.
 * `allowGrounding` is capacity only; callers record it via recordGroundedUse
 * when a live Search call is actually made.
 */
function decideAiQuota({ tier, usage, cost = 1 }) {
  const left = creditsLeftFor(tier, usage);
  if (left < cost) {
    return {
      allowed: false,
      reason:
        tier === "plus"
          ? QUOTA_REASON.monthlyExhausted
          : QUOTA_REASON.starterExhausted,
      allowGrounding: false,
      next: usage,
      creditsLeft: left,
    };
  }
  const next =
    tier === "plus"
      ? { ...usage, monthlyUsed: usage.monthlyUsed + cost }
      : {
          ...usage,
          starterCreditsRemaining: usage.starterCreditsRemaining - cost,
        };
  return {
    allowed: true,
    reason: null,
    allowGrounding:
      tier === "plus" && usage.groundedUsed < AI_QUOTA.plusMonthlyGrounded,
    next,
    creditsLeft: creditsLeftFor(tier, next),
  };
}

/**
 * Journey companion gate, applied before the credit check. Plus is never
 * gated here. Free members may use the companion on Stage 1 tasks only, and
 * only for a few turns per task. Missing or non-Stage-1 task ids fail closed.
 */
function decideJourneyGate({ tier, taskId, usage }) {
  if (tier === "plus") return { allowed: true, reason: null };
  if (!taskId || !STAGE1_TASK_ID.test(taskId)) {
    return { allowed: false, reason: QUOTA_REASON.journeyPlusRequired };
  }
  const turns = usage.companionTurnsByTask[taskId] || 0;
  if (turns >= AI_QUOTA.journeyStage1CompanionTurnsPerTask) {
    return { allowed: false, reason: QUOTA_REASON.journeyStage1TurnCap };
  }
  return { allowed: true, reason: null };
}

/** User-facing copy for a denied turn (also shown by the client as the AI bubble). */
function quotaMessage(reason) {
  switch (reason) {
    case QUOTA_REASON.journeyPlusRequired:
      return (
        "Stages 2 to 7 of the Journey are part of gudgide Plus. Your Stage 1 steps stay free."
      );
    case QUOTA_REASON.journeyStage1TurnCap:
      return (
        "You have used this step's free guide messages. Finish the step on your own, " +
        "or move on to the next one. gudgide Plus unlocks the rest of the Journey."
      );
    case QUOTA_REASON.starterExhausted:
      // Why: canned guide bubble (no Vertex). `[Plan](app:plan.home)` becomes
      // an underlined in-chat deep link in AiMessageText — not a banner.
      return (
        "Oops — looks like you've used up your starter AI messages 💬 " +
        "You can keep chatting with the community here. When you're ready for " +
        "more guide help (and Journey chat rooms), open [Plan](app:plan.home) " +
        "and check out gudgide Plus."
      );
    case QUOTA_REASON.monthlyExhausted:
      return (
        "Oops — you've hit this month's AI allowance 🗓️ It resets at the " +
        "start of next month. Open [Plan](app:plan.home) if you want to " +
        "review your membership."
      );
    case QUOTA_REASON.onboardingTooLong:
    case QUOTA_REASON.setupTooLong:
      return "That message is too long. Please keep it short.";
    case QUOTA_REASON.setupDailyCap:
      return (
        "You have reached today's limit for setup help. You can still finish " +
        "everything yourself on Profile, and setup help is back tomorrow."
      );
    default:
      return (
        "You have reached the limit for registration messages from this device " +
        "today. Please try again tomorrow, or contact support if you need help."
      );
  }
}

/**
 * Pure check for the signed-in setup assistant. It never touches starter or
 * monthly credits; it only enforces a per-day turn cap and a message length.
 */
function decideSetupTurn({ message, usage }) {
  if (String(message || "").length > AI_QUOTA.setupMaxMessageChars) {
    return { allowed: false, reason: QUOTA_REASON.setupTooLong, next: usage };
  }
  if (usage.setupTurnsToday >= AI_QUOTA.setupTurnsPerDay) {
    return { allowed: false, reason: QUOTA_REASON.setupDailyCap, next: usage };
  }
  return {
    allowed: true,
    reason: null,
    next: { ...usage, setupTurnsToday: usage.setupTurnsToday + 1 },
  };
}

/** Pure check for the unauthenticated onboarding surface. */
function decideOnboardingTurn({ message, sessionTurns, ipTurnsToday }) {
  if (String(message || "").length > AI_QUOTA.onboardingMaxMessageChars) {
    return { allowed: false, reason: QUOTA_REASON.onboardingTooLong };
  }
  if (sessionTurns >= AI_QUOTA.onboardingSessionTurns) {
    return { allowed: false, reason: QUOTA_REASON.onboardingSessionCap };
  }
  if (ipTurnsToday >= AI_QUOTA.onboardingIpTurnsPerDay) {
    return { allowed: false, reason: QUOTA_REASON.onboardingIpCap };
  }
  return { allowed: true, reason: null };
}

function hashKey(value) {
  return createHash("sha256").update(String(value)).digest("hex").slice(0, 40);
}

function usageRef(db, uid) {
  return db.collection("users").doc(uid).collection("usage").doc("ai");
}

/**
 * Consume `cost` credits for a signed-in member. Returns the decision plus the
 * tier it was made under. Never throws on denial.
 */
/**
 * `journey` is set only on the Journey surface: `{ taskId }` (taskId may be
 * null when the client sent none). The Journey gate and the credit spend share
 * one transaction, so a denied turn costs nothing.
 */
async function consumeAiAllowance(
  db,
  uid,
  { cost = 1, now = new Date(), journey } = {}
) {
  const userRef = db.collection("users").doc(uid);
  const ref = usageRef(db, uid);
  return db.runTransaction(async (tx) => {
    const [userSnap, usageSnap] = await Promise.all([tx.get(userRef), tx.get(ref)]);
    const tier = planAccessTier(userSnap.exists ? userSnap.data() : {}, now);
    const usage = normalizeUsage(usageSnap.exists ? usageSnap.data() : null, now);
    if (journey) {
      const gate = decideJourneyGate({ tier, taskId: journey.taskId, usage });
      if (!gate.allowed) {
        return {
          allowed: false,
          reason: gate.reason,
          allowGrounding: false,
          next: usage,
          creditsLeft: creditsLeftFor(tier, usage),
          tier,
        };
      }
    }
    const decision = decideAiQuota({ tier, usage, cost });
    if (!decision.allowed) return { ...decision, tier };
    // Why: Free Stage 1 turns are counted per task. Refunds on a failed Vertex
    // call return the credit only, so a failed turn still uses its step turn.
    const next =
      journey && tier === "free"
        ? {
            ...decision.next,
            companionTurnsByTask: {
              ...usage.companionTurnsByTask,
              [journey.taskId]:
                (usage.companionTurnsByTask[journey.taskId] || 0) + 1,
            },
          }
        : decision.next;
    tx.set(
      ref,
      {
        ...next,
        creditsLeft: decision.creditsLeft,
        tier,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    return { ...decision, next, tier };
  });
}

/**
 * Count one setup-assistant turn for a signed-in member. Credits are never
 * touched. Never throws on denial.
 */
async function consumeSetupTurn(db, uid, { message, now = new Date() } = {}) {
  const ref = usageRef(db, uid);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const usage = normalizeUsage(snap.exists ? snap.data() : null, now);
    const decision = decideSetupTurn({ message, usage });
    if (decision.allowed) {
      tx.set(
        ref,
        { ...decision.next, updatedAt: FieldValue.serverTimestamp() },
        { merge: true }
      );
    }
    return decision;
  });
}

/** Give the setup turn back when generation failed after a successful consume. */
async function refundSetupTurn(db, uid, { now = new Date() } = {}) {
  const ref = usageRef(db, uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists) return;
    const usage = normalizeUsage(snap.data(), now);
    tx.set(
      ref,
      {
        ...usage,
        setupTurnsToday: Math.max(0, usage.setupTurnsToday - 1),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  });
}

/** Read-only allowance check for cheap background calls that do not consume credits. */
async function peekAiAllowance(db, uid, { cost = 1, now = new Date() } = {}) {
  const [userSnap, usageSnap] = await Promise.all([
    db.collection("users").doc(uid).get(),
    usageRef(db, uid).get(),
  ]);
  const tier = planAccessTier(userSnap.exists ? userSnap.data() : {}, now);
  const usage = normalizeUsage(usageSnap.exists ? usageSnap.data() : null, now);
  return creditsLeftFor(tier, usage) >= cost;
}

/** Give credits back when generation failed after a successful consume. */
async function refundAiAllowance(db, uid, { cost = 1, now = new Date() } = {}) {
  const userRef = db.collection("users").doc(uid);
  const ref = usageRef(db, uid);
  await db.runTransaction(async (tx) => {
    const [userSnap, usageSnap] = await Promise.all([tx.get(userRef), tx.get(ref)]);
    if (!usageSnap.exists) return;
    const tier = planAccessTier(userSnap.exists ? userSnap.data() : {}, now);
    const usage = normalizeUsage(usageSnap.data(), now);
    const next =
      tier === "plus"
        ? { ...usage, monthlyUsed: Math.max(0, usage.monthlyUsed - cost) }
        : {
            ...usage,
            starterCreditsRemaining: Math.min(
              AI_QUOTA.starterCredits,
              usage.starterCreditsRemaining + cost
            ),
          };
    tx.set(
      ref,
      {
        ...next,
        creditsLeft: creditsLeftFor(tier, next),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  });
}

async function recordGroundedUse(db, uid, { now = new Date() } = {}) {
  const ref = usageRef(db, uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const usage = normalizeUsage(snap.exists ? snap.data() : null, now);
    tx.set(
      ref,
      { ...usage, groundedUsed: usage.groundedUsed + 1 },
      { merge: true }
    );
  });
}

/** Best-effort client address; behind Cloud Run the first x-forwarded-for hop wins. */
function clientIpFrom(rawRequest) {
  const forwarded = String(rawRequest?.headers?.["x-forwarded-for"] || "")
    .split(",")[0]
    .trim();
  return forwarded || String(rawRequest?.ip || "unknown");
}

/**
 * Count one onboarding turn against the per-session and per-IP caps. Only hashes
 * are stored. `expireAt` is for a Firestore TTL policy on both collections.
 */
async function consumeOnboardingTurn(
  db,
  { message, sessionId, rawRequest, now = new Date() }
) {
  const ipRef = db
    .collection("onboardingThrottle")
    .doc(`${dayKeyFor(now)}_${hashKey(clientIpFrom(rawRequest))}`);
  const sessionRef = db
    .collection("onboardingSessions")
    .doc(hashKey(sessionId || clientIpFrom(rawRequest)));
  const expireAt = Timestamp.fromMillis(now.getTime() + 2 * 24 * 60 * 60 * 1000);
  return db.runTransaction(async (tx) => {
    const [ipSnap, sessionSnap] = await Promise.all([tx.get(ipRef), tx.get(sessionRef)]);
    const ipTurnsToday = ipSnap.exists ? Number(ipSnap.data().count) || 0 : 0;
    const sessionTurns = sessionSnap.exists
      ? Number(sessionSnap.data().count) || 0
      : 0;
    const decision = decideOnboardingTurn({ message, sessionTurns, ipTurnsToday });
    if (decision.allowed) {
      tx.set(ipRef, { count: ipTurnsToday + 1, expireAt }, { merge: true });
      tx.set(sessionRef, { count: sessionTurns + 1, expireAt }, { merge: true });
    }
    return decision;
  });
}

module.exports = {
  AI_QUOTA,
  QUOTA_REASON,
  consumeAiAllowance,
  consumeOnboardingTurn,
  consumeSetupTurn,
  creditsLeftFor,
  decideAiQuota,
  decideJourneyGate,
  decideOnboardingTurn,
  decideSetupTurn,
  effectiveTier,
  monthKeyFor,
  normalizeUsage,
  peekAiAllowance,
  planAccessTier,
  rolesGrantPlus,
  quotaMessage,
  recordGroundedUse,
  refundAiAllowance,
  refundSetupTurn,
};
