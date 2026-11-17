/**
 * ISO Document Control helpers for the live knowledge graph.
 * Why: every fact needs owner, review cycle, version, and an immutable archive
 * path so ragChat only trusts approved Tier 1–3 data (ISO 9001 / 27001-style).
 *
 * Design: docs/design/iso-document-control.md
 */
const crypto = require("crypto");

const ISO_TIERS = Object.freeze({
  1: {
    label: "regulatory",
    volatilityTtlDays: 7,
    reviewCycleDays: 7,
    hitlOnChange: true,
  },
  2: {
    label: "commercial",
    volatilityTtlDays: 30,
    reviewCycleDays: 90,
    hitlOnChange: false,
    priceJumpHitlPct: 15,
  },
  3: {
    label: "evergreen",
    volatilityTtlDays: 180,
    reviewCycleDays: 180,
    hitlOnChange: false,
    quarterlyAuditDays: 90,
  },
});

const GROUNDABLE_STATUSES = new Set(["active"]);

function normalizeTier(value) {
  const n = Number(value);
  if (n === 1 || n === 2 || n === 3) return n;
  return null;
}

/**
 * Infer ISO tier from tags / text when seed omits isoTier.
 */
function inferIsoTier(doc = {}) {
  const explicit = normalizeTier(doc.isoTier);
  if (explicit) return explicit;
  const tags = Array.isArray(doc.tags)
    ? doc.tags.map((t) => String(t).toLowerCase())
    : [];
  const hay =
    `${doc.title || ""} ${doc.summary || ""} ${doc.ruleKey || ""} ${tags.join(" ")}`.toLowerCase();
  if (
    tags.includes("visa") ||
    tags.includes("verified_rule") ||
    /\b(visa|fee|threshold|immigration|ukvi|hmrc|uscis|nmc|gmc|salary)\b/.test(
      hay
    )
  ) {
    return 1;
  }
  if (
    tags.includes("partner") ||
    tags.includes("sponsor") ||
    Boolean(doc.partnerId) ||
    /\b(partner|agency|pricing|lawyer|housing|deposit|monzo)\b/.test(hay)
  ) {
    return 2;
  }
  return 3;
}

function tierDefaults(tier) {
  const t = normalizeTier(tier) || 3;
  return ISO_TIERS[t];
}

function contentHash(text) {
  return crypto
    .createHash("sha256")
    .update(String(text || ""), "utf8")
    .digest("hex");
}

function addDays(from, days) {
  const base =
    from && typeof from.toDate === "function"
      ? from.toDate()
      : from
        ? new Date(from)
        : new Date();
  const d = new Date(base.getTime());
  d.setUTCDate(d.getUTCDate() + Number(days || 0));
  return d;
}

function nextReviewDate(isoTier, from = new Date()) {
  const def = tierDefaults(isoTier);
  return addDays(from, def.reviewCycleDays);
}

/**
 * Build canonical control metadata for create / approve.
 */
function buildControlMetadata(doc = {}, opts = {}) {
  const isoTier = inferIsoTier(doc);
  const def = tierDefaults(isoTier);
  const now = opts.now || new Date();
  const documentId = String(opts.documentId || doc.documentId || doc.id || "");
  const versionNumber = Math.max(
    1,
    Number(opts.versionNumber || doc.versionNumber || 1)
  );
  const hashSource =
    opts.hashSource ||
    doc.summary ||
    doc.value ||
    `${doc.title || ""}|${doc.url || doc.sourceUrl || ""}`;

  return {
    documentId,
    isoTier,
    versionNumber,
    ownerId: opts.ownerId || doc.ownerId || "system:corpus-seed",
    approvedBy: opts.approvedBy || doc.approvedBy || "system",
    lastVerifiedAt: opts.lastVerifiedAt || doc.lastVerifiedAt || now,
    nextReviewDate: opts.nextReviewDate || nextReviewDate(isoTier, now),
    sourceUrl: doc.url || doc.sourceUrl || "",
    sourceDomain: doc.sourceAuthority || doc.sourceDomain || "",
    contentHash: opts.contentHash || doc.contentHash || contentHash(hashSource),
    volatilityTtlDays:
      Number(doc.volatilityTtlDays) > 0
        ? Number(doc.volatilityTtlDays)
        : def.volatilityTtlDays,
    status: opts.status || doc.status || "active",
    partnerId: doc.partnerId || null,
  };
}

function isGroundable(doc) {
  if (!doc) return false;
  const status = String(doc.status || "active").toLowerCase();
  if (!GROUNDABLE_STATUSES.has(status)) return false;
  if (status === "pending_review" || status === "quarantined") return false;
  return Boolean(doc.approvedBy || doc.lastVerifiedAt || doc.fetchedAt);
}

/**
 * Format ISO control block for Vertex system / seed prompt injection.
 */
function formatIsoControlBlock(chunks = []) {
  const tier1 = (chunks || []).filter(
    (c) => Number(c.isoTier) === 1 && !c.stale
  );
  if (!tier1.length) return "";
  const lines = tier1.slice(0, 4).map((c) => {
    const verified =
      c.lastVerifiedAt ||
      c.verifiedDate ||
      c.fetchedAt ||
      "unknown";
    return `- ${c.title || c.documentId}: verified ${verified}; source ${c.url || c.sourceUrl || "n/a"}; doc ${c.documentId || c.id}; v${c.versionNumber || 1}`;
  });
  return `
ISO DOCUMENT CONTROL (Tier 1 — mandatory):
You MUST ground regulatory claims on these verified internal docs and append a disclaimer like
"According to {source} rules verified on {date}…". Do not invent fees, thresholds, or deadlines.
${lines.join("\n")}
`;
}

/**
 * Archive prior approved snapshot before overwrite.
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ collection: string, documentId: string, prior: object, reason?: string, changedBy?: string }} opts
 */
async function archiveKnowledgeVersion(db, opts) {
  const prior = opts.prior || {};
  if (!prior || !Object.keys(prior).length) return null;
  const documentId = String(opts.documentId || prior.documentId || "");
  const collection = String(opts.collection || "ragCorpus");
  const versionNumber = Number(prior.versionNumber || 1);
  const id = `${collection}_${documentId}_v${versionNumber}_${Date.now()}`;
  const row = {
    id,
    collection,
    documentId,
    versionNumber,
    snapshot: prior,
    reason: opts.reason || "overwrite",
    changedBy: opts.changedBy || "system",
    validFrom: prior.lastVerifiedAt || prior.fetchedAt || null,
    validTo: opts.validTo || new Date().toISOString(),
    archivedAt: new Date().toISOString(),
  };
  await db.collection("knowledgeVersions").doc(id).set(row);
  return id;
}

/**
 * Tier 2: flag if numeric price jumped more than threshold %.
 */
function priceJumpRequiresHitl(oldValue, newValue, pct = 15) {
  const a = Number(oldValue);
  const b = Number(newValue);
  if (!Number.isFinite(a) || !Number.isFinite(b) || a === 0) return false;
  const delta = (Math.abs(b - a) / Math.abs(a)) * 100;
  return delta > Number(pct);
}

/**
 * Apply staff (or system) approval to a pending doc payload.
 */
function applyApproval(doc, approverId) {
  const isoTier = inferIsoTier(doc);
  const now = new Date();
  const nextVersion = Math.max(1, Number(doc.versionNumber || 1)) + 1;
  return {
    ...doc,
    ...buildControlMetadata(
      { ...doc, isoTier },
      {
        documentId: doc.documentId || doc.id,
        versionNumber: nextVersion,
        approvedBy: approverId || "system",
        lastVerifiedAt: now,
        nextReviewDate: nextReviewDate(isoTier, now),
        status: "active",
      }
    ),
  };
}

/**
 * Plain-English copy for Tier 1 corpus HITL (email + Admin).
 * Why: staff should not need Firebase field codes to decide approve vs wait.
 */
function buildCorpusChangeReviewCopy(opts = {}) {
  const title = String(opts.title || opts.documentId || "Official guidance").trim();
  const url = String(opts.url || opts.sourceUrl || "").trim();
  const documentId = String(opts.documentId || "").trim();
  const oldText = String(opts.oldText || opts.summary || "").replace(/\s+/g, " ").trim();
  const newText = String(opts.newText || "").replace(/\s+/g, " ").trim();
  const oldLen = oldText.length;
  const newLen = newText.length;
  const delta = newLen - oldLen;
  const excerpt = newText.slice(0, 280);
  const lengthNote =
    !oldLen && newLen
      ? "We fetched a fresh copy of the page."
      : delta === 0
        ? "The page was rewritten (about the same length)."
        : `The page text length changed by about ${delta > 0 ? "+" : ""}${delta} characters.`;
  const changeSummary = [
    lengthNote,
    excerpt
      ? `Preview of the new page text: “${excerpt}${newLen > 280 ? "…" : ""}”`
      : "Open the official page to compare the new wording.",
  ].join(" ");

  const plainEnglish =
    `An official guidance page we use for advice has changed: “${title}”. ` +
    `We have not updated the app yet — chat still uses the last approved version until a staff member reviews this.`;

  const whatYouCanDo =
    "In Admin → Knowledge reviews: choose Approve to use the new page, or Leave for now to keep the current approved version.";

  const snippet = [
    plainEnglish,
    "",
    `What changed: ${changeSummary}`,
    "",
    whatYouCanDo,
    url ? `Source: ${url}` : null,
    documentId ? `Document: ${documentId}` : null,
  ]
    .filter(Boolean)
    .join("\n");

  return {
    title,
    url,
    documentId,
    plainEnglish,
    changeSummary,
    whatYouCanDo,
    snippet,
  };
}

module.exports = {
  ISO_TIERS,
  GROUNDABLE_STATUSES,
  normalizeTier,
  inferIsoTier,
  tierDefaults,
  contentHash,
  nextReviewDate,
  buildControlMetadata,
  isGroundable,
  formatIsoControlBlock,
  archiveKnowledgeVersion,
  priceJumpRequiresHitl,
  applyApproval,
  buildCorpusChangeReviewCopy,
};
