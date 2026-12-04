/**
 * Community chat @mentions → in-app alert for each mentioned member.
 * Why: @handles were suggestion-only; durable alerts need client-stamped
 * `mentions: [uid]` plus the same createUserNotification path as replies.
 */

const { buildPersonPresentation } = require("./notificationPresentation");

const AI_AUTHOR_ID = "gudgide_ai";
const SNIPPET_MAX = 90;
const MENTION_NOTIFICATION_TYPE = "chat_mention";
const MENTION_DEEP_LINK = "chat.home";
const MAX_MENTIONS = 5;

/**
 * @param {unknown} raw
 * @param {{ authorId?: string }} opts
 * @returns {string[]}
 */
function sanitizeMentionUids(raw, opts = {}) {
  const authorId = String(opts.authorId || "").trim();
  if (!Array.isArray(raw)) return [];
  const seen = new Set();
  const out = [];
  for (const item of raw) {
    const uid = String(item || "").trim();
    if (!uid || uid.length > 128 || uid.includes("/")) continue;
    if (uid === authorId || uid === AI_AUTHOR_ID) continue;
    if (seen.has(uid)) continue;
    seen.add(uid);
    out.push(uid);
    if (out.length >= MAX_MENTIONS) break;
  }
  return out;
}

/**
 * @param {object} message newly created chat message data
 * @returns {{ uids: string[], reason?: string }}
 */
function decideMentionNotifications(message) {
  if (!message || typeof message !== "object") {
    return { uids: [], reason: "no_message" };
  }
  if (message.fromAi || message.isSystem) {
    return { uids: [], reason: "automated" };
  }
  const authorId = String(message.authorId || "").trim();
  if (!authorId) return { uids: [], reason: "no_author" };
  const uids = sanitizeMentionUids(message.mentions, { authorId });
  if (uids.length === 0) return { uids: [], reason: "no_mentions" };
  return { uids };
}

function snippetOf(text) {
  const flat = String(text || "").replace(/\s+/g, " ").trim();
  if (flat.length <= SNIPPET_MAX) return flat;
  return `${flat.slice(0, SNIPPET_MAX - 1).trimEnd()}…`;
}

/**
 * Notification fields for `createUserNotification` (one call per mentioned uid).
 * Why: WhatsApp-style — sender name as title, message snippet as body, actor
 * photo for closed-app FCM / inbox avatar.
 * @param {{ roomId: string, messageId: string, message: object, uid: string }} args
 */
function buildMentionNotification({ roomId, messageId, message, uid }) {
  const tag = message?.authorNametag || {};
  const presentation = buildPersonPresentation({
    displayName: tag.displayName,
    photoUrl: tag.photoUrl,
    uid: message?.authorId,
    body: snippetOf(message?.text),
    kind: "mention",
  });
  return {
    type: MENTION_NOTIFICATION_TYPE,
    title: presentation.title,
    body: presentation.body,
    deepLink: MENTION_DEEP_LINK,
    // Why: per-recipient sourceId so the same message can alert multiple people.
    sourceId: `chat_mention_${roomId}_${messageId}_${uid}`,
    target: { roomId, messageId },
    actor: presentation.actor,
    channelKind: presentation.channelKind,
    imageUrl: presentation.imageUrl,
  };
}

module.exports = {
  AI_AUTHOR_ID,
  MENTION_NOTIFICATION_TYPE,
  MENTION_DEEP_LINK,
  MAX_MENTIONS,
  sanitizeMentionUids,
  decideMentionNotifications,
  buildMentionNotification,
  snippetOf,
};
