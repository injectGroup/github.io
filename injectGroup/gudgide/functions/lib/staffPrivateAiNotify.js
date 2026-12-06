/**
 * Staff messages in a member's Private AI (`pai_{uid}`) → in-app + FCM alert.
 * Why: StaffPrivateAiScreen posts plain messages (no replyTo), so the community
 * reply trigger never fires. This path owns PAI team-reply alerts.
 *
 * Member replies after staff engagement → Admin Alerts (`adminNotifications`)
 * with deepLink `admin.customer.{uid}.privateAi` (not the staff Chat PAI).
 */

const { buildPersonPresentation } = require("./notificationPresentation");

const SNIPPET_MAX = 90;
const STAFF_PRIVATE_AI_TYPE = "chat_reply";
const STAFF_PRIVATE_AI_DEEP_LINK = "chat.home";
const MEMBER_PRIVATE_AI_ADMIN_TYPE = "private_ai_reply";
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

/**
 * Member posts in their own Private AI after staff has engaged → Admin Alerts.
 * Why: ChatFocus remaps every `pai_*` to the signed-in user’s room, so staff
 * must not get a member `chat.home` deep link; Admin opens StaffPrivateAiScreen.
 * @param {object} args
 * @param {string} args.roomId
 * @param {object} args.message
 * @param {boolean} args.staffEngaged room has staffEngagedAt (or equivalent)
 * @param {boolean} [args.replyParentIsStaff] replyTo parent authored by staff
 * @returns {{ notify: boolean, reason?: string, uid?: string }}
 */
function decideMemberPrivateAiAdminNotification({
  roomId,
  message,
  staffEngaged,
  replyParentIsStaff,
}) {
  const ownerUid = privateAiOwnerUid(roomId);
  if (!ownerUid) return { notify: false, reason: "not_private_ai" };
  if (message?.fromAi || message?.isSystem) {
    return { notify: false, reason: "automated" };
  }
  const authorId = String(message?.authorId || "").trim();
  if (!authorId) return { notify: false, reason: "no_author" };
  if (authorId !== ownerUid) {
    return { notify: false, reason: "not_owner" };
  }
  const text = String(message?.text || "").trim();
  if (!text) return { notify: false, reason: "empty_text" };
  if (!staffEngaged && !replyParentIsStaff) {
    return { notify: false, reason: "staff_not_engaged" };
  }
  return { notify: true, uid: ownerUid };
}

/**
 * Admin Alerts payload for a member Private AI reply.
 * @param {{ roomId: string, messageId: string, message: object, ownerUid: string }} args
 */
function buildMemberPrivateAiAdminNotification({
  roomId,
  messageId,
  message,
  ownerUid,
}) {
  const tag = message?.authorNametag || {};
  const name = String(tag.displayName || "").trim() || "Member";
  const body = snippetOf(message?.text);
  return {
    type: MEMBER_PRIVATE_AI_ADMIN_TYPE,
    title: `${name} replied in Private AI`,
    body,
    deepLink: `admin.customer.${ownerUid}.privateAi`,
    sourceId: `member_pai_${roomId}_${messageId}`,
    priority: "high",
  };
}

module.exports = {
  STAFF_PRIVATE_AI_TYPE,
  STAFF_PRIVATE_AI_DEEP_LINK,
  MEMBER_PRIVATE_AI_ADMIN_TYPE,
  privateAiOwnerUid,
  decideStaffPrivateAiNotification,
  buildStaffPrivateAiNotification,
  decideMemberPrivateAiAdminNotification,
  buildMemberPrivateAiAdminNotification,
  snippetOf,
};
