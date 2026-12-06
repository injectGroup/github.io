/**
 * Staff messages in a member's Private AI (`pai_{uid}`) → in-app + FCM alert.
 * Why: StaffPrivateAiScreen posts plain messages (no replyTo), so the community
 * reply trigger never fires. This path owns PAI team-reply alerts.
 */

const { buildPersonPresentation } = require("./notificationPresentation");

const SNIPPET_MAX = 90;
const STAFF_PRIVATE_AI_TYPE = "chat_reply";
const STAFF_PRIVATE_AI_DEEP_LINK = "chat.home";
const PRIVATE_AI_ROOM_RE = /^pai_[A-Za-z0-9]+$/;

/**
 * @param {string} roomId
 * @returns {string|null} owner uid, or null when not a Private AI room
 */
function privateAiOwnerUid(roomId) {
  const id = String(roomId || "").trim();
  if (!PRIVATE_AI_ROOM_RE.test(id)) return null;
  return id.slice("pai_".length);
}

function snippetOf(text) {
  const flat = String(text || "").replace(/\s+/g, " ").trim();
  if (flat.length <= SNIPPET_MAX) return flat;
  return `${flat.slice(0, SNIPPET_MAX - 1).trimEnd()}…`;
}

/**
 * @param {object} args
 * @param {string} args.roomId
 * @param {object} args.message newly created chat message
 * @param {boolean} args.authorIsStaff server-resolved staff/superAdmin
 * @returns {{ notify: boolean, reason?: string, uid?: string }}
 */
function decideStaffPrivateAiNotification({ roomId, message, authorIsStaff }) {
  const ownerUid = privateAiOwnerUid(roomId);
  if (!ownerUid) return { notify: false, reason: "not_private_ai" };
  if (message?.fromAi || message?.isSystem) {
    return { notify: false, reason: "automated" };
  }
  const authorId = String(message?.authorId || "").trim();
  if (!authorId) return { notify: false, reason: "no_author" };
  if (authorId === ownerUid) {
    return { notify: false, reason: "owner_message" };
  }
  if (!authorIsStaff) {
    return { notify: false, reason: "not_staff" };
  }
  const text = String(message?.text || "").trim();
  if (!text) return { notify: false, reason: "empty_text" };
  return { notify: true, uid: ownerUid };
}

/**
 * Notification fields for `createUserNotification`.
 * Reuses chat_reply so the client opens the PAI room via target.
 * @param {{ roomId: string, messageId: string, message: object }} args
 */
function buildStaffPrivateAiNotification({ roomId, messageId, message }) {
  const tag = message?.authorNametag || {};
  const presentation = buildPersonPresentation({
    displayName: tag.displayName || "gudgide team",
    photoUrl: tag.photoUrl,
    uid: message?.authorId,
    body: snippetOf(message?.text),
    kind: "reply",
  });
  return {
    type: STAFF_PRIVATE_AI_TYPE,
    title: presentation.title,
    body: presentation.body,
    deepLink: STAFF_PRIVATE_AI_DEEP_LINK,
    sourceId: `staff_pai_${roomId}_${messageId}`,
    target: { roomId, messageId },
    actor: presentation.actor,
    channelKind: presentation.channelKind,
    imageUrl: presentation.imageUrl,
  };
}

module.exports = {
  STAFF_PRIVATE_AI_TYPE,
  STAFF_PRIVATE_AI_DEEP_LINK,
  privateAiOwnerUid,
  decideStaffPrivateAiNotification,
  buildStaffPrivateAiNotification,
  snippetOf,
};
