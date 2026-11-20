/**
 * Topic research: the AI researches every chat `#topic` with live web search,
 * keeps a dated, sourced brief per topic, and re-researches it on a review date.
 *
 * Why: staff need a growing, dated knowledge base per topic (and a way to see
 * when it goes stale). Briefs are staff-only notes: they never ground member
 * chat, because Tier 1 content (visa, tax, benefits) needs human review first.
 *
 * Design: docs/design/topic-research.md
 * Topic list: lib/data/chatTopics.json (kept in sync with the Dart
 * `kChatTopicTaxonomy` by test/chat_topic_taxonomy_test.dart).
 */
const { GoogleGenAI } = require("@google/genai");
const topicData = require("./data/chatTopics.json");
const {
  ISO_TIERS,
  nextReviewDate,
  archiveKnowledgeVersion,
} = require("./documentControl");
const { parseJsonLoose, MODEL, LOCATION, PROJECT } = require("./vertexAgent");

const COLLECTION = "topicResearch";
// Why: the three phase tags (launchpad, arrival, diaspora-wealth) are rooms,
// not subjects with facts to research.
const NON_RESEARCH_BUCKETS = new Set(["Journey phases"]);
const TOPICS = Object.freeze(
  topicData.filter((t) => !NON_RESEARCH_BUCKETS.has(t.bucket))
);

// Why: fees, thresholds and eligibility rules change by law or policy; those
// buckets get the ISO Tier 1 (weekly) cycle. Evergreen advice gets the long one.
const TIER_BY_BUCKET = Object.freeze({
  "Immigration & Legal": 1,
  "Banking & Finance": 1,
  "Family & Education": 1,
  "Employment & Career": 2,
  "Housing & Accommodation": 2,
  "Healthcare & Wellbeing": 2,
  "Service requests": 2,
  "Fraud, Scams & Safety": 2,
  "Lifecycle transitions": 3,
});
// Fee- or statute-driven topics inside otherwise softer buckets.
const TIER_OVERRIDES = Object.freeze({
  "council-tax": 1,
  "tv-licence": 1,
  "tenancy-rights": 1,
});

const STAGE_TITLES = Object.freeze({
  1: "First steps to travelling and living abroad",
  2: "Capital, funding and credentialing",
  3: "Application, visa and pre-departure",
  4: "First 90 days",
  5: "Career acceleration and income growth",
  6: "Cross-border life and family",
  7: "Diaspora wealth and trade",
});

const RETRY_AFTER_FAILURE_MS = 24 * 60 * 60 * 1000;
const MANUAL_REFRESH_COOLDOWN_MS = 2 * 60 * 1000;

function findTopic(tag) {
  return TOPICS.find((t) => t.tag === String(tag || "").trim()) || null;
}

function topicIsoTier(topic) {
  return TIER_OVERRIDES[topic.tag] || TIER_BY_BUCKET[topic.bucket] || 3;
}

function reviewCycleDays(tier) {
  return ISO_TIERS[tier].reviewCycleDays;
}

function toDate(value) {
  if (!value) return null;
  if (typeof value.toDate === "function") return value.toDate();
  const d = value instanceof Date ? value : new Date(value);
  return Number.isNaN(d.getTime()) ? null : d;
}

/**
 * True when a topic should be researched now.
 * Why: a failed attempt waits a day, so one broken topic cannot eat every run.
 */
function isTopicDue(doc, now = new Date()) {
  if (!doc || !doc.brief) {
    const lastAttempt = toDate(doc?.lastAttemptAt);
    const waitingAfterFailure =
      lastAttempt && now.getTime() - lastAttempt.getTime() < RETRY_AFTER_FAILURE_MS;
    return !waitingAfterFailure;
  }
  const due = toDate(doc.nextResearchAt);
  if (!due || due.getTime() > now.getTime()) return false;
  const lastAttempt = toDate(doc.lastAttemptAt);
  const researchedAt = toDate(doc.researchedAt);
  const failedSinceResearch =
    doc.lastError && lastAttempt && researchedAt && lastAttempt > researchedAt;
  if (!failedSinceResearch) return true;
  return now.getTime() - lastAttempt.getTime() >= RETRY_AFTER_FAILURE_MS;
}

/**
 * Due topics, most urgent first: never researched (Tier 1 first), then the
 * longest overdue.
 * @param {Map<string, object>} docsByTag existing topicResearch docs
 */
function pickDueTopics(docsByTag, now = new Date(), limit = 8) {
  const due = [];
  for (const topic of TOPICS) {
    const doc = docsByTag.get(topic.tag);
    if (!isTopicDue(doc, now)) continue;
    const researched = Boolean(doc?.brief);
    due.push({
      topic,
      researched,
      dueAt: researched ? toDate(doc.nextResearchAt) : null,
      tier: topicIsoTier(topic),
    });
  }
  due.sort((a, b) => {
    if (a.researched !== b.researched) return a.researched ? 1 : -1;
    if (!a.researched) return a.tier - b.tier;
    return a.dueAt.getTime() - b.dueAt.getTime();
  });
  return due.slice(0, limit).map((d) => d.topic);
}

function buildResearchPrompt({ topic, previous = null, today = new Date() }) {
  const stages = topic.stages
    .map((n) => `Stage ${n} (${STAGE_TITLES[n]})`)
    .join("; ");
  const corridor = topic.corridor
    ? `This topic only applies to the ${topic.corridor === "nigeria" ? "Nigeria to UK" : "UK"} corridor.`
    : "Members are mostly Nigerian-diaspora people moving to or living in the UK; say where Nigerian documents or processes differ.";
  const prior = previous?.summary
    ? `\nPREVIOUS BRIEF (researched ${previous.researchedOn || "earlier"}):\n${previous.summary}\nKey facts then: ${(previous.keyFacts || []).map((f) => f.fact).join(" | ")}\n`
    : "";
  return `You are a research analyst for gudgide, a relocation companion app for the Nigerian diaspora moving to and living in the UK.
Today is ${today.toISOString().slice(0, 10)}.

Research the topic "#${topic.tag}" (area: ${topic.bucket}). It matters at: ${stages}.
${corridor}
${prior}
Use Google Search now. Prefer official sources: GOV.UK, NHS, HMRC, Ofcom, Citizens Advice, FCA, Action Fraud, MoneyHelper, UK universities, Nigerian government sites. Summarise in your own words; do not copy long passages.

Hard rules:
- Give a number (fee, threshold, deadline, rate) only if a source you found this run states it, and say when it applies ("asOf"). Otherwise write "unconfirmed, check the source".
- Do not give legal, tax or financial advice; describe what the rules say and who to ask.
- British English, plain words, no personal data.
- If the sources disagree or look out of date, say so in "pitfalls".

Return ONLY JSON, no markdown fences:
{
  "summary": "what this is and why a member needs it, under 120 words",
  "keyFacts": [{"fact": "one checkable fact", "asOf": "YYYY-MM or unconfirmed"}],
  "commonQuestions": ["questions members typically ask"],
  "pitfalls": ["mistakes, scams or traps to warn about"],
  "corridorNotes": "Nigeria to UK specifics, or null",
  "whatChangesOften": "which parts of this change and how often",
  "whatChangedSinceLast": ${previous?.summary ? '"what is different from the previous brief, or \\"No material change\\""' : "null"},
  "sources": [{"title": "page title", "url": "https://..."}]
}
Limits: up to 8 keyFacts, 6 commonQuestions, 5 pitfalls, 8 sources.`;
}

function cleanText(value, max) {
  return String(value ?? "")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, max);
}

function cleanList(value, maxItems, maxLen) {
  if (!Array.isArray(value)) return [];
  return value
    .map((v) => cleanText(typeof v === "string" ? v : v?.text, maxLen))
    .filter(Boolean)
    .slice(0, maxItems);
}

function hostOf(url) {
  try {
    return new URL(url).hostname.toLowerCase().replace(/^www\./, "");
  } catch (_) {
    return "";
  }
}

/**
 * Sources staff can trust: model-listed URLs only when search actually
 * returned that domain, plus the search results themselves.
 * Why: models invent plausible URLs; a source we cannot tie to a real search
 * hit must not appear as evidence.
 * @param {Array<{title?: string, url?: string}>} modelSources
 * @param {Array<{title?: string, url: string}>} grounded search result chunks
 */
function verifySources(modelSources, grounded) {
  const groundedDomains = new Set(
    grounded.map((g) => String(g.title || "").toLowerCase().replace(/^www\./, ""))
  );
  const out = [];
  const seen = new Set();
  const add = (title, url) => {
    if (!url || seen.has(url) || out.length >= 10) return;
    seen.add(url);
    out.push({ title: cleanText(title, 140) || hostOf(url), url });
  };
  const coveredHosts = new Set();
  for (const s of Array.isArray(modelSources) ? modelSources : []) {
    const url = String(s?.url || "").trim();
    if (!/^https:\/\//i.test(url)) continue;
    const host = hostOf(url);
    const isGrounded = [...groundedDomains].some(
      (d) => d && (host === d || host.endsWith(`.${d}`))
    );
    if (!isGrounded) continue;
    coveredHosts.add(host);
    add(s.title, url);
  }
  for (const g of grounded) {
    const domain = String(g.title || "").toLowerCase().replace(/^www\./, "");
    if ([...coveredHosts].some((h) => h === domain || h.endsWith(`.${domain}`))) {
      continue;
    }
    add(g.title, g.url);
  }
  return out;
}

/**
 * Turn raw model JSON into the stored brief. Returns null when it holds nothing
 * usable, so a bad answer never replaces a good brief.
 */
function normalizeBrief(parsed) {
  if (!parsed || typeof parsed !== "object") return null;
  const summary = cleanText(parsed.summary, 900);
  const keyFacts = (Array.isArray(parsed.keyFacts) ? parsed.keyFacts : [])
    .map((f) => ({
      fact: cleanText(typeof f === "string" ? f : f?.fact, 300),
      asOf: cleanText(typeof f === "string" ? "" : f?.asOf, 30) || "unconfirmed",
    }))
    .filter((f) => f.fact)
    .slice(0, 8);
  if (!summary || !keyFacts.length) return null;
  const corridorNotes = cleanText(parsed.corridorNotes, 600);
  const changed = cleanText(parsed.whatChangedSinceLast, 400);
  return {
    summary,
    keyFacts,
    commonQuestions: cleanList(parsed.commonQuestions, 6, 200),
    pitfalls: cleanList(parsed.pitfalls, 5, 300),
    corridorNotes: corridorNotes && corridorNotes.toLowerCase() !== "null" ? corridorNotes : null,
    whatChangesOften: cleanText(parsed.whatChangesOften, 400),
    whatChangedSinceLast: changed && changed.toLowerCase() !== "null" ? changed : null,
  };
}

function groundedChunksOf(response) {
  const meta =
    response?.candidates?.[0]?.groundingMetadata ||
    response?.candidates?.[0]?.grounding_metadata;
  const chunks = meta?.groundingChunks || meta?.grounding_chunks || [];
  return chunks
    .map((c) => c?.web)
    .filter((w) => w && w.uri)
    .map((w) => ({ title: w.title || hostOf(w.uri), url: w.uri }));
}

/** Default model call: Gemini with Google Search grounding. */
async function generateWithSearch(prompt) {
  const ai = new GoogleGenAI({ vertexai: true, project: PROJECT, location: LOCATION });
  const response = await ai.models.generateContent({
    model: MODEL,
    contents: prompt,
    config: {
      temperature: 0.2,
      maxOutputTokens: 4096,
      tools: [{ googleSearch: {} }],
    },
  });
  return { text: String(response?.text || ""), grounded: groundedChunksOf(response) };
}

function topicIdentity(topic) {
  const isoTier = topicIsoTier(topic);
  return {
    tag: topic.tag,
    bucket: topic.bucket,
    stages: topic.stages,
    taskIds: topic.taskIds,
    corridor: topic.corridor || null,
    isoTier,
    cycleDays: reviewCycleDays(isoTier),
  };
}

/**
 * Research one topic and store the result. Never throws: a failed run keeps
 * the previous brief and records `lastError` for Admin.
 * @returns {Promise<{ok: boolean, tag: string, error?: string}>}
 */
async function researchTopic(db, topic, opts = {}) {
  const now = opts.now || new Date();
  const generate = opts.generate || generateWithSearch;
  const ref = db.collection(COLLECTION).doc(topic.tag);
  const priorSnap = await ref.get();
  const prior = priorSnap.exists ? priorSnap.data() : null;

  const fail = async (error) => {
    console.warn("topic_research_failed", topic.tag, error);
    await ref.set(
      { ...topicIdentity(topic), lastAttemptAt: now, lastError: error },
      { merge: true }
    );
    return { ok: false, tag: topic.tag, error };
  };

  let result;
  try {
    const previous = prior?.brief
      ? {
          summary: prior.brief.summary,
          keyFacts: prior.brief.keyFacts,
          researchedOn: toDate(prior.researchedAt)?.toISOString().slice(0, 10),
        }
      : null;
    result = await generate(buildResearchPrompt({ topic, previous, today: now }));
  } catch (e) {
    return fail(`model_error: ${String(e?.message || e).slice(0, 200)}`);
  }

  // Why: without a real search hit there is no evidence to date the brief by.
  if (!result.grounded.length) return fail("no_search_grounding");
  const parsed = parseJsonLoose(result.text);
  const brief = normalizeBrief(parsed);
  if (!brief) return fail("unusable_model_answer");

  const sources = verifySources(parsed.sources, result.grounded);
  const identity = topicIdentity(topic);
  // Why every refresh is a new version: model wording differs run to run, so a
  // hash cannot tell a real change from rephrasing. The brief's
  // `whatChangedSinceLast` tells staff what actually moved.
  const researchVersion = Number(prior?.researchVersion || 0) + 1;

  if (prior?.brief) {
    await archiveKnowledgeVersion(db, {
      collection: COLLECTION,
      documentId: topic.tag,
      prior: { ...prior, versionNumber: Number(prior.researchVersion || 1) },
      reason: "research_refresh",
      changedBy: "system:topic-research",
    });
  }

  await ref.set(
    {
      ...identity,
      brief,
      sources,
      researchedAt: now,
      nextResearchAt: nextReviewDate(identity.isoTier, now),
      researchVersion,
      model: MODEL,
      lastAttemptAt: now,
      lastError: null,
    },
    { merge: true }
  );
  return { ok: true, tag: topic.tag };
}

/**
 * Research the most urgent due topics, within a count and a time budget.
 * Why the budget: a Cloud Functions run is capped, and each search call takes
 * tens of seconds, so the backlog drains over several days instead.
 */
async function runDueTopicResearch(db, opts = {}) {
  const now = opts.now || new Date();
  const limit = Math.min(Number(opts.limit) || 8, 20);
  const deadline = Date.now() + (Number(opts.budgetMs) || 420000);
  const snap = await db.collection(COLLECTION).get();
  const docsByTag = new Map(snap.docs.map((d) => [d.id, d.data()]));
  const picked = pickDueTopics(docsByTag, now, limit);
  const summary = { due: picked.length, researched: 0, failed: 0, skippedForTime: 0 };
  for (const topic of picked) {
    if (Date.now() > deadline) {
      summary.skippedForTime += 1;
      continue;
    }
    const r = await researchTopic(db, topic, opts);
    if (r.ok) summary.researched += 1;
    else summary.failed += 1;
  }
  return summary;
}

module.exports = {
  COLLECTION,
  TOPICS,
  MANUAL_REFRESH_COOLDOWN_MS,
  findTopic,
  topicIsoTier,
  reviewCycleDays,
  isTopicDue,
  pickDueTopics,
  buildResearchPrompt,
  verifySources,
  normalizeBrief,
  researchTopic,
  runDueTopicResearch,
};
