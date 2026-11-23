/**
 * Room activity stamp for Chat-tab unread badges.
 * Why: keep lastMessageAt on the room doc so clients do not poll every message
 * subcollection; pure helpers stay unit-testable.
 */

/**
 * Fields to merge onto `chatRooms/{roomId}` when a message is created.
 * @param {object} message message document data
 * @returns {{ lastMessageAt: FirebaseFirestore.FieldValue|Date|object, lastMessageAuthorId: string }|null}
 */
function roomActivityFromMessage(message, { serverTimestamp }) {
  if (!message || typeof message !== "object") return null;
  const authorId = String(message.authorId || "").trim();
  if (!authorId) return null;
  // Why: soft-deleted / moderated rows should not keep the room "hot".
  const status = String(message.status || "active").trim() || "active";
  if (status !== "active") return null;
  return {
    lastMessageAt: serverTimestamp(),
    lastMessageAuthorId: authorId.slice(0, 128),
  };
}

/**
 * Whether a room should count toward the Chat tab badge for this viewer.
 */
function roomIsUnread({
  lastMessageAt,
  lastMessageAuthorId,
  lastReadAt,
  viewerUid,
}) {
  if (!lastMessageAt || !lastReadAt) return false;
  const messageMs =
    typeof lastMessageAt.toMillis === "function"
      ? lastMessageAt.toMillis()
      : lastMessageAt instanceof Date
        ? lastMessageAt.getTime()
        : Number(lastMessageAt);
  const readMs =
    typeof lastReadAt.toMillis === "function"
      ? lastReadAt.toMillis()
      : lastReadAt instanceof Date
        ? lastReadAt.getTime()
        : Number(lastReadAt);
  if (!Number.isFinite(messageMs) || !Number.isFinite(readMs)) return false;
  if (messageMs <= readMs) return false;
  const author = String(lastMessageAuthorId || "").trim();
  const self = String(viewerUid || "").trim();
  if (author && self && author === self) return false;
  return true;
}

module.exports = {
  roomActivityFromMessage,
  roomIsUnread,
};
