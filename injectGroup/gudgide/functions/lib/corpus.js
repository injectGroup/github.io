/**
 * Timestamped RAG corpus retrieval with per-doc volatility TTL (two-speed gate).
 * Why: stale immigration guidance is a compliance risk — omit or mark stale;
 * live Google Search only when internal KB misses or TTL expired.
 * ISO Document Control: only approved/active docs ground answers.
 */
const {
  inferIsoTier,
  tierDefaults,
  isGroundable,
  formatIsoControlBlock,
} = require("./documentControl");

const FRESHNESS_DAYS = Number(process.env.RAG_FRESHNESS_DAYS || 90);
const MS_PER_DAY = 24 * 60 * 60 * 1000;

/** Default volatility by ISO tier when doc omits volatilityTtlDays. */
function defaultVolatilityDays(doc) {
  const tier = inferIsoTier(doc);
  return tierDefaults(tier).volatilityTtlDays;
}

const FALLBACK_SOURCES = [
  {
    id: "fallback-visas",
    title: "UK visas and immigration",
    url: "https://www.gov.uk/browse/visas-immigration",
    tags: ["visa"],
    summary:
      "Official GOV.UK browse for UK visas and immigration routes and guidance.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-sponsors-workers",
    title: "Register of licensed sponsors (workers)",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-workers",
    tags: ["sponsor", "visa"],
    summary: "Official register of licensed worker sponsors.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-sponsors-students",
    title: "Register of student sponsors",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-students",
    tags: ["sponsor", "visa"],
    summary: "Official register of licensed student sponsors.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-nhs-gp",
    title: "NHS: how to register with a GP",
    url: "https://www.nhs.uk/nhs-services/gps/how-to-register-with-a-gp-surgery/",
    tags: ["nhs"],
    summary: "How to register with a GP surgery in England.",
    sourceAuthority: "nhs.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-credit",
    title: "Check your credit report (MoneyHelper)",
    url: "https://www.moneyhelper.org.uk/en/everyday-money/credit/how-to-check-your-credit-report",
    tags: ["credit"],
    summary: "UK guidance on checking credit reports via MoneyHelper.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
];

function ageMs(fetchedAt) {
  if (!fetchedAt) return Number.POSITIVE_INFINITY;
  const t =
    typeof fetchedAt.toMillis === "function"
      ? fetchedAt.toMillis()
      : new Date(fetchedAt).getTime();
  if (Number.isNaN(t)) return Number.POSITIVE_INFINITY;
  return Date.now() - t;
}

function isFresh(fetchedAt) {
  return ageMs(fetchedAt) <= FRESHNESS_DAYS * MS_PER_DAY;
}

/**
 * Prefer lastVerifiedAt; fall back to fetchedAt; TTL from doc or category default.
 * Quarantined docs are never fresh.
 */
function isDocFresh(doc) {
  if (!isGroundable(doc)) return false;
  const ttl =
    Number(doc.volatilityTtlDays) > 0
      ? Number(doc.volatilityTtlDays)
      : defaultVolatilityDays(doc);
  const ceiling = Math.min(ttl, FRESHNESS_DAYS);
  const anchor = doc.lastVerifiedAt || doc.fetchedAt;
  return ageMs(anchor) <= ceiling * MS_PER_DAY;
}

function controlFields(doc) {
  const isoTier = inferIsoTier(doc);
  return {
    documentId: doc.documentId || doc.id,
    isoTier,
    versionNumber: Number(doc.versionNumber) || 1,
    ownerId: doc.ownerId || null,
    approvedBy: doc.approvedBy || null,
    nextReviewDate: doc.nextReviewDate || null,
    lastVerifiedAt: doc.lastVerifiedAt || doc.fetchedAt || null,
    sourceUrl: doc.url || doc.sourceUrl || "",
    status: doc.status || "active",
  };
}

function inferTags(query) {
  const q = String(query || "").toLowerCase();
  const tags = [];
  if (/\b(sponsor|cos|cas|licence|license)\b/.test(q)) tags.push("sponsor");
  if (/\b(visa|ukvi|immigration|student|skilled|worker)\b/.test(q)) {
    tags.push("visa");
  }
  if (/\b(nhs|gp|doctor|health)\b/.test(q)) tags.push("nhs");
  if (/\b(credit|bank|money|finance)\b/.test(q)) tags.push("credit");
  return tags.length ? tags : ["visa", "sponsor"];
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ query?: string, tags?: string[] }} opts
 */
async function retrieveSources(db, opts = {}) {
  const wanted = Array.isArray(opts.tags) && opts.tags.length
    ? opts.tags.map((t) => String(t).toLowerCase())
    : inferTags(opts.query);

  let docs = [];
  let usedVector = false;

  // Prefer Vertex embeddings + Firestore vector nearest when available.
  if (opts.query) {
    try {
      const { vectorSearchCorpus } = require("./embeddings");
      const vectorHits = await vectorSearchCorpus(db, opts.query, { limit: 8 });
      if (vectorHits.length) {
        docs = vectorHits;
        usedVector = true;
      }
    } catch (_) {
      /* fall through to tag scan */
    }
  }

  if (!docs.length) {
    try {
      const snap = await db.collection("ragCorpus").limit(40).get();
      docs = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
    } catch (_) {
      docs = [];
    }
  }

  // Merge verifiedRules structured facts when present (before tag match).
  try {
    const rulesSnap = await db.collection("verifiedRules").limit(40).get();
    for (const r of rulesSnap.docs) {
      const data = r.data() || {};
      // Why: only active rules may enter the retrieve pool (pending_review /
      // quarantined must never ground high-stakes answers even before isGroundable).
      if (data.status && data.status !== "active") continue;
      docs.push({
        id: r.id,
        documentId: data.documentId || r.id,
        title: data.summary || data.ruleKey || "Verified rule",
        url: data.sourceUrl || "",
        tags: [data.topic, data.country, "verified_rule"].filter(Boolean),
        summary: `${data.ruleKey || ""}: ${data.value || data.summary || ""}`.trim(),
        sourceAuthority: data.sourceDomain || "gov.uk",
        fetchedAt: data.lastVerifiedAt || data.fetchedAt || null,
        lastVerifiedAt: data.lastVerifiedAt || null,
        volatilityTtlDays: data.volatilityTtlDays,
        status: data.status || "active",
        contentHash: data.contentHash,
        isoTier: data.isoTier || 1,
        versionNumber: data.versionNumber,
        ownerId: data.ownerId,
        approvedBy: data.approvedBy,
        nextReviewDate: data.nextReviewDate,
        partnerId: data.partnerId || null,
      });
    }
  } catch (_) {
    /* optional collection */
  }

  if (!docs.length) {
    docs = FALLBACK_SOURCES.map((s) => ({
      ...s,
      fetchedAt: new Date().toISOString(),
      lastVerifiedAt: new Date().toISOString(),
    }));
  }

  // Vector hits are already ranked; skip tag filter so paraphrases survive.
  const matched = usedVector
    ? docs
    : docs.filter((d) => {
        const tags = Array.isArray(d.tags)
          ? d.tags.map((t) => String(t).toLowerCase())
          : [];
        return wanted.some((t) => tags.includes(t)) || !wanted.length;
      });

  const pool = matched.length ? matched : docs;
  const fresh = [];
  const stale = [];
  for (const d of pool) {
    if (!isGroundable(d)) continue;
    if (isDocFresh(d)) fresh.push(d);
    else stale.push({ ...d, stale: true });
  }

  // Prefer Tier 1 fresh hits first for regulatory grounding.
  fresh.sort((a, b) => inferIsoTier(a) - inferIsoTier(b));

  const chosen = (fresh.length ? fresh : stale).slice(0, 6);
  const anyStale = chosen.some((c) => c.stale) || (!fresh.length && stale.length);
  // Why: two-speed gate — live grounding only when no fresh internal hit.
  const needsLiveVerify = !fresh.length;
  const hasTier1 = fresh.some((d) => inferIsoTier(d) === 1);

  const chunks = chosen.map((c) => {
    const control = controlFields(c);
    return {
      id: c.id,
      title: c.title || "Source",
      url: c.url || "",
      summary: c.summary || c.snippet || "",
      tags: c.tags || [],
      sourceAuthority: c.sourceAuthority || "gov.uk",
      stale: Boolean(c.stale) || !isDocFresh(c),
      fetchedAt: c.fetchedAt || null,
      lastVerifiedAt: control.lastVerifiedAt,
      verifiedDate: control.lastVerifiedAt,
      ...control,
    };
  });

  return {
    chunks,
    freshnessDays: FRESHNESS_DAYS,
    anyStale,
    needsLiveVerify,
    hasFreshHit: fresh.length > 0,
    hasTier1,
    usedVector,
    isoControlBlock: formatIsoControlBlock(chunks),
  };
}

// Why exported: partner activation seeds config/aiAllowlist from this list on
// first write, because loadAllowlist uses the stored doc instead of these
// defaults as soon as it has any domain (a partner-only doc would drop gov.uk).
const DEFAULT_ALLOWLIST_DOMAINS = Object.freeze([
  "gov.uk",
  "nhs.uk",
  "moneyhelper.org.uk",
  "canada.ca",
  "uscis.gov",
]);

/**
 * Load domain allowlist from config/aiAllowlist (fallback to MVP domains).
 * @param {FirebaseFirestore.Firestore} db
 */
async function loadAllowlist(db) {
  const defaults = [...DEFAULT_ALLOWLIST_DOMAINS];
  try {
    const snap = await db.collection("config").doc("aiAllowlist").get();
    const domains = snap.data()?.domains;
    if (Array.isArray(domains) && domains.length) {
      return domains.map((d) => String(d).toLowerCase());
    }
  } catch (_) {
    /* use defaults */
  }
  return defaults;
}

function citationAllowed(url, allowlist) {
  try {
    const host = new URL(String(url || "")).hostname.toLowerCase();
    return allowlist.some(
      (d) => host === d || host.endsWith(`.${d}`)
    );
  } catch (_) {
    return false;
  }
}

/**
 * Drop citations whose host is not on the allowlist.
 */
function filterCitations(citations, allowlist) {
  if (!Array.isArray(citations)) return [];
  return citations.filter((c) => citationAllowed(c.url || c.uri, allowlist));
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ hub?: string, category?: string }} opts
 */
async function lookupDirectory(db, opts = {}) {
  const hub = String(opts.hub || "").trim().toUpperCase();
  const category = String(opts.category || "").trim();
  let query = db.collection("directoryListings").limit(20);
  try {
    const snap = await query.get();
    let rows = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
    if (hub) {
      rows = rows.filter(
        (r) =>
          String(r.hub || "").toUpperCase() === hub ||
          String(r.area || "").toUpperCase().includes(hub)
      );
    }
    if (category) {
      const cat = category.toLowerCase();
      rows = rows.filter((r) =>
        String(r.category || "").toLowerCase().includes(cat)
      );
    }
    return rows.slice(0, 10).map((r) => ({
      id: r.id,
      name: r.name,
      category: r.category,
      area: r.area,
      hub: r.hub,
      layer: r.layer || "near_me",
      blurb: r.blurb || r.description || "",
      verifiedAt: r.verifiedAt || null,
      verificationStatus: r.verificationStatus || "verified",
    }));
  } catch (_) {
    return [];
  }
}

/**
 * Cheap Journey harvest retrieval for Chat / companion (Firestore only).
 * Why: avoid AlloyDB — recent communityWisdom + journeyInsights text snippets.
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ query?: string, limit?: number }} opts
 */
async function retrieveCommunityWisdom(db, opts = {}) {
  const limit = Math.min(Number(opts.limit) || 6, 10);
  const q = String(opts.query || "").toLowerCase();
  const out = [];
  try {
    const snap = await db
      .collection("communityWisdom")
      .where("status", "==", "active")
      .limit(30)
      .get();
    for (const d of snap.docs) {
      const data = d.data() || {};
      const text = String(data.text || "").trim();
      if (!text) continue;
      const tags = Array.isArray(data.tags)
        ? data.tags.map((t) => String(t).toLowerCase())
        : [];
      const hay = `${text} ${tags.join(" ")}`.toLowerCase();
      const hit =
        !q ||
        q.split(/\s+/).some((w) => w.length > 2 && hay.includes(w)) ||
        tags.includes("journey");
      if (hit) {
        out.push({
          id: d.id,
          title: "Community Journey insight",
          url: "",
          summary: text.slice(0, 320),
          tags: tags.length ? tags : ["journey"],
          sourceAuthority: "community_wisdom",
          stale: false,
          fetchedAt: null,
        });
      }
      if (out.length >= limit) break;
    }
  } catch (_) {
    // Why: missing index / empty collection must not break Chat.
  }
  return out;
}

module.exports = {
  FRESHNESS_DAYS,
  FALLBACK_SOURCES,
  retrieveCommunityWisdom,
  retrieveSources,
  lookupDirectory,
  isFresh,
  isDocFresh,
  inferTags,
  loadAllowlist,
  DEFAULT_ALLOWLIST_DOMAINS,
  filterCitations,
  defaultVolatilityDays,
  controlFields,
};
