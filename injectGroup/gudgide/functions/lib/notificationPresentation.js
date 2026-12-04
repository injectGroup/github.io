/**
 * Centralized inbox → OS push presentation.
 * Why: person alerts (reply/mention) should look WhatsApp-like (name + body +
 * avatar URL) from one place, so emitters do not invent title/image rules.
 */

const PERSON_TYPES = new Set(["chat_reply", "chat_mention"]);
const IMAGE_URL_MAX = 2048;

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
 * @returns {boolean}
 */
function isPersonNotificationType(type) {
  return PERSON_TYPES.has(String(type || "").trim());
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
 * @returns {{
 *   title: string,
 *   body: string,
 *   imageUrl: string|null,
 *   channelKind: 'message',
 *   actor: { uid: string|null, displayName: string, photoUrl: string|null }
 * }}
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
    title: displayName,
    body,
    imageUrl: photoUrl,
    channelKind: "message",
    actor: { uid, displayName, photoUrl },
  };
}

/**
 * Resolve channel + image for any inbox type (person or system).
 * @param {object} opts
 * @param {string} opts.type
 * @param {string} [opts.imageUrl]
 * @param {'message'|'system'} [opts.channelKind]
 */
function resolvePushPresentation(opts = {}) {
  const type = String(opts.type || "").trim();
  const person = isPersonNotificationType(type);
  const channelKind =
    opts.channelKind === "message" || opts.channelKind === "system"
      ? opts.channelKind
      : person
        ? "message"
        : "system";
  const imageUrl = sanitizeNotificationImageUrl(opts.imageUrl);
  return {
    channelKind,
    channelId:
      channelKind === "message" ? "gudgide_messages" : "gudgide_system",
    imageUrl: person ? imageUrl : null,
  };
}

module.exports = {
  PERSON_TYPES,
  sanitizeNotificationImageUrl,
  sanitizeNotificationActor,
  isPersonNotificationType,
  buildPersonPresentation,
  resolvePushPresentation,
};
