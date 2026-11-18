/**
 * Three-strike community moderation — server-authoritative.
 * Why: strikes must survive app restarts and cannot be cleared by the client.
 * Numbers mirror lib/services/strike_policy.dart. Process: docs/design/moderation-strikes.md.
 */

const { FieldValue } = require("firebase-admin/firestore");
const { applyStrikePenalty, TRUST_PENALTY_PER_STRIKE } = require("./reputation");
const { SUPPORT_EMAIL } = require("./brandedEmail");

const MAX_STRIKES = 3;

// Why: a double-tap or instant retry of the same message must not burn two
// strikes before the member has read the first warning.
const STRIKE_COOLDOWN_MS = 30 * 1000;

const STAGE = Object.freeze({
  WARNING: "warning",
  FINAL_WARNING: "final_warning",
  BANNED: "banned",
});

const REASON_COPY = {
  contact_exfiltration:
    "Sharing contact details or moving conversations off-platform is not allowed.",
};

function stageForStrike(strikeCount) {
  if (strikeCount >= MAX_STRIKES) return STAGE.BANNED;
  if (strikeCount === MAX_STRIKES - 1) return STAGE.FINAL_WARNING;
  return STAGE.WARNING;
}

/** Plain-English message the member sees in chat and in their inbox. */
function noticeFor(strikeCount, reason) {
  const rule = REASON_COPY[reason] || "That breaks the community rules.";
  const stage = stageForStrike(strikeCount);
  if (stage === STAGE.BANNED) {
    return (
      `${rule} This is strike ${MAX_STRIKES} of ${MAX_STRIKES}, so your community chat access ` +
      `has been removed. Email ${SUPPORT_EMAIL} if you would like the team to review it.`
    );
  }
  const penalty = `Your Trust Score has dropped by ${TRUST_PENALTY_PER_STRIKE} points.`;
  if (stage === STAGE.FINAL_WARNING) {
    return (
      `${rule} Final warning — strike ${strikeCount} of ${MAX_STRIKES}. ${penalty} ` +
      "One more and your community chat access will be removed. Our team has been told."
    );
  }
  return `${rule} Warning — strike ${strikeCount} of ${MAX_STRIKES}. ${penalty}`;
}

/** Staff alert reason for strikes that need a human look (null at strike 1). */
function staffAlertReasonFor(stage) {
  if (stage === STAGE.BANNED) return "strike_ban";
  if (stage === STAGE.FINAL_WARNING) return "strike_final_warning";
  return null;
}

/**
 * Pure decision: what happens to this member for one more violation.
 * @param {{ banStrikes?: number, banned?: boolean, lastStrikeAtMs?: number|null,
 *           reputation?: object|null }} current
 * @param {number} nowMs
 * @param {string} reason
 */
function planStrike(current, nowMs, reason) {
  const priorStrikes = Math.max(0, Number(current?.banStrikes) || 0);
  const reputation = current?.reputation || null;
  const unchanged = (skipped) => ({
    counted: false,
    skipped,
    strikeCount: priorStrikes,
    banned: current?.banned === true || priorStrikes >= MAX_STRIKES,
    stage: stageForStrike(priorStrikes),
    trustScore: Number(reputation?.trustScore) || 50,
    notice: priorStrikes > 0 ? noticeFor(priorStrikes, reason) : "",
    reason,
  });

  if (current?.banned === true || priorStrikes >= MAX_STRIKES) {
    return unchanged("already_banned");
  }
  const last = Number(current?.lastStrikeAtMs) || 0;
  if (last > 0 && nowMs - last < STRIKE_COOLDOWN_MS) {
    return unchanged("cooldown");
  }

  const strikeCount = priorStrikes + 1;
  const stage = stageForStrike(strikeCount);
  const nextReputation = applyStrikePenalty(reputation, strikeCount);
  const trustBefore = Number(reputation?.trustScore) || 50;
  return {
    counted: true,
    skipped: null,
    strikeCount,
    banned: stage === STAGE.BANNED,
    stage,
    trustScore: nextReputation.trustScore,
    // Why: the floor can make the real drop smaller than the flat penalty.
    trustDelta: Number((nextReputation.trustScore - trustBefore).toFixed(1)),
    reputation: nextReputation,
    notice: noticeFor(strikeCount, reason),
    reason,
  };
}

/**
 * Record one strike for `uid` in a single transaction: user doc (count, ban,
 * trust), the staff-visible moderation flag, and the append-only ledger.
 * Notifications / emails are the caller's job (they must not roll this back).
 */
async function applyStrike(db, uid, { reason, roomId, text }) {
  const userRef = db.collection("users").doc(uid);
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(userRef);
    const data = snap.exists ? snap.data() || {} : {};
    const plan = planStrike(
      {
        banStrikes: data.banStrikes,
        banned: data.banned,
        lastStrikeAtMs: data.lastStrikeAt?.toMillis?.() ?? null,
        reputation: data.reputation,
      },
      Date.now(),
      reason
    );
    if (!plan.counted) return plan;

    const userUpdate = {
      banStrikes: plan.strikeCount,
      lastStrikeAt: FieldValue.serverTimestamp(),
      reputation: plan.reputation,
    };
    if (plan.banned) {
      userUpdate.banned = true;
      userUpdate.bannedAt = FieldValue.serverTimestamp();
      userUpdate.banReason = reason;
    }
    tx.set(userRef, userUpdate, { merge: true });

    tx.set(db.collection("moderationFlags").doc(), {
      userId: uid,
      roomId: roomId || "community",
      text: String(text || "").slice(0, 500),
      reason,
      createdAt: FieldValue.serverTimestamp(),
      status: "open",
      strikeNumber: plan.strikeCount,
      stage: plan.stage,
      needsStaffReview: plan.stage !== STAGE.WARNING,
    });

    tx.set(db.collection("reputationEvents").doc(), {
      uid,
      delta: 0,
      trustDelta: plan.trustDelta,
      reason: "moderation_strike",
      strikeNumber: plan.strikeCount,
      roomId: roomId || "community",
      createdAt: FieldValue.serverTimestamp(),
    });

    return plan;
  });
}

module.exports = {
  MAX_STRIKES,
  STRIKE_COOLDOWN_MS,
  STAGE,
  stageForStrike,
  noticeFor,
  staffAlertReasonFor,
  planStrike,
  applyStrike,
};
