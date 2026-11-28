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

/**
 * Every UTC calendar day may carry at most one brief (stretched queue).
 * Kept as an export for callers; proposal no longer filters by weekday.
 */
const CADENCE_WEEKDAYS = Object.freeze([0, 1, 2, 3, 4, 5, 6]);
/**
 * Cadence window midpoints (UTC hours): morning + after-work.
 * One hour is chosen per day (see hourForCadenceDay) so the queue
 * stretches one brief per day, not two on the same day.
 */
const CADENCE_HOURS_UTC = Object.freeze([8, 18]);
/** @deprecated Prefer CADENCE_HOURS_UTC[0] — kept for callers expecting morning. */
const CADENCE_HOUR_UTC = CADENCE_HOURS_UTC[0];
/**
 * Publish safety net: ~20h so two briefs cannot land the same day even if
 * schedule math races. Primary spacing is one occupied calendar day.
 */
const PUBLISH_STAGGER_MS = 20 * 60 * 60 * 1000;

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
 * UTC calendar day key — one brief max per day.
 * @param {Date} d
 * @returns {string}
 */
function cadenceDayKey(d) {
  if (!(d instanceof Date) || Number.isNaN(d.getTime())) return "";
  const y = d.getUTCFullYear();
  const m = String(d.getUTCMonth() + 1).padStart(2, "0");
  const day = String(d.getUTCDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

/**
 * Stable key for a cadence window (UTC calendar day + hour).
 * @param {Date} d
 * @returns {string}
 */
function cadenceSlotKey(d) {
  if (!(d instanceof Date) || Number.isNaN(d.getTime())) return "";
  const h = String(d.getUTCHours()).padStart(2, "0");
  return `${cadenceDayKey(d)}T${h}`;
}

/**
 * Preferred hour for a calendar day: Mon/Wed/Fri morning, else evening.
 * @param {Date} d
 * @returns {number}
 */
function hourForCadenceDay(d) {
  const wd = d.getUTCDay(); // 0 Sun … 6 Sat
  if (wd === 1 || wd === 3 || wd === 5) return CADENCE_HOURS_UTC[0];
  return CADENCE_HOURS_UTC[1];
}

/**
 * Whether `slot`'s calendar day already has a brief.
 * @param {Date} slot
 * @param {Date[]} occupied
 */
function isCadenceSlotOccupied(slot, occupied) {
  const key = cadenceDayKey(slot);
  if (!key) return false;
  for (const o of occupied || []) {
    if (cadenceDayKey(o) === key) return true;
  }
  return false;
}

/**
 * First usable publish time on a UTC calendar day after `base`.
 * Prefers that day's rhythm hour; if past, tries the other window same day.
 * @param {number} year
 * @param {number} month
 * @param {number} date
 * @param {Date} base
 * @returns {Date|null}
 */
function firstOpenTimeOnDay(year, month, date, base) {
  const probe = new Date(Date.UTC(year, month, date, 12, 0, 0, 0));
  const preferred = hourForCadenceDay(probe);
  const other =
    preferred === CADENCE_HOURS_UTC[0]
      ? CADENCE_HOURS_UTC[1]
      : CADENCE_HOURS_UTC[0];
  for (const hour of [preferred, other]) {
    const slot = new Date(Date.UTC(year, month, date, hour, 0, 0, 0));
    if (slot.getTime() > base.getTime()) return slot;
  }
  return null;
}

/**
 * Next free calendar day after `now` (one brief per day).
 * Skips days listed in `opts.occupied`. Alternates morning/evening by weekday.
 * @param {Date} [now]
 * @param {{ occupied?: Date[] }} [opts]
 * @returns {Date}
 */
function proposeNextCadenceSlot(now = new Date(), opts = {}) {
  const base = now instanceof Date ? new Date(now.getTime()) : new Date();
  if (Number.isNaN(base.getTime())) {
    return proposeNextCadenceSlot(new Date(), opts);
  }
  const occupied = Array.isArray(opts.occupied) ? opts.occupied : [];
  // Start from the next whole minute so a tick at exactly a slot still advances.
  const cursor = new Date(base.getTime() + 60 * 1000);
  cursor.setUTCSeconds(0, 0);
  for (let i = 0; i < 60; i += 1) {
    const y = cursor.getUTCFullYear();
    const m = cursor.getUTCMonth();
    const d = cursor.getUTCDate() + i;
    const probe = new Date(Date.UTC(y, m, d, 12, 0, 0, 0));
    if (isCadenceSlotOccupied(probe, occupied)) continue;
    const slot = firstOpenTimeOnDay(
      probe.getUTCFullYear(),
      probe.getUTCMonth(),
      probe.getUTCDate(),
      base
    );
    if (slot) return slot;
  }
  // Fallback: two months out morning
  const fallback = new Date(base.getTime() + 60 * 24 * 60 * 60 * 1000);
  fallback.setUTCHours(CADENCE_HOURS_UTC[0], 0, 0, 0);
  return fallback;
}

/**
 * At most one diaspora brief publish every PUBLISH_STAGGER_MS.
 * @param {{ lastBriefAt?: Date|null, now?: Date, staggerMs?: number }} args
 * @returns {{ allow: true } | { allow: false, reason: string, retryAfter: Date }}
 */
function decidePublishStagger(args = {}) {
  const now = args.now instanceof Date ? args.now : new Date();
  const staggerMs =
    typeof args.staggerMs === "number" && args.staggerMs > 0
      ? args.staggerMs
      : PUBLISH_STAGGER_MS;
  const last = args.lastBriefAt;
  if (!last) return { allow: true };
  const lastDate = last instanceof Date ? last : new Date(last);
  if (Number.isNaN(lastDate.getTime())) return { allow: true };
  const elapsed = now.getTime() - lastDate.getTime();
  if (elapsed < staggerMs) {
    return {
      allow: false,
      reason: "stagger",
      retryAfter: new Date(lastDate.getTime() + staggerMs),
    };
  }
  return { allow: true };
}

/**
 * Next free cadence window at or after the stagger retry floor.
 * @param {Date} retryAfter
 * @param {{ occupied?: Date[], now?: Date }} [opts]
 */
function proposeSlotAfterStagger(retryAfter, opts = {}) {
  const now = opts.now instanceof Date ? opts.now : new Date();
  const floor =
    retryAfter instanceof Date && !Number.isNaN(retryAfter.getTime())
      ? retryAfter
      : now;
  const base = floor.getTime() > now.getTime() ? floor : now;
  return proposeNextCadenceSlot(base, { occupied: opts.occupied });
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
  const occupied = Array.isArray(opts.occupiedSlots) ? opts.occupiedSlots : [];
  let scheduledFor = coerceScheduleDate(brief.scheduledFor);
  let scheduleSource = "staff";
  if (!scheduledFor) {
    const proposed = coerceScheduleDate(brief.proposedScheduledFor);
    // Why: AI drafts often share one proposed day; approve stretches the
    // queue one brief per calendar day so Lounges always have a daily opener.
    if (proposed && !isCadenceSlotOccupied(proposed, occupied)) {
      scheduledFor = proposed;
      scheduleSource = "ai_proposed";
    } else {
      scheduledFor = proposeNextCadenceSlot(now, { occupied });
      scheduleSource = "ai_cadence";
    }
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
      scheduleSource,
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
  CADENCE_HOURS_UTC,
  PUBLISH_STAGGER_MS,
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
  cadenceDayKey,
  cadenceSlotKey,
  hourForCadenceDay,
  isCadenceSlotOccupied,
  decidePublishStagger,
  proposeSlotAfterStagger,
  sourceFingerprint,
  coerceScheduleDate,
};
