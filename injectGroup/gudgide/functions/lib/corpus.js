/**
 * Timestamped RAG corpus retrieval with freshness SLA.
 * Why: stale immigration guidance is a compliance risk — omit or mark stale.
 */
const FRESHNESS_DAYS = Number(process.env.RAG_FRESHNESS_DAYS || 90);
const MS_PER_DAY = 24 * 60 * 60 * 1000;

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
  try {
    const snap = await db.collection("ragCorpus").limit(40).get();
    docs = snap.docs.map((d) => ({ id: d.id, ...d.data() }));
  } catch (_) {
    docs = [];
  }

  if (!docs.length) {
    docs = FALLBACK_SOURCES.map((s) => ({
      ...s,
      fetchedAt: new Date().toISOString(),
    }));
  }

  const matched = docs.filter((d) => {
    const tags = Array.isArray(d.tags) ? d.tags.map((t) => String(t).toLowerCase()) : [];
    return wanted.some((t) => tags.includes(t)) || !wanted.length;
  });

  const pool = matched.length ? matched : docs;
  const fresh = [];
  const stale = [];
  for (const d of pool) {
    if (isFresh(d.fetchedAt)) fresh.push(d);
    else stale.push({ ...d, stale: true });
  }

  const chosen = (fresh.length ? fresh : stale).slice(0, 6);
  const anyStale = chosen.some((c) => c.stale) || (!fresh.length && stale.length);

  return {
    chunks: chosen.map((c) => ({
      id: c.id,
      title: c.title || "Source",
      url: c.url || "",
      summary: c.summary || c.snippet || "",
      tags: c.tags || [],
      sourceAuthority: c.sourceAuthority || "gov.uk",
      stale: Boolean(c.stale) || !isFresh(c.fetchedAt),
      fetchedAt: c.fetchedAt || null,
    })),
    freshnessDays: FRESHNESS_DAYS,
    anyStale,
  };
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
      blurb: r.blurb || r.description || "",
      verifiedAt: r.verifiedAt || null,
    }));
  } catch (_) {
    return [];
  }
}

module.exports = {
  FRESHNESS_DAYS,
  FALLBACK_SOURCES,
  retrieveSources,
  lookupDirectory,
  isFresh,
  inferTags,
};
