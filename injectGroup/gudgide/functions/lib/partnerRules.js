/**
 * Tier 2 partner verifiedRules upsert helpers.
 * Why: authorized partners push rates via API; AI prefers partner facts over scrapes.
 */
const {
  buildControlMetadata,
  archiveKnowledgeVersion,
  priceJumpRequiresHitl,
  contentHash,
  ISO_TIERS,
} = require("./documentControl");

function partnerDocId(partnerId, ruleKey) {
  const slug = (s) =>
    String(s || "")
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, "-")
      .replace(/^-+|-+$/g, "")
      .replace(/-+/g, "-");
  const safePartner = slug(partnerId).slice(0, 40);
  const safeKey = slug(ruleKey).slice(0, 60);
  return `partner_${safePartner}_${safeKey}`;
}

/**
 * Upsert a Tier 2 rule for a single partnerId.
 * @returns {{ ok: boolean, documentId: string, status: string, hitl?: boolean }}
 */
async function upsertPartnerRule(db, opts) {
  const partnerId = String(opts.partnerId || "").trim();
  const ruleKey = String(opts.ruleKey || "").trim();
  const value = opts.value;
  const summary = String(opts.summary || "").trim();
  const sourceUrl = String(opts.sourceUrl || "").trim();
  const numericValue =
    opts.numericValue != null ? Number(opts.numericValue) : Number(value);
  const changedBy = String(opts.changedBy || `partner:${partnerId}`);

  if (!partnerId || !ruleKey || (value == null && !summary)) {
    const err = new Error("partnerId, ruleKey, and value/summary required");
    err.code = "invalid-argument";
    throw err;
  }

  const documentId = partnerDocId(partnerId, ruleKey);
  const ref = db.collection("verifiedRules").doc(documentId);
  const snap = await ref.get();
  const prior = snap.exists ? { id: snap.id, ...snap.data() } : null;

  let status = "active";
  let hitl = false;
  if (
    prior &&
    Number.isFinite(Number(prior.numericValue)) &&
    Number.isFinite(numericValue) &&
    priceJumpRequiresHitl(
      prior.numericValue,
      numericValue,
      ISO_TIERS[2].priceJumpHitlPct
    )
  ) {
    status = "pending_review";
    hitl = true;
  }

  if (prior && prior.partnerId && prior.partnerId !== partnerId) {
    const err = new Error("partnerId mismatch on existing rule");
    err.code = "permission-denied";
    throw err;
  }

  if (prior) {
    await archiveKnowledgeVersion(db, {
      collection: "verifiedRules",
      documentId,
      prior,
      reason: hitl ? "partner_price_jump" : "partner_upsert",
      changedBy,
    });
  }

  const payload = {
    country: opts.country || "UK",
    topic: opts.topic || "partner",
    ruleKey,
    value: value != null ? String(value) : summary,
    summary: summary || String(value),
    sourceUrl,
    sourceDomain: opts.sourceDomain || "",
    partnerId,
    numericValue: Number.isFinite(numericValue) ? numericValue : null,
    tags: ["partner", "tier2", partnerId],
    isoTier: 2,
  };

  const control = buildControlMetadata(payload, {
    documentId,
    ownerId: `partner:${partnerId}`,
    approvedBy: hitl ? null : changedBy,
    versionNumber: prior ? Number(prior.versionNumber || 1) + 1 : 1,
    status,
    contentHash: contentHash(
      `${ruleKey}|${payload.value}|${numericValue || ""}`
    ),
    lastVerifiedAt: new Date(),
  });

  if (hitl) {
    control.approvedBy = prior?.approvedBy || "pending";
    control.status = "pending_review";
  }

  await ref.set(
    {
      ...payload,
      ...control,
      updatedAt: new Date(),
      fetchedAt: prior?.fetchedAt || new Date(),
    },
    { merge: true }
  );

  if (hitl) {
    const escRef = await db.collection("escalations").add({
      userId: changedBy,
      reason: "partner_price_jump",
      transcriptSnippet: `Partner ${partnerId} rule ${ruleKey} jumped >15%`,
      documentId,
      collection: "verifiedRules",
      status: "open",
      createdAt: new Date(),
    });
    // Why: price-jump HITL is staff work — must land in Admin Alerts, not only Knowledge queue.
    try {
      const { createAdminNotification } = require("./adminNotifications");
      await createAdminNotification(db, {
        type: "partner_price_jump",
        title: "Partner price jump needs review",
        body: `${partnerId} · ${ruleKey} jumped >15%`,
        deepLink: "admin.knowledge.reviews",
        sourceId: `partner_hitl_${escRef.id}`,
      });
    } catch (err) {
      console.warn("admin_notif_partner_hitl_failed", err?.message || String(err));
    }
  }

  return { ok: true, documentId, status: control.status, hitl };
}

module.exports = {
  partnerDocId,
  upsertPartnerRule,
};
