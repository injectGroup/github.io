/**
 * Community chat direct replies → in-app alert for the replied-to member.
 * Why: pure decisions live here so the Firestore trigger stays a thin wrapper
 * and the rules (no self / AI / deleted alerts) are unit-testable.
 */

const { buildPersonPresentation } = require("./notificationPresentation");

const AI_AUTHOR_ID = "gudgide_ai";
const SNIPPET_MAX = 90;
const REPLY_NOTIFICATION_TYPE = "chat_reply";
const REPLY_DEEP_LINK = "chat.home";

/**
 * Message id the reply points at, or null when the doc is not a reply.
 * @param {object} replyDoc data of the newly created message
 */
function replyTargetId(replyDoc) {
  const id = String(replyDoc?.replyTo?.messageId || "").trim();
  // Firestore doc ids cannot contain "/" — reject so a crafted id cannot walk paths.
  if (!id || id.includes("/") || id.length > 120) return null;
  return id;
}

/**
 * Thread root to increment replyCount on, or null when this is not a
 * one-level thread reply (plain quote replies do not bump the counter).
 * @param {object} replyDoc data of the newly created message
 */
function threadRootIdForCount(replyDoc) {
  const id = String(replyDoc?.threadRootId || "").trim();
  if (!id || id.includes("/") || id.length > 120) return null;
  return id;
}

/**
 * @param {object} args
 * @param {object} args.reply data of the new reply message
 * @param {object|null} args.parent data of the message being replied to
 * @returns {{ notify: boolean, reason?: string, uid?: string }}
 */
function decideReplyNotification({ reply, parent }) {
  const replierId = String(reply?.authorId || "").trim();
  if (!replierId) return { notify: false, reason: "no_replier" };
  if (reply?.fromAi || reply?.isSystem) {
    return { notify: false, reason: "automated_reply" };
  }
  if (!parent) return { notify: false, reason: "parent_missing" };
  if (parent.status && parent.status !== "active") {
    return { notify: false, reason: "parent_inactive" };
  }
  if (parent.fromAi || parent.isSystem) {
    return { notify: false, reason: "parent_automated" };
  }
  const parentAuthorId = String(parent.authorId || "").trim();
  if (!parentAuthorId || parentAuthorId === AI_AUTHOR_ID) {
    return { notify: false, reason: "parent_no_member_author" };
  }
  if (parentAuthorId === replierId) {
    return { notify: false, reason: "self_reply" };
  }
  return { notify: true, uid: parentAuthorId };
}

function snippetOf(text) {
  const flat = String(text || "").replace(/\s+/g, " ").trim();
  if (flat.length <= SNIPPET_MAX) return flat;
  return `${flat.slice(0, SNIPPET_MAX - 1).trimEnd()}…`;
}

/**
 * Notification fields for `createUserNotification`.
 * Why: WhatsApp-style OS banner — title is the sender name, body is the reply
 * text, actor carries the HTTPS avatar for FCM / inbox UI.
 * @param {{ roomId: string, messageId: string, reply: object }} args
 */
function buildReplyNotification({ roomId, messageId, reply }) {
  const tag = reply?.authorNametag || {};
  const presentation = buildPersonPresentation({
    displayName: tag.displayName,
    photoUrl: tag.photoUrl,
    uid: reply?.authorId,
    body: snippetOf(reply?.text),
    kind: "reply",
  });
  return {
    type: REPLY_NOTIFICATION_TYPE,
    title: presentation.title,
    body: presentation.body,
    deepLink: REPLY_DEEP_LINK,
    sourceId: `chat_reply_${roomId}_${messageId}`,
    // Why: lets the alert open the room and scroll to this exact reply.
    target: { roomId, messageId },
    actor: presentation.actor,
    channelKind: presentation.channelKind,
    imageUrl: presentation.imageUrl,
  };
}

module.exports = {
  AI_AUTHOR_ID,
  REPLY_NOTIFICATION_TYPE,
  REPLY_DEEP_LINK,
  buildReplyNotification,
  decideReplyNotification,
  replyTargetId,
  threadRootIdForCount,
  snippetOf,
};
