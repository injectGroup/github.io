/**
 * Centralized inbox → OS push presentation.
 * Why: one place owns person (WhatsApp-like) vs system / news / guide /
 * community families so emitters do not invent lookalike chat banners.
 */

const IMAGE_URL_MAX = 2048;

/** @typedef {'person'|'community'|'guide'|'news'|'system'} NotificationFamily */

const PERSON_TYPES = new Set(["chat_reply", "chat_mention"]);

/** @type {Record<string, NotificationFamily>} */
const TYPE_FAMILY = {
  chat_reply: "person",
  chat_mention: "person",
  reputation: "community",
  badge: "community",
  hitl_status: "guide",
  country_launch: "news",
  journey_task: "system",
  stage_complete: "system",
  dossier_invite: "system",
  workspace_due: "system",
  workspace_missed: "system",
  falling_behind: "system",
  moderation: "system",
  plan_expiring: "system",
  smoke_fcm: "system",
};

/**
 * HTTPS-only image URL safe for FCM / OS large icons.
 * @param {unknown} raw
 * @returns {string|null}
 */
function sanitizeNotificationImageUrl(raw) {
  const url = String(raw || "").trim();
  if (!url || url.length > IMAGE_URL_MAX) return null;
  if (!/^https:\/\//i.test(url)) return null;
  // Why: reject whitespace / control chars that break FCM image fetch.
  if (/[\s<>"']/.test(url)) return null;
  return url;
}

/**
 * @param {unknown} raw
 * @returns {{ uid: string|null, displayName: string, photoUrl: string|null }|null}
 */
function sanitizeNotificationActor(raw) {
  if (!raw || typeof raw !== "object") return null;
  const displayName = String(raw.displayName || "").trim().slice(0, 80);
  if (!displayName) return null;
  const uidRaw = String(raw.uid || "").trim();
  const uid =
    uidRaw && uidRaw.length <= 128 && !uidRaw.includes("/") ? uidRaw : null;
  const photoUrl = sanitizeNotificationImageUrl(raw.photoUrl);
  return { uid, displayName, photoUrl };
}

/**
 * @param {string} type
 * @returns {NotificationFamily}
 */
function resolveNotificationFamily(type) {
  const key = String(type || "").trim();
  if (TYPE_FAMILY[key]) return TYPE_FAMILY[key];
  if (PERSON_TYPES.has(key)) return "person";
  return "system";
}

/**
 * @param {string} type
 * @returns {boolean}
 */
function isPersonNotificationType(type) {
  return resolveNotificationFamily(type) === "person";
}

/**
 * WhatsApp-style OS fields for a person-originated alert.
 * Title = sender name; body = message snippet; optional HTTPS avatar.
 *
 * @param {object} opts
 * @param {string} [opts.displayName]
 * @param {string} [opts.photoUrl]
 * @param {string} [opts.uid]
 * @param {string} [opts.body]
 * @param {'reply'|'mention'|string} [opts.kind]
 */
function buildPersonPresentation(opts = {}) {
  const displayName =
    String(opts.displayName || "").trim().slice(0, 80) || "A member";
  const bodyRaw = String(opts.body || "").trim();
  const body =
    bodyRaw.slice(0, 1000) ||
    (opts.kind === "mention"
      ? "Open community chat to read the message."
      : "Open community chat to read the reply.");
  const photoUrl = sanitizeNotificationImageUrl(opts.photoUrl);
  const uidRaw = String(opts.uid || "").trim();
  const uid =
    uidRaw && uidRaw.length <= 128 && !uidRaw.includes("/") ? uidRaw : null;
  return {
    family: "person",
    title: displayName,
    body,
    imageUrl: photoUrl,
    channelKind: "message",
    actor: { uid, displayName, photoUrl },
  };
}

/**
 * Product / news / guide / community event presentation (not a chat bubble).
 *
 * Rules:
 * - Title = short event headline (area + outcome), never a fake peer name
 * - Body = one plain sentence of what happened / what to do
 * - No peer avatar; news may attach an optional HTTPS hero image
 * - Guide family keeps brand/Guide voice — not MessagingStyle
 *
 * @param {object} opts
 * @param {string} opts.type
 * @param {string} [opts.title]
 * @param {string} [opts.body]
 * @param {string} [opts.imageUrl] news hero only
 */
function buildSystemPresentation(opts = {}) {
  const type = String(opts.type || "").trim();
  const family = resolveNotificationFamily(type);
  const title =
    String(opts.title || "").trim().slice(0, 200) || "gudgide";
  const body = String(opts.body || "").trim().slice(0, 1000);
  const imageUrl =
    family === "news" ? sanitizeNotificationImageUrl(opts.imageUrl) : null;
  return {
    family,
    title,
    body,
    imageUrl,
    channelKind: "system",
    actor: null,
  };
}

/**
 * Resolve channel + image for any inbox type.
 * @param {object} opts
 * @param {string} opts.type
 * @param {string} [opts.imageUrl]
 * @param {'message'|'system'} [opts.channelKind]
 */
function resolvePushPresentation(opts = {}) {
  const type = String(opts.type || "").trim();
  const family = resolveNotificationFamily(type);
  const person = family === "person";
  const news = family === "news";
  const channelKind =
    opts.channelKind === "message" || opts.channelKind === "system"
      ? opts.channelKind
      : person
        ? "message"
        : "system";
  const imageUrl = sanitizeNotificationImageUrl(opts.imageUrl);
  return {
    family,
    channelKind,
    channelId:
      channelKind === "message" ? "gudgide_messages" : "gudgide_system",
    // Why: peer avatar only for person; optional hero only for news broadcasts.
    imageUrl: person || news ? imageUrl : null,
  };
}

module.exports = {
  PERSON_TYPES,
  TYPE_FAMILY,
  sanitizeNotificationImageUrl,
  sanitizeNotificationActor,
  resolveNotificationFamily,
  isPersonNotificationType,
  buildPersonPresentation,
  buildSystemPresentation,
  resolvePushPresentation,
};
