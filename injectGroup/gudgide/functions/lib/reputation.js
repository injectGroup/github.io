/**
 * Server-side reputation deltas — mirrors Flutter reputation_scoring.dart.
 * Why: clients must never write users/{uid}.reputation; Functions own the ledger.
 */

const SILVER = 50;
const GOLD = 250;
const SOVEREIGN = 1000;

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

function trustScoreFor(helpfulCount, aiVerifiedCount) {
  const raw = 50 + helpfulCount * 0.35 + aiVerifiedCount * 1.2;
  return Math.min(99.5, Math.max(50, Number(raw.toFixed(1))));
}

function emptySnapshot() {
  return {
    points: 0,
    trustScore: 50,
    tier: "member",
    helpfulCount: 0,
    aiVerifiedCount: 0,
    aiAuditedCount: 0,
    helpedMembersEstimate: 0,
    hoursSavedEstimate: 0,
    level: 1,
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
    trustScore: trustScoreFor(helpfulCount, aiVerifiedCount),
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
  PEER_POINTS: 1,
  AI_ACCURATE_POINTS: 5,
  AI_CONFLICT_POINTS: 0,
};
