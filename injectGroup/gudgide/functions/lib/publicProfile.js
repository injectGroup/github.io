/**
 * Public member profile — the only slice of a member other members may read.
 *
 * Why: `users/{uid}` holds identity PII (legal name, contacts, ID numbers) and is
 * owner/staff-only. Other members' cards read `publicProfiles/{uid}` instead, a
 * server-written projection with an explicit allowlist. Design and field table:
 * docs/design/public-profile.md. Keep the Flutter reader
 * (lib/core/public_profile.dart) in step with the shape built here.
 */

const { isDeepStrictEqual } = require("node:util");

const TIERS = ["member", "silver", "gold", "sovereign"];
// Why: Badges of honour are a public collection (stage + lifetime + reputation),
// not a 3-slot pin shelf. Field name stays `pinnedBadgeIds` for older clients.
const MAX_PINNED_BADGES = 24;
const MAX_NAME_LENGTH = 80;
const MAX_BADGE_ID_LENGTH = 60;
const IDENTITY_COMPLETE = 100;
// Why: both mean the member asked to leave; their card must disappear at once,
// not at the end of the 30-day grace period.
const HIDDEN_ACCOUNT_STATUSES = ["scheduled_for_deletion", "anonymized"];

function wholeNumber(value) {
  const n = Number(value);
  return Number.isFinite(n) && n > 0 ? Math.floor(n) : 0;
}

function trustScore(value) {
  const n = Number(value);
  if (!Number.isFinite(n)) return 0;
  return Number(Math.min(99, Math.max(0, n)).toFixed(1));
}

function cleanString(value, maxLength) {
  return typeof value === "string" ? value.trim().slice(0, maxLength) : "";
}

function pinnedBadgeIds(raw) {
  if (!Array.isArray(raw)) return [];
  const out = [];
  for (const entry of raw) {
    const id = cleanString(entry, MAX_BADGE_ID_LENGTH);
    if (id && !out.includes(id)) out.push(id);
    if (out.length === MAX_PINNED_BADGES) break;
  }
  return out;
}

/** True when this member may have a public card. */
function isPubliclyListable(user) {
  if (!user || typeof user !== "object") return false;
  if (user.banned === true) return false;
  if (HIDDEN_ACCOUNT_STATUSES.includes(user.accountStatus)) return false;
  // Why: same bar as reading chat rooms (firestore.rules) — a card is only
  // reachable from a message, and only verified members have messages.
  return Number(user.identityLevel) === IDENTITY_COMPLETE;
}

/**
 * Allowlisted projection of a `users/{uid}` document, or null when the member
 * must not have a public card. Fields are added here deliberately, one at a
 * time — never spread the user document.
 */
function buildPublicProfile(user) {
  if (!isPubliclyListable(user)) return null;
  const rep = user.reputation && typeof user.reputation === "object" ? user.reputation : {};
  const pinned = pinnedBadgeIds(user.pinnedBadgeIds);
  const aiAudited = wholeNumber(rep.aiAuditedCount);
  const aiVerified = Math.min(wholeNumber(rep.aiVerifiedCount), aiAudited);
  const photo = cleanString(user.profilePhotoUrl, 2048);
  const topBadgeId = pinned[0] || cleanString(rep.topBadgeId, MAX_BADGE_ID_LENGTH);

  const profile = {
    // Why: never fall back to the email prefix — it would leak the address.
    displayName: cleanString(user.fullLegalName, MAX_NAME_LENGTH) || "Member",
    photoUrl: /^https?:\/\//i.test(photo) ? photo : "",
    level: Math.max(1, wholeNumber(rep.level)),
    tier: TIERS.includes(rep.tier) ? rep.tier : "member",
    trustScore: trustScore(rep.trustScore),
    points: wholeNumber(rep.points),
    helpfulCount: wholeNumber(rep.helpfulCount),
    helpedMembersEstimate: wholeNumber(rep.helpedMembersEstimate),
    hoursSavedEstimate: wholeNumber(rep.hoursSavedEstimate),
    aiAuditedCount: aiAudited,
    aiAccuracyPercent: aiAudited > 0 ? Math.round((aiVerified / aiAudited) * 100) : 0,
    pinnedBadgeIds: pinned,
  };
  if (topBadgeId) profile.topBadgeId = topBadgeId;
  return profile;
}

/**
 * Chat nametag (AuthorNametag in lib/services/community_chat_service.dart)
 * built from server data. Same allowlist as the public profile, so a message
 * can never claim more than the member's card does.
 *
 * A member with no listable profile (banned, leaving, unverified) gets a bare
 * `Member` tag: no level, tier or trust claim, and no name to impersonate with.
 */
function nametagFromUser(user) {
  const profile = buildPublicProfile(user);
  if (!profile) return { displayName: "Member", photoUrl: "" };
  const tag = {
    displayName: profile.displayName,
    photoUrl: profile.photoUrl,
    level: profile.level,
    tier: profile.tier,
    trustScore: profile.trustScore,
  };
  if (profile.topBadgeId) tag.topBadge = profile.topBadgeId;
  return tag;
}

/**
 * What the `users/{uid}` trigger should do with `publicProfiles/{uid}`.
 * `skip` keeps the trigger from rewriting the doc on every unrelated profile
 * save (a user doc is written often; the public projection rarely changes).
 */
function planPublicProfileSync(beforeUser, afterUser) {
  const before = buildPublicProfile(beforeUser);
  const after = buildPublicProfile(afterUser);
  if (isDeepStrictEqual(before, after)) return { action: "skip" };
  if (after === null) return { action: "delete" };
  return { action: "set", data: after };
}

module.exports = {
  MAX_PINNED_BADGES,
  isPubliclyListable,
  buildPublicProfile,
  nametagFromUser,
  planPublicProfileSync,
};
