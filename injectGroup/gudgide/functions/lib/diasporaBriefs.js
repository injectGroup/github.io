/**
 * Diaspora Lounge briefs — pure decisions + body assembly.
 * Why: staff-approved shared news openers dual-posted to both Lounges;
 * App Store gate needs citations for policy tags, clear AI labeling, withdraw.
 */

const crypto = require("crypto");

const LOUNGE_ROOMS = ["uk_general", "ng_general"];
const KIND = "news_discussion";
const MESSAGE_KIND = "diaspora_brief";
const STATUSES = new Set([
  "draft",
  "approved",
  "published",
  "withdrawn",
  "dismissed",
]);

/** Target publish weekdays (UTC): Mon=1, Wed=3, Fri=5. */
const CADENCE_WEEKDAYS = Object.freeze([1, 3, 5]);
const CADENCE_HOUR_UTC = 8;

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
 * Next Mon/Wed/Fri 08:00 UTC at or after `now` (exclusive of "now" when on the
 * hour already past — always the next future slot so approve never schedules
 * an immediate past tick).
 * @param {Date} [now]
 * @returns {Date}
 */
function proposeNextCadenceSlot(now = new Date()) {
  const base = now instanceof Date ? new Date(now.getTime()) : new Date();
  if (Number.isNaN(base.getTime())) {
    return proposeNextCadenceSlot(new Date());
  }
  // Start searching from the next whole minute so a tick at exactly 08:00
  // still lands on a future slot when called mid-publish.
  const cursor = new Date(base.getTime() + 60 * 1000);
  cursor.setUTCSeconds(0, 0);
  for (let i = 0; i < 14; i += 1) {
    const day = new Date(
      Date.UTC(
        cursor.getUTCFullYear(),
        cursor.getUTCMonth(),
        cursor.getUTCDate() + i,
        CADENCE_HOUR_UTC,
        0,
        0,
        0
      )
    );
    const weekday = day.getUTCDay(); // 0 Sun … 6 Sat
    if (!CADENCE_WEEKDAYS.includes(weekday)) continue;
    if (day.getTime() > base.getTime()) return day;
  }
  // Fallback: one week out Monday 08:00 UTC
  const fallback = new Date(base.getTime() + 7 * 24 * 60 * 60 * 1000);
  fallback.setUTCHours(CADENCE_HOUR_UTC, 0, 0, 0);
  return fallback;
}

/**
 * Stable fingerprint for a primary source URL (dedupe AI drafts).
 * @param {string} url
 */
function sourceFingerprint(url) {
  const raw = String(url || "")
    .trim()
    .toLowerCase()
    .replace(/\/+$/, "");
  if (!raw) return "";
  return crypto.createHash("sha256").update(raw).digest("hex").slice(0, 32);
}

/**
 * Coerce Firestore Timestamp / Date / string into a Date or null.
 * @param {unknown} value
 * @returns {Date|null}
 */
function coerceScheduleDate(value) {
  if (!value) return null;
  if (typeof value.toDate === "function") {
    const d = value.toDate();
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (value instanceof Date) {
    return Number.isNaN(value.getTime()) ? null : value;
  }
  const d = new Date(value);
  return Number.isNaN(d.getTime()) ? null : d;
}

/**
 * @param {object} brief
 * @param {string} actorUid
 * @param {{ now?: Date }} [opts]
 */
function applyApprove(brief, actorUid, opts = {}) {
  if (
    !brief ||
    brief.status === "published" ||
    brief.status === "withdrawn" ||
    brief.status === "dismissed"
  ) {
    return {
      ok: false,
      error: "Cannot approve a published, withdrawn, or dismissed brief",
    };
  }
  const citeCheck = validateCitationsForTags(brief);
  if (!citeCheck.ok) return citeCheck;
  const now = opts.now instanceof Date ? opts.now : new Date();
  let scheduledFor = coerceScheduleDate(brief.scheduledFor);
  if (!scheduledFor) {
    scheduledFor =
      coerceScheduleDate(brief.proposedScheduledFor) ||
      proposeNextCadenceSlot(now);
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
      scheduledFor,
      scheduleSource: brief.scheduledFor
        ? "staff"
        : brief.proposedScheduledFor
          ? "ai_proposed"
          : "ai_cadence",
    },
  };
}

/**
 * Staff dismiss an AI draft (never published).
 * @param {object} brief
 * @param {string} actorUid
 */
function applyDismiss(brief, actorUid) {
  if (!brief || brief.status !== "draft") {
    return { ok: false, error: "Only drafts can be dismissed" };
  }
  return {
    ok: true,
    fields: {
      status: "dismissed",
      dismissedBy: String(actorUid || "").trim(),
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
  CADENCE_WEEKDAYS,
  CADENCE_HOUR_UTC,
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
  applyDismiss,
  proposeNextCadenceSlot,
  sourceFingerprint,
  coerceScheduleDate,
};
