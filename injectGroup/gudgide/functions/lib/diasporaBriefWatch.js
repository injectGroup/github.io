/**
 * AI-managed diaspora Lounge brief intake.
 * Why: mirror Knowledge watch → HITL — AI finds channels and new posts,
 * staff approve, then cadence scheduler posts to both Lounges.
 *
 * Design: docs/design/diaspora-lounge-briefs.md
 */
const { GoogleGenAI } = require("@google/genai");
const { createAdminNotification } = require("./adminNotifications");
const {
  KIND,
  normalizeCitations,
  normalizeTags,
  proposeNextCadenceSlot,
  sourceFingerprint,
  assembleBriefBody,
} = require("./diasporaBriefs");
const { parseJsonLoose, MODEL, LOCATION, PROJECT } = require("./vertexAgent");

const CHANNELS_COLLECTION = "diasporaBriefChannels";
const BRIEFINGS_COLLECTION = "diasporaBriefings";
const MANUAL_WATCH_COOLDOWN_MS = 2 * 60 * 1000;
const MAX_DRAFTS_PER_RUN = 3;

/**
 * Seed channels the AI watches. Each run may also propose new channels.
 * `query` drives Google Search; `kind` is news | social | official.
 */
const DEFAULT_CHANNELS = Object.freeze([
  {
    id: "govuk-immigration-news",
    label: "GOV.UK immigration / visa news",
    kind: "official",
    query:
      "site:gov.uk UK visa immigration news OR announcement Nigerian OR Nigeria last 7 days",
  },
  {
    id: "ukvi-home-office",
    label: "UKVI / Home Office updates",
    kind: "official",
    query:
      "UKVI OR \"Home Office\" visa fee OR immigration rule change Nigeria OR diaspora 2024 OR 2025 OR 2026",
  },
  {
    id: "bbc-africa-uk-diaspora",
    label: "BBC Africa / UK diaspora news",
    kind: "news",
    query:
      "Nigerian diaspora UK news OR remittance OR student visa OR work visa BBC OR Reuters last week",
  },
  {
    id: "social-ng-uk-diaspora",
    label: "Social: NG↔UK diaspora chatter",
    kind: "social",
    query:
      "Nigerian in London OR UK Nigerian diaspora Twitter OR X OR Instagram OR LinkedIn news this week",
  },
  {
    id: "fx-remittance",
    label: "Remittance / FX corridor",
    kind: "news",
    query:
      "Naira pound remittance fees OR diaspora money transfer UK Nigeria news this week",
  },
]);

function cleanText(value, max) {
  return String(value ?? "")
    .replace(/\s+/g, " ")
    .trim()
    .slice(0, max);
}

function hostOf(url) {
  try {
    return new URL(url).hostname.toLowerCase().replace(/^www\./, "");
  } catch (_) {
    return "";
  }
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
  const ai = new GoogleGenAI({
    vertexai: true,
    project: PROJECT,
    location: LOCATION,
  });
  const response = await ai.models.generateContent({
    model: MODEL,
    contents: prompt,
    config: {
      temperature: 0.25,
      maxOutputTokens: 4096,
      tools: [{ googleSearch: {} }],
    },
  });
  return { text: String(response?.text || ""), grounded: groundedChunksOf(response) };
}

function verifyCitations(modelCites, grounded) {
  const groundedDomains = new Set(
    grounded.map((g) =>
      String(g.title || hostOf(g.url) || "")
        .toLowerCase()
        .replace(/^www\./, "")
    )
  );
  const out = [];
  const seen = new Set();
  const add = (title, url) => {
    const u = String(url || "").trim();
    if (!/^https:\/\//i.test(u) || seen.has(u) || out.length >= 6) return;
    seen.add(u);
    out.push({
      title: cleanText(title, 140) || hostOf(u) || "Source",
      url: u,
    });
  };
  for (const c of Array.isArray(modelCites) ? modelCites : []) {
    const url = String(c?.url || "").trim();
    const host = hostOf(url);
    const groundedOk = [...groundedDomains].some(
      (d) => d && (host === d || host.endsWith(`.${d}`) || d.includes(host))
    );
    if (!groundedOk && grounded.length) continue;
    add(c?.title, url);
  }
  for (const g of grounded) {
    if (out.length >= 6) break;
    add(g.title, g.url);
  }
  return normalizeCitations(out);
}

/**
 * Build the watch prompt for one channel.
 * @param {{ label: string, kind: string, query: string }} channel
 * @param {{ seenUrls?: string[], today?: Date }} [opts]
 */
function buildWatchPrompt(channel, opts = {}) {
  const today = opts.today || new Date();
  const seen = (opts.seenUrls || []).slice(0, 12);
  const seenBlock = seen.length
    ? `\nAlready reported (do not repeat):\n${seen.map((u) => `- ${u}`).join("\n")}\n`
    : "";
  return `You are the gudgide diaspora brief scout for a Community Lounge shared by Nigerians in the UK and people in Nigeria planning the UK.

Today is ${today.toISOString().slice(0, 10)}.
Channel: ${channel.label} (${channel.kind}).
Search focus: ${channel.query}
${seenBlock}
Use Google Search now. Find NEW news articles or notable social posts from roughly the last 7 days that pass this editorial test:
> Would a Nigerian in London AND a Brit / Nigerian planning the UK both have a reason to talk about this?

Hard rules:
- Prefer official or reputable sources. For immigration/visa/policy, cite GOV.UK / UKVI / Home Office when possible.
- Do not invent URLs. Only cite pages you actually found.
- Do not give legal advice. Frame as discussion openers.
- British English, plain words.
- Skip corridor-only gossip that fails the editorial test.
- Return at most 2 items. If nothing new passes the test, return {"items":[],"newChannels":[]}.

Also suggest up to 2 new watch channels (stable ids, search queries) if you find recurring high-quality sources.

Return ONLY JSON, no markdown fences:
{
  "items": [
    {
      "title": "short headline",
      "body": "2-4 sentence summary",
      "whyItMatters": "why people abroad care",
      "discussionPrompt": "one open question for the Lounge",
      "tags": ["remittance"],
      "primaryUrl": "https://...",
      "citations": [{"title":"...", "url":"https://..."}],
      "channelKind": "news|social|official"
    }
  ],
  "newChannels": [
    {"id":"kebab-id","label":"Human label","kind":"news|social|official","query":"search query"}
  ]
}`;
}

/**
 * @param {object} raw
 * @param {{ channelId: string, proposedScheduledFor: Date }} ctx
 */
function normalizeWatchItem(raw, ctx) {
  if (!raw || typeof raw !== "object") return null;
  const title = cleanText(raw.title, 160);
  const body = cleanText(raw.body, 1200);
  if (!title || !body) return null;
  const primaryUrl = String(raw.primaryUrl || raw.url || "").trim();
  const citations = normalizeCitations([
    ...(Array.isArray(raw.citations) ? raw.citations : []),
    ...(primaryUrl ? [{ title: title || "Source", url: primaryUrl }] : []),
  ]);
  if (!citations.length) return null;
  const fingerprint = sourceFingerprint(citations[0].url);
  if (!fingerprint) return null;
  const tags = normalizeTags(raw.tags);
  const whyItMatters = cleanText(raw.whyItMatters, 500);
  const discussionPrompt = cleanText(raw.discussionPrompt, 280);
  const draft = {
    title,
    body,
    whyItMatters,
    discussionPrompt,
    tags,
    citations,
    notLegalAdvice: true,
    kind: KIND,
    status: "draft",
    origin: "ai_watch",
    channelId: ctx.channelId,
    channelKind: cleanText(raw.channelKind || "news", 32),
    sourceFingerprint: fingerprint,
    primaryUrl: citations[0].url,
    proposedScheduledFor: ctx.proposedScheduledFor,
    createdBy: "system:diaspora-brief-watch",
    updatedBy: "system:diaspora-brief-watch",
  };
  const assembled = assembleBriefBody(draft);
  if (!assembled || assembled === "Diaspora brief") return null;
  return draft;
}

function normalizeNewChannel(raw) {
  if (!raw || typeof raw !== "object") return null;
  const id = String(raw.id || "")
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9-]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 64);
  const label = cleanText(raw.label, 120);
  const query = cleanText(raw.query, 280);
  const kind = cleanText(raw.kind || "news", 32) || "news";
  if (!id || !label || !query) return null;
  return { id, label, kind, query, active: true, origin: "ai_discovered" };
}

/**
 * Ensure seed channels exist; return active channel docs.
 * @param {FirebaseFirestore.Firestore} db
 */
async function ensureChannels(db) {
  const col = db.collection(CHANNELS_COLLECTION);
  const out = [];
  for (const seed of DEFAULT_CHANNELS) {
    const ref = col.doc(seed.id);
    const snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        ...seed,
        active: true,
        origin: "seed",
        createdAt: new Date(),
        updatedAt: new Date(),
        seenUrls: [],
      });
      out.push({ id: seed.id, ...seed, active: true, seenUrls: [] });
    } else {
      const data = snap.data() || {};
      if (data.active === false) continue;
      out.push({
        id: snap.id,
        label: data.label || seed.label,
        kind: data.kind || seed.kind,
        query: data.query || seed.query,
        active: true,
        seenUrls: Array.isArray(data.seenUrls) ? data.seenUrls : [],
        lastCheckedAt: data.lastCheckedAt || null,
      });
    }
  }
  // Also include AI-discovered active channels not in the seed list.
  // Why: `_watchMeta` and other system docs must never be treated as channels.
  const extra = await col.where("active", "==", true).limit(40).get();
  const known = new Set(out.map((c) => c.id));
  for (const doc of extra.docs) {
    if (known.has(doc.id) || doc.id.startsWith("_")) continue;
    const data = doc.data() || {};
    if (!data.query) continue;
    out.push({
      id: doc.id,
      label: data.label || doc.id,
      kind: data.kind || "news",
      query: data.query,
      active: true,
      seenUrls: Array.isArray(data.seenUrls) ? data.seenUrls : [],
      lastCheckedAt: data.lastCheckedAt || null,
    });
  }
  return out;
}

async function fingerprintAlreadyUsed(db, fingerprint) {
  if (!fingerprint) return true;
  const snap = await db
    .collection(BRIEFINGS_COLLECTION)
    .where("sourceFingerprint", "==", fingerprint)
    .limit(1)
    .get();
  return !snap.empty;
}

async function notifyNewDrafts(db, drafts) {
  if (!drafts.length) return;
  const titles = drafts.map((d) => d.title).slice(0, 3).join("; ");
  try {
    await createAdminNotification(db, {
      type: "diaspora_brief_draft",
      title:
        drafts.length === 1
          ? "New diaspora brief draft"
          : `${drafts.length} new diaspora brief drafts`,
      body: titles.slice(0, 280),
      deepLink: "admin.knowledge.briefs",
      sourceId: drafts[0].contentId || "diaspora-briefs",
    });
  } catch (err) {
    console.warn(
      "admin_notif_diaspora_brief_failed",
      err?.message || String(err)
    );
  }
}

/**
 * Watch one channel: search → draft briefs.
 * @returns {Promise<{drafts: object[], newChannels: object[], error?: string}>}
 */
async function watchChannel(db, channel, opts = {}) {
  const generate = opts.generate || generateWithSearch;
  const now = opts.now || new Date();
  const proposedScheduledFor =
    opts.proposedScheduledFor || proposeNextCadenceSlot(now);
  let result;
  try {
    result = await generate(
      buildWatchPrompt(channel, {
        seenUrls: channel.seenUrls,
        today: now,
      })
    );
  } catch (e) {
    return {
      drafts: [],
      newChannels: [],
      error: `model_error: ${String(e?.message || e).slice(0, 200)}`,
    };
  }
  if (!result.grounded.length) {
    return { drafts: [], newChannels: [], error: "no_search_grounding" };
  }
  const parsed = parseJsonLoose(result.text) || {};
  const rawItems = Array.isArray(parsed.items) ? parsed.items : [];
  const drafts = [];
  for (const raw of rawItems) {
    if (drafts.length >= MAX_DRAFTS_PER_RUN) break;
    const item = normalizeWatchItem(raw, {
      channelId: channel.id,
      proposedScheduledFor,
    });
    if (!item) continue;
    // Prefer model citations that match grounding; fall back to grounded URLs.
    item.citations = verifyCitations(item.citations, result.grounded);
    if (!item.citations.length) continue;
    item.sourceFingerprint = sourceFingerprint(item.citations[0].url);
    item.primaryUrl = item.citations[0].url;
    if (await fingerprintAlreadyUsed(db, item.sourceFingerprint)) continue;
    drafts.push(item);
  }
  const newChannels = (Array.isArray(parsed.newChannels) ? parsed.newChannels : [])
    .map(normalizeNewChannel)
    .filter(Boolean)
    .slice(0, 2);
  return { drafts, newChannels };
}

/**
 * Persist drafts + channel state.
 * @param {FirebaseFirestore.Firestore} db
 */
async function persistWatchResults(db, channel, result, opts = {}) {
  const now = opts.now || new Date();
  const FieldValue = opts.FieldValue;
  const Timestamp = opts.Timestamp;
  const created = [];
  const seenUrls = [...(channel.seenUrls || [])];

  for (const draft of result.drafts || []) {
    const ref = db.collection(BRIEFINGS_COLLECTION).doc();
    const payload = {
      title: draft.title,
      body: draft.body,
      whyItMatters: draft.whyItMatters || "",
      discussionPrompt: draft.discussionPrompt || "",
      tags: draft.tags || [],
      citations: draft.citations || [],
      notLegalAdvice: true,
      kind: KIND,
      status: "draft",
      origin: "ai_watch",
      channelId: draft.channelId,
      channelKind: draft.channelKind || "news",
      sourceFingerprint: draft.sourceFingerprint,
      primaryUrl: draft.primaryUrl,
      createdBy: "system:diaspora-brief-watch",
      updatedBy: "system:diaspora-brief-watch",
      createdAt: FieldValue ? FieldValue.serverTimestamp() : now,
      updatedAt: FieldValue ? FieldValue.serverTimestamp() : now,
    };
    if (draft.proposedScheduledFor) {
      payload.proposedScheduledFor = Timestamp
        ? Timestamp.fromDate(draft.proposedScheduledFor)
        : draft.proposedScheduledFor;
    }
    await ref.set(payload);
    created.push({ contentId: ref.id, title: draft.title });
    if (draft.primaryUrl && !seenUrls.includes(draft.primaryUrl)) {
      seenUrls.unshift(draft.primaryUrl);
    }
  }

  for (const ch of result.newChannels || []) {
    const ref = db.collection(CHANNELS_COLLECTION).doc(ch.id);
    const snap = await ref.get();
    if (snap.exists) continue;
    await ref.set({
      ...ch,
      seenUrls: [],
      createdAt: FieldValue ? FieldValue.serverTimestamp() : now,
      updatedAt: FieldValue ? FieldValue.serverTimestamp() : now,
    });
  }

  await db
    .collection(CHANNELS_COLLECTION)
    .doc(channel.id)
    .set(
      {
        lastCheckedAt: FieldValue ? FieldValue.serverTimestamp() : now,
        lastError: result.error || null,
        seenUrls: seenUrls.slice(0, 40),
        updatedAt: FieldValue ? FieldValue.serverTimestamp() : now,
      },
      { merge: true }
    );

  return created;
}

/**
 * Run the diaspora brief channel watch.
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ limit?: number, budgetMs?: number, generate?: Function, FieldValue?: any, Timestamp?: any, now?: Date }} opts
 */
async function runDiasporaBriefWatch(db, opts = {}) {
  const now = opts.now || new Date();
  const limit = Math.min(Number(opts.limit) || 5, 10);
  const deadline = Date.now() + (Number(opts.budgetMs) || 420000);
  const proposedScheduledFor = proposeNextCadenceSlot(now);
  const channels = await ensureChannels(db);
  // Prefer never-checked, then oldest lastCheckedAt.
  const ranked = [...channels].sort((a, b) => {
    const at = a.lastCheckedAt?.toDate?.() || a.lastCheckedAt || null;
    const bt = b.lastCheckedAt?.toDate?.() || b.lastCheckedAt || null;
    if (!at && !bt) return 0;
    if (!at) return -1;
    if (!bt) return 1;
    return new Date(at).getTime() - new Date(bt).getTime();
  });
  const picked = ranked.slice(0, limit);
  const summary = {
    channels: picked.length,
    drafts: 0,
    newChannels: 0,
    failed: 0,
    skippedForTime: 0,
    created: [],
  };

  for (const channel of picked) {
    if (Date.now() > deadline) {
      summary.skippedForTime += 1;
      continue;
    }
    const result = await watchChannel(db, channel, {
      generate: opts.generate,
      now,
      proposedScheduledFor,
    });
    if (result.error && !result.drafts.length) {
      summary.failed += 1;
      await db
        .collection(CHANNELS_COLLECTION)
        .doc(channel.id)
        .set(
          {
            lastCheckedAt: opts.FieldValue
              ? opts.FieldValue.serverTimestamp()
              : now,
            lastError: result.error,
            updatedAt: opts.FieldValue
              ? opts.FieldValue.serverTimestamp()
              : now,
          },
          { merge: true }
        );
      continue;
    }
    const created = await persistWatchResults(db, channel, result, opts);
    summary.drafts += created.length;
    summary.newChannels += (result.newChannels || []).length;
    summary.created.push(...created);
  }

  if (summary.created.length) {
    await notifyNewDrafts(db, summary.created);
  }
  return summary;
}

module.exports = {
  CHANNELS_COLLECTION,
  BRIEFINGS_COLLECTION,
  DEFAULT_CHANNELS,
  MANUAL_WATCH_COOLDOWN_MS,
  MAX_DRAFTS_PER_RUN,
  buildWatchPrompt,
  normalizeWatchItem,
  normalizeNewChannel,
  verifyCitations,
  ensureChannels,
  watchChannel,
  persistWatchResults,
  runDiasporaBriefWatch,
  proposeNextCadenceSlot,
};
