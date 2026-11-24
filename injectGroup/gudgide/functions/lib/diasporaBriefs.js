/**
 * Diaspora Lounge briefs — pure decisions + body assembly.
 * Why: staff-approved shared news openers dual-posted to both Lounges;
 * App Store gate needs citations for policy tags, clear AI labeling, withdraw.
 */

const LOUNGE_ROOMS = ["uk_general", "ng_general"];
const KIND = "news_discussion";
const MESSAGE_KIND = "diaspora_brief";
const STATUSES = new Set(["draft", "approved", "published", "withdrawn"]);

/** Tags that require at least one citation before approve/publish. */
const CITATION_REQUIRED_TAGS = new Set([
  "immigration",
  "visa",
  "policy",
  "passport",
  "consular",
]);

const NOT_LEGAL_ADVICE_LINE =
  "This is general information for discussion — not legal or immigration advice. Check the official source before you act.";

/**
 * @param {unknown} raw
 * @returns {{ title: string, url: string }[]}
 */
function normalizeCitations(raw) {
  if (!Array.isArray(raw)) return [];
  const out = [];
  for (const c of raw) {
    if (!c || typeof c !== "object") continue;
    const title = String(c.title || "Source").trim() || "Source";
    const url = String(c.url || "").trim();
    if (!url) continue;
    out.push({ title, url });
  }
  return out.slice(0, 8);
}

/**
 * @param {unknown} raw
 * @returns {string[]}
 */
function normalizeTags(raw) {
  if (!Array.isArray(raw)) return [];
  const out = [];
  for (const t of raw) {
    const tag = String(t || "")
      .trim()
      .toLowerCase();
    if (!tag || out.includes(tag)) continue;
    out.push(tag);
  }
  return out.slice(0, 12);
}

/**
 * @param {string[]} tags
 * @param {{ title: string, url: string }[]} citations
 */
function tagsRequireCitation(tags) {
  return (tags || []).some((t) => CITATION_REQUIRED_TAGS.has(String(t).toLowerCase()));
}

/**
 * @param {{ tags?: string[], citations?: { title: string, url: string }[] }} brief
 * @returns {{ ok: true } | { ok: false, error: string }}
 */
function validateCitationsForTags(brief) {
  const tags = normalizeTags(brief?.tags);
  const citations = normalizeCitations(brief?.citations);
  if (tagsRequireCitation(tags) && citations.length === 0) {
    return {
      ok: false,
      error:
        "Immigration/policy tags need at least one official source citation before approve.",
    };
  }
  return { ok: true };
}

/**
 * Assemble the Lounge message body from briefing fields.
 * @param {object} brief
 */
function assembleBriefBody(brief) {
  const title = String(brief?.title || "").trim();
  const body = String(brief?.body || "").trim();
  const why = String(brief?.whyItMatters || "").trim();
  const prompt = String(brief?.discussionPrompt || "").trim();
  const notLegal =
    brief?.notLegalAdvice === false ? false : true;

  const parts = ["Diaspora brief"];
  if (title) parts.push(title);
  if (body) parts.push(body);
  if (why) parts.push(`Why it matters for people abroad: ${why}`);
  if (prompt) parts.push(prompt);
  if (notLegal) parts.push(NOT_LEGAL_ADVICE_LINE);
  return parts.join("\n\n").trim();
}

/**
 * Idempotent client id for a room copy of a brief.
 * @param {string} contentId
 * @param {string} roomId
 */
function briefClientId(contentId, roomId) {
  const id = String(contentId || "").trim();
  const room = String(roomId || "").trim();
  return `brief-${id}-${room}`;
}

/**
 * @param {object} brief Firestore briefing doc data
 * @param {Date} now
 * @returns {{ publish: boolean, reason?: string }}
 */
function decidePublishDue(brief, now = new Date()) {
  if (!brief || typeof brief !== "object") {
    return { publish: false, reason: "missing" };
  }
  if (brief.status !== "approved") {
    return { publish: false, reason: "not_approved" };
  }
  if (brief.roomMessageIds && typeof brief.roomMessageIds === "object") {
    const uk = brief.roomMessageIds.uk_general;
    const ng = brief.roomMessageIds.ng_general;
    if (uk && ng) {
      return { publish: false, reason: "already_published" };
    }
  }
  const scheduled = brief.scheduledFor;
  let when = null;
  if (scheduled && typeof scheduled.toDate === "function") {
    when = scheduled.toDate();
  } else if (scheduled instanceof Date) {
    when = scheduled;
  } else if (typeof scheduled === "string" || typeof scheduled === "number") {
    when = new Date(scheduled);
  }
  if (!when || Number.isNaN(when.getTime())) {
    return { publish: false, reason: "no_schedule" };
  }
  if (when.getTime() > now.getTime()) {
    return { publish: false, reason: "not_due" };
  }
  const citeCheck = validateCitationsForTags(brief);
  if (!citeCheck.ok) {
    return { publish: false, reason: "citations_required" };
  }
  const text = assembleBriefBody(brief);
  if (!text || text === "Diaspora brief") {
    return { publish: false, reason: "empty_body" };
  }
  return { publish: true };
}

/**
 * Fields to write on each Lounge message (Admin SDK).
 * @param {object} args
 */
function buildLoungeMessagePayload({
  contentId,
  roomId,
  corridor,
  text,
  citations,
}) {
  const cites = normalizeCitations(citations);
  return {
    authorId: "gudgide_ai",
    text: String(text || "").trim(),
    status: "active",
    clientId: briefClientId(contentId, roomId),
    corridor: corridor || null,
    topic: "general",
    fromAi: true,
    isSystem: false,
    skipAiAudit: true,
    helpfulCount: 0,
    verifiedCount: 0,
    citations: cites,
    appActions: [],
    messageKind: MESSAGE_KIND,
    contentId: String(contentId || "").trim(),
    authorNametag: {
      displayName: "gudgide AI",
      level: 0,
      tier: "member",
      trustScore: 99,
      topBadge: "Guide",
      photoUrl: "",
    },
  };
}

/**
 * Normalize a staff create/update draft payload.
 * @param {object} data
 * @param {string} actorUid
 */
function normalizeDraftInput(data, actorUid) {
  const title = String(data?.title || "").trim();
  const body = String(data?.body || "").trim();
  if (!title || !body) {
    return { ok: false, error: "title and body are required" };
  }
  const tags = normalizeTags(data?.tags);
  const citations = normalizeCitations(data?.citations);
  const whyItMatters = String(data?.whyItMatters || "").trim();
  const discussionPrompt = String(data?.discussionPrompt || "").trim();
  const notLegalAdvice = data?.notLegalAdvice === false ? false : true;
  let scheduledFor = null;
  if (data?.scheduledFor != null) {
    const d = new Date(data.scheduledFor);
    if (Number.isNaN(d.getTime())) {
      return { ok: false, error: "scheduledFor must be a valid date" };
    }
    scheduledFor = d;
  }
  return {
    ok: true,
    fields: {
      title,
      body,
      whyItMatters,
      discussionPrompt,
      tags,
      citations,
      notLegalAdvice,
      kind: KIND,
      status: "draft",
      updatedBy: String(actorUid || "").trim(),
      scheduledFor,
    },
  };
}

/**
 * @param {object} brief
 * @param {string} actorUid
 */
function applyApprove(brief, actorUid) {
  if (!brief || brief.status === "published" || brief.status === "withdrawn") {
    return { ok: false, error: "Cannot approve a published or withdrawn brief" };
  }
  const citeCheck = validateCitationsForTags(brief);
  if (!citeCheck.ok) return citeCheck;
  if (!brief.scheduledFor) {
    return { ok: false, error: "Set scheduledFor before approve" };
  }
  const text = assembleBriefBody(brief);
  if (!text || text === "Diaspora brief") {
    return { ok: false, error: "Brief body is empty" };
  }
  return {
    ok: true,
    fields: {
      status: "approved",
      approvedBy: String(actorUid || "").trim(),
    },
  };
}

module.exports = {
  LOUNGE_ROOMS,
  KIND,
  MESSAGE_KIND,
  STATUSES,
  CITATION_REQUIRED_TAGS,
  NOT_LEGAL_ADVICE_LINE,
  normalizeCitations,
  normalizeTags,
  tagsRequireCitation,
  validateCitationsForTags,
  assembleBriefBody,
  briefClientId,
  decidePublishDue,
  buildLoungeMessagePayload,
  normalizeDraftInput,
  applyApprove,
};
