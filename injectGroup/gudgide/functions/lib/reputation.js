/**
 * Server-side reputation deltas — mirrors Flutter reputation_scoring.dart.
 * Why: clients must never write users/{uid}.reputation; Functions own the ledger.
 */

const SILVER = 50;
const GOLD = 250;
const SOVEREIGN = 1000;

const TRUST_HELPFUL_EVIDENCE = 5;
const TRUST_AI_EVIDENCE = 2;
const TRUST_SCORE_CAP = 99;

function tierForPoints(points) {
  if (points >= SOVEREIGN) return "sovereign";
  if (points >= GOLD) return "gold";
  if (points >= SILVER) return "silver";
  return "member";
}

function levelForPoints(points) {
  if (points <= 0) return 1;
  return 1 + Math.floor(points / 25);
}

// Why: only moderation strikes lower Trust Score; peer votes / AI audits never do.
// Keep in sync with lib/services/strike_policy.dart.
const TRUST_PENALTY_PER_STRIKE = 10;
const TRUST_SCORE_FLOOR = 10;

function peerTrustPoints(helpfulCount) {
  const n = Number(helpfulCount) || 0;
  if (n <= 0) return 0;
  let total = 0;
  for (let i = 1; i <= n; i++) {
    if (i <= 10) total += 0.3;
    else if (i <= 50) total += 0.15;
    else total += 0.05;
  }
  return total;
}

function trustEvidenceReady(helpfulCount, aiVerifiedCount) {
  return (
    (Number(helpfulCount) || 0) >= TRUST_HELPFUL_EVIDENCE ||
    (Number(aiVerifiedCount) || 0) >= TRUST_AI_EVIDENCE
  );
}

function trustScoreFor(helpfulCount, aiVerifiedCount, strikes = 0) {
  const peer = peerTrustPoints(helpfulCount);
  const ai = Math.min(40, Math.max(0, (Number(aiVerifiedCount) || 0) * 2));
  let earned = Math.min(TRUST_SCORE_CAP, Math.max(0, peer + ai));
  if (strikes <= 0) return Number(earned.toFixed(1));
  const struck = earned - strikes * TRUST_PENALTY_PER_STRIKE;
  return Number(Math.max(TRUST_SCORE_FLOOR, struck).toFixed(1));
}

function formatTrustDisplay(trustScore, helpfulCount, aiVerifiedCount) {
  if (!trustEvidenceReady(helpfulCount, aiVerifiedCount)) return "Building";
  const n = Number(trustScore) || 0;
  if (Number.isInteger(n) || Math.abs(n - Math.round(n)) < 1e-9) {
    return String(Math.round(n));
  }
  return n.toFixed(1);
}

function emptySnapshot() {
  return {
    points: 0,
    trustScore: 0,
    tier: "member",
    helpfulCount: 0,
    aiVerifiedCount: 0,
    aiAuditedCount: 0,
    helpedMembersEstimate: 0,
    hoursSavedEstimate: 0,
    level: 1,
    strikes: 0,
  };
}

function applyDelta(current, { delta = 0, peerHelpful = false, aiAccurate = false, aiAudited = false } = {}) {
  const base = current && typeof current === "object" ? current : emptySnapshot();
  const safeDelta = delta < 0 ? 0 : delta;
  const points = (Number(base.points) || 0) + safeDelta;
  const helpfulCount = (Number(base.helpfulCount) || 0) + (peerHelpful ? 1 : 0);
  const aiVerifiedCount = (Number(base.aiVerifiedCount) || 0) + (aiAccurate ? 1 : 0);
  const aiAuditedCount = (Number(base.aiAuditedCount) || 0) + (aiAudited ? 1 : 0);
  const helpedMembersEstimate =
    (Number(base.helpedMembersEstimate) || 0) + (peerHelpful || aiAccurate ? 1 : 0);
  const hoursSavedEstimate = Math.round((helpedMembersEstimate * 20) / 60);
  return {
    ...base,
    points,
    helpfulCount,
    aiVerifiedCount,
    aiAuditedCount,
    helpedMembersEstimate,
    hoursSavedEstimate,
    tier: tierForPoints(points),
    level: levelForPoints(points),
    trustScore: trustScoreFor(helpfulCount, aiVerifiedCount, Number(base.strikes) || 0),
    updatedAt: new Date().toISOString(),
  };
}

/** Record the member's strike total and re-derive Trust Score from it. */
function applyStrikePenalty(current, strikes) {
  const base = current && typeof current === "object" ? current : emptySnapshot();
  const count = Math.max(0, Number(strikes) || 0);
  return {
    ...base,
    strikes: count,
    trustScore: trustScoreFor(
      Number(base.helpfulCount) || 0,
      Number(base.aiVerifiedCount) || 0,
      count
    ),
    updatedAt: new Date().toISOString(),
  };
}

module.exports = {
  SILVER,
  GOLD,
  SOVEREIGN,
  tierForPoints,
  emptySnapshot,
  applyDelta,
  applyStrikePenalty,
  trustScoreFor,
  trustEvidenceReady,
  formatTrustDisplay,
  TRUST_PENALTY_PER_STRIKE,
  TRUST_SCORE_FLOOR,
  TRUST_SCORE_CAP,
  TRUST_HELPFUL_EVIDENCE,
  TRUST_AI_EVIDENCE,
  PEER_POINTS: 1,
  AI_ACCURATE_POINTS: 5,
  AI_CONFLICT_POINTS: 0,
};
