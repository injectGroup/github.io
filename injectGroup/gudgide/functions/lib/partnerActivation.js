/**
 * What changes in the live app when a partner goes active, pauses or ends.
 * Why: the partners collection is private CRM data; members only ever see the
 * projections written here (a directory listing, allowed AI citation domains,
 * and the partner's own Tier 2 rules). Keeping the projections in one place
 * means pause/end can reliably take every one of them back down.
 *
 * Design: docs/design/partners.md
 */
const { FieldValue } = require("firebase-admin/firestore");
const { DEFAULT_ALLOWLIST_DOMAINS } = require("./corpus");

const ALLOWLIST_PATH = ["config", "aiAllowlist"];
const SUSPENDED_REASON = "partner_paused";

// Discover filters on these display categories, not on CRM categories.
const LISTING_CATEGORY = Object.freeze({
  immigration_adviser: "Legal",
  legal: "Legal",
  migrant_support: "Community",
  community_hub: "Community",
  government: "Legal",
  education: "Education",
  travel: "Travel",
  banking: "Money",
  tech: "Money",
  other: "Community",
});

function listingIdFor(partnerId) {
  return `partner_${partnerId}`;
}

/**
 * Public Discover listing for an active partner.
 * Corridor "BOTH" is listed under UK: Discover shows one corridor per listing.
 */
function buildListing(partnerId, partner, now = new Date()) {
  const profile = partner.publicProfile || {};
  return {
    name: partner.name,
    category: LISTING_CATEGORY[partner.category] || "Community",
    area: profile.area || "",
    hub: profile.hub || (partner.hubs || [])[0] || "",
    corridor: partner.corridor === "NG" ? "NG" : "UK",
    layer: "near_me",
    blurb: profile.blurb || "",
    partnerId,
    verificationStatus: "verified",
    verifiedAt: now,
    updatedAt: now,
  };
}

function lower(list) {
  return (Array.isArray(list) ? list : []).map((d) => String(d).toLowerCase());
}

function union(...lists) {
  return [...new Set(lists.flat())];
}

/**
 * Next config/aiAllowlist contents after one partner's domains change.
 * Why: the doc holds hand-added domains too, so only domains this code
 * contributed earlier (tracked per partner in `partnerDomains`) are rewritten,
 * and the defaults can never be dropped.
 *
 * @param {object|undefined} existing current doc data
 * @param {string} partnerId
 * @param {string[]} domains this partner's allowed domains (empty = remove)
 * @param {readonly string[]} [defaults]
 * @returns {{ domains: string[], partnerDomains: Record<string, string[]> }}
 */
function computeAllowlist(existing, partnerId, domains, defaults = DEFAULT_ALLOWLIST_DOMAINS) {
  const current = lower(existing?.domains);
  const previousMap =
    existing?.partnerDomains && typeof existing.partnerDomains === "object"
      ? existing.partnerDomains
      : {};
  const previouslyContributed = new Set(
    Object.values(previousMap).flatMap((v) => lower(v))
  );
  const nextMap = { ...previousMap };
  const next = lower(domains);
  if (next.length) nextMap[partnerId] = next;
  else delete nextMap[partnerId];

  const base = union(
    lower(defaults),
    current.filter((d) => !previouslyContributed.has(d))
  );
  return {
    domains: union(base, ...Object.values(nextMap).map(lower)),
    partnerDomains: nextMap,
  };
}

async function writeAllowlist(db, partnerId, domains) {
  const ref = db.collection(ALLOWLIST_PATH[0]).doc(ALLOWLIST_PATH[1]);
  const snap = await ref.get();
  const next = computeAllowlist(snap.exists ? snap.data() : undefined, partnerId, domains);
  await ref.set({ ...next, updatedAt: new Date() });
  return next;
}

async function partnerRuleDocs(db, partnerId) {
  const snap = await db.collection("verifiedRules").where("partnerId", "==", partnerId).get();
  return snap.docs;
}

/** Make the partner's public face live: listing, citation domains, rules. */
async function applyActivation(db, partnerId, partner) {
  const listingRef = db.collection("directoryListings").doc(listingIdFor(partnerId));
  if (partner.publicProfile?.enabled === true) {
    await listingRef.set(buildListing(partnerId, partner), { merge: true });
  } else {
    await listingRef.delete();
  }
  await writeAllowlist(db, partnerId, partner.aiAccess?.citeDomains || []);

  for (const doc of await partnerRuleDocs(db, partnerId)) {
    const rule = doc.data();
    if (rule.status === "suspended" && rule.suspendedReason === SUSPENDED_REASON) {
      await doc.ref.set(
        {
          status: "active",
          suspendedReason: FieldValue.delete(),
          suspendedAt: FieldValue.delete(),
          updatedAt: new Date(),
        },
        { merge: true }
      );
    }
  }
}

/**
 * Take everything down on pause or end.
 * Rules are suspended, not deleted, so history and resuming both stay possible;
 * only `active` rules ground answers, so `suspended` takes them out of chat.
 */
async function applyDeactivation(db, partnerId) {
  await db.collection("directoryListings").doc(listingIdFor(partnerId)).delete();
  await writeAllowlist(db, partnerId, []);

  for (const doc of await partnerRuleDocs(db, partnerId)) {
    if (doc.data().status !== "active") continue;
    await doc.ref.set(
      {
        status: "suspended",
        suspendedReason: SUSPENDED_REASON,
        suspendedAt: new Date(),
        updatedAt: new Date(),
      },
      { merge: true }
    );
  }
}

module.exports = {
  SUSPENDED_REASON,
  LISTING_CATEGORY,
  listingIdFor,
  buildListing,
  computeAllowlist,
  applyActivation,
  applyDeactivation,
};
