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
    pathways: ["*"],
    summary:
      "Official GOV.UK browse for UK visas and immigration routes and guidance.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-student-visa",
    title: "Student visa",
    url: "https://www.gov.uk/student-visa",
    tags: ["visa", "student"],
    pathways: ["students"],
    summary: "GOV.UK guidance for the Student visa route.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-skilled-worker",
    title: "Skilled Worker visa",
    url: "https://www.gov.uk/skilled-worker-visa",
    tags: ["visa", "worker"],
    pathways: ["workers", "temporaryReligious"],
    summary: "GOV.UK guidance for the Skilled Worker visa route.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-sponsors-workers",
    title: "Register of licensed sponsors (workers)",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-workers",
    tags: ["sponsor", "visa", "worker"],
    pathways: ["workers", "temporaryReligious"],
    summary: "Official register of licensed worker sponsors.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-sponsors-students",
    title: "Register of student sponsors",
    url: "https://www.gov.uk/government/publications/register-of-licensed-sponsors-students",
    tags: ["sponsor", "visa", "student"],
    pathways: ["students"],
    summary: "Official register of licensed student sponsors.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-family-visa",
    title: "Family visas",
    url: "https://www.gov.uk/uk-family-visa",
    tags: ["visa", "family"],
    pathways: ["family"],
    summary: "GOV.UK guidance for UK family visas.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-visit-visa",
    title: "Visit the UK",
    url: "https://www.gov.uk/standard-visitor",
    tags: ["visa", "visitor"],
    pathways: ["visitors"],
    summary: "GOV.UK guidance for Standard Visitor visas.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-nhs-gp",
    title: "NHS: how to register with a GP",
    url: "https://www.nhs.uk/nhs-services/gps/how-to-register-with-a-gp-surgery/",
    tags: ["nhs"],
    pathways: ["*"],
    summary: "How to register with a GP surgery in England.",
    sourceAuthority: "nhs.uk",
    fetchedAt: null,
  },
  {
    id: "fallback-credit",
    title: "Check your credit report (MoneyHelper)",
    url: "https://www.moneyhelper.org.uk/en/everyday-money/credit/how-to-check-your-credit-report",
    tags: ["credit"],
    pathways: ["*"],
    summary: "UK guidance on checking credit reports via MoneyHelper.",
    sourceAuthority: "gov.uk",
    fetchedAt: null,
  },
];

/** Normalise MigrationPathway / request pathway strings. */
function normalizePathway(pathway) {
  const p = String(pathway || "")
    .trim()
    .toLowerCase();
  if (!p || p === "unknown" || p === "null" || p === "undefined") return "";
  return p;
}

/**
 * Query text that explicitly names another route — then cross-path links are OK.
 * Why: a Student asking about Skilled Worker should still see worker pages.
 */
function queryOverridesPathway(query) {
  const q = String(query || "").toLowerCase();
  const hits = new Set();
  if (/\b(student\s+visa|cas\b|confirmation of acceptance|student sponsor)/i.test(q)) {
    hits.add("students");
  }
  if (
    /\b(skilled\s+worker|certificate of sponsorship|\bcos\b|worker sponsor|licensed sponsors?\s*\(workers\))/i.test(
      q
    )
  ) {
    hits.add("workers");
  }
  if (/\b(family\s+visa|spouse\s+visa|partner\s+visa|dependant\s+visa)/i.test(q)) {
    hits.add("family");
  }
  if (/\b(visitor\s+visa|standard\s+visitor|visit\s+visa)/i.test(q)) {
    hits.add("visitors");
  }
  return hits;
}

/**
 * Infer student- vs worker-framed sources from URL/title/tags.
 * Returns 'students' | 'workers' | 'family' | 'visitors' | 'shared'.
 */
function sourcePathwayLane(source) {
  const hay = [
    source?.id,
    source?.title,
    source?.url,
    source?.summary,
    ...(Array.isArray(source?.tags) ? source.tags : []),
    ...(Array.isArray(source?.pathways) ? source.pathways : []),
  ]
    .filter(Boolean)
    .join(" ")
    .toLowerCase();

  if (
    /sponsors-students|student.?sponsor|student.?visa|\/student-visa|\bcas\b|confirmation of acceptance|atas/.test(
      hay
    )
  ) {
    return "students";
  }
  if (
    /sponsors-workers|licensed sponsors \(workers\)|skilled.?worker|\/skilled-worker|\bcos\b|certificate of sponsorship/.test(
      hay
    )
  ) {
    return "workers";
  }
  if (/uk-family-visa|family.?visa|spouse|partner visa|dependant/.test(hay)) {
    return "family";
  }
  if (/standard-visitor|visitor.?visa|visit the uk/.test(hay)) {
    return "visitors";
  }
  return "shared";
}

/**
 * Keep sources that match the member pathway (or an explicit query override).
 * Why: Student chats must not dump worker-sponsor / skilled-worker chips by default.
 */
function isSourceRelevantToPathway(source, pathway, query) {
  const lane = sourcePathwayLane(source);
  if (lane === "shared") return true;

  const explicit = queryOverridesPathway(query);
  if (explicit.has(lane)) return true;

  const p = normalizePathway(pathway);
  if (!p) {
    // Why: unknown pathway — only keep shared + query-named lanes, never both packs.
    return explicit.size ? explicit.has(lane) : false;
  }

  if (p === "students") return lane === "students";
  if (p === "workers" || p === "temporaryreligious") return lane === "workers";
  if (p === "family") return lane === "family";
  if (p === "visitors") return lane === "visitors";

  // Citizen / asylum / innovator / other: shared only unless query names a lane.
  return false;
}

function filterSourcesByPathway(sources, pathway, query) {
  if (!Array.isArray(sources) || !sources.length) return [];
  return sources.filter((s) => isSourceRelevantToPathway(s, pathway, query));
}

/**
 * Pathway-scoped official links for knowledge-gap / Path A hand-offs.
 * Empty when nothing pathway-related applies — never the mixed three-pack.
 */
function pathwayFallbackCitations(pathway, query, { limit = 2 } = {}) {
  const p = normalizePathway(pathway);
  const wanted = inferTags(query, p);
  const q = String(query || "").toLowerCase();
  const needsOfficial =
    wanted.includes("visa") ||
    wanted.includes("sponsor") ||
    wanted.includes("nhs") ||
    wanted.includes("credit") ||
    /\b(visa|ukvi|immigration|sponsor|nhs|gp|credit)\b/.test(q);
  // Why: soft chat ("thanks") must not grow Resources chips from pathway alone.
  if (!needsOfficial) return [];

  const candidates = FALLBACK_SOURCES.filter((s) => {
    const tags = Array.isArray(s.tags)
      ? s.tags.map((t) => String(t).toLowerCase())
      : [];
    const pathways = Array.isArray(s.pathways)
      ? s.pathways.map((x) => String(x).toLowerCase())
      : ["*"];
    const tagHit = wanted.some((t) => tags.includes(t));
    const pathHit =
      pathways.includes("*") ||
      (p && pathways.includes(p)) ||
      [...queryOverridesPathway(query)].some((lane) =>
        pathways.includes(lane)
      );
    if (!pathHit) return false;
    // Shared browse / NHS / credit only when that topic was asked.
    if (pathways.includes("*") && !tagHit && sourcePathwayLane(s) === "shared") {
      return false;
    }
    return isSourceRelevantToPathway(s, pathway, query);
  });

  return candidates.slice(0, limit).map((s) => ({
    title: s.title,
    url: s.url,
    stale: false,
  }));
}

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

function inferTags(query, pathway) {
  const q = String(query || "").toLowerCase();
  const tags = [];
  if (/\b(sponsor|cos|cas|licence|license)\b/.test(q)) tags.push("sponsor");
  if (/\b(visa|ukvi|immigration|student|skilled|worker)\b/.test(q)) {
    tags.push("visa");
  }
  if (/\b(nhs|gp|doctor|health)\b/.test(q)) tags.push("nhs");
  if (/\b(credit|bank|money|finance)\b/.test(q)) tags.push("credit");
  // Why: pathway only narrows an already-official query — never invent visa
  // tags for soft chat like "thanks" just because pathway is students/workers.
  const officialShaped = tags.includes("visa") || tags.includes("sponsor");
  if (
    officialShaped &&
    (/\bstudent\b/.test(q) || normalizePathway(pathway) === "students")
  ) {
    if (!tags.includes("student")) tags.push("student");
  }
  if (
    officialShaped &&
    (/\b(skilled|worker|cos)\b/.test(q) ||
      ["workers", "temporaryreligious"].includes(normalizePathway(pathway)))
  ) {
    if (!tags.includes("worker")) tags.push("worker");
  }
  // Why: no blanket visa+sponsor default — that pulled both sponsor registers
  // into every chat. Empty tags → retrieval uses vector / full scan then pathway filter.
  return tags;
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ query?: string, tags?: string[], pathway?: string }} opts
 */
async function retrieveSources(db, opts = {}) {
  const pathway = normalizePathway(opts.pathway);
  const wanted = Array.isArray(opts.tags) && opts.tags.length
    ? opts.tags.map((t) => String(t).toLowerCase())
    : inferTags(opts.query, pathway);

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
    docs = FALLBACK_SOURCES.filter((s) =>
      isSourceRelevantToPathway(s, pathway, opts.query)
    ).map((s) => ({
      ...s,
      fetchedAt: new Date().toISOString(),
      lastVerifiedAt: new Date().toISOString(),
    }));
    // Why: if pathway filter emptied the pack, keep shared browse only — never
    // reintroduce the opposite pathway's sponsor register.
    if (!docs.length) {
      docs = FALLBACK_SOURCES.filter((s) => sourcePathwayLane(s) === "shared").map(
        (s) => ({
          ...s,
          fetchedAt: new Date().toISOString(),
          lastVerifiedAt: new Date().toISOString(),
        })
      );
    }
  }

  // Vector hits are already ranked; skip tag filter so paraphrases survive.
  // Pathway filter still applies so Student never grounds on worker-only docs
  // unless the question names that route.
  const matched = usedVector
    ? docs
    : docs.filter((d) => {
        const tags = Array.isArray(d.tags)
          ? d.tags.map((t) => String(t).toLowerCase())
          : [];
        return wanted.some((t) => tags.includes(t)) || !wanted.length;
      });

  const pathFiltered = filterSourcesByPathway(
    matched.length ? matched : docs,
    pathway,
    opts.query
  );
  // Why: pathway filter may drop everything on a soft-topic chat — that is OK
  // (no forced visa dump). Fall back to shared-only, never opposite pathway.
  const pool = pathFiltered.length
    ? pathFiltered
    : (matched.length ? matched : docs).filter(
        (d) => sourcePathwayLane(d) === "shared"
      );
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

function normalizeUrlKey(url) {
  try {
    const u = new URL(String(url || "").trim());
    u.hash = "";
    const path = u.pathname.replace(/\/$/, "") || "";
    return `${u.hostname.toLowerCase()}${path.toLowerCase()}${u.search}`;
  } catch (_) {
    return String(url || "")
      .trim()
      .toLowerCase();
  }
}

/**
 * Pull bare + markdown links from guide reply prose.
 */
function extractUrlsFromText(text) {
  const out = [];
  const seen = new Set();
  const src = String(text || "");

  const md = /\[([^\]]+)\]\((https?:\/\/[^)\s]+)\)/gi;
  let m;
  while ((m = md.exec(src)) !== null) {
    const title = String(m[1] || "").trim();
    const url = String(m[2] || "")
      .trim()
      .replace(/[.,;:!?)]+$/g, "");
    const key = normalizeUrlKey(url);
    if (!key || seen.has(key)) continue;
    seen.add(key);
    out.push({ title: title || "Source", url });
  }

  const bare = src.match(/https?:\/\/[^\s)\]>"']+/gi) || [];
  for (let raw of bare) {
    raw = String(raw)
      .trim()
      .replace(/[.,;:!?)]+$/g, "");
    const key = normalizeUrlKey(raw);
    if (!key || seen.has(key)) continue;
    seen.add(key);
    let title = "Source";
    try {
      title = new URL(raw).hostname.replace(/^www\./, "") || "Source";
    } catch (_) {
      /* keep Source */
    }
    out.push({ title, url: raw });
  }
  return out;
}

/**
 * True when the reply clearly points at this corpus page (URL, path, or title).
 */
function seedChunkReferencedInText(chunk, text) {
  const body = String(text || "").toLowerCase();
  if (!body.trim()) return false;
  const url = String(chunk?.url || chunk?.sourceUrl || "").trim();
  if (!url) return false;
  if (body.includes(url.toLowerCase())) return true;
  try {
    const u = new URL(url);
    const path = u.pathname.replace(/\/$/, "");
    if (path.length > 3 && body.includes(path.toLowerCase())) return true;
    const slug = path.split("/").filter(Boolean).pop() || "";
    if (slug.length > 4) {
      const words = slug.replace(/-/g, " ");
      if (words.length > 4 && body.includes(words)) return true;
    }
  } catch (_) {
    /* ignore bad URL */
  }
  const title = String(chunk?.title || "")
    .trim()
    .toLowerCase();
  // Why: short titles false-hit; require a substantial phrase.
  if (title.length >= 12 && body.includes(title)) return true;
  return false;
}

/**
 * Merge model citations with links the reply actually uses.
 *
 * Why: stopping blanket seed dumps left gaps when the model wove a GOV.UK URL
 * into prose but left citations[] empty. Harvest those links (and matching
 * seedChunks) without restoring the mixed worker+student pack.
 *
 * @param {{
 *   text?: string,
 *   existing?: object[],
 *   seedChunks?: object[],
 *   pathway?: string,
 *   query?: string,
 *   allowlist?: string[],
 *   limit?: number,
 * }} opts
 */
function harvestReplyCitations(opts = {}) {
  const text = String(opts.text || "");
  const query = opts.query || text;
  const pathway = opts.pathway;
  const allowlist = Array.isArray(opts.allowlist) ? opts.allowlist : null;
  const limit = Math.min(Number(opts.limit) || 8, 10);
  const merged = [];
  const seen = new Set();

  function add(c, { fromReplyText = false } = {}) {
    const url = String(c?.url || c?.uri || "").trim();
    if (!url) return;
    if (allowlist && !citationAllowed(url, allowlist)) return;
    // Why: a link already written into the reply is always fair game (allowlist
    // still applies). Seed title matches stay pathway-scoped.
    if (
      !fromReplyText &&
      !isSourceRelevantToPathway({ ...c, url }, pathway, query)
    ) {
      return;
    }
    const key = normalizeUrlKey(url);
    if (!key || seen.has(key)) return;
    seen.add(key);
    merged.push({
      title: String(c.title || "Source").trim() || "Source",
      url,
      stale: Boolean(c.stale),
    });
  }

  for (const c of opts.existing || []) add(c);
  for (const c of extractUrlsFromText(text)) add(c, { fromReplyText: true });

  for (const chunk of opts.seedChunks || []) {
    if (!seedChunkReferencedInText(chunk, text)) continue;
    add({
      title: chunk.title || "Source",
      url: chunk.url || chunk.sourceUrl,
      stale: Boolean(chunk.stale),
    });
  }

  return merged.slice(0, limit);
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
  filterSourcesByPathway,
  isSourceRelevantToPathway,
  sourcePathwayLane,
  pathwayFallbackCitations,
  harvestReplyCitations,
  extractUrlsFromText,
  seedChunkReferencedInText,
  normalizeUrlKey,
  normalizePathway,
  queryOverridesPathway,
  defaultVolatilityDays,
  controlFields,
};
