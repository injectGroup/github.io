/**
 * Room activity stamp for Chat-tab unread badges.
 * Why: keep lastMessageAt on the room doc so clients do not poll every message
 * subcollection; pure helpers stay unit-testable.
 */

/**
 * Fields to merge onto `chatRooms/{roomId}` when a message is created.
 * @param {object} message message document data
 * @param {{ serverTimestamp: Function, increment?: Function }} deps
 * @returns {object|null}
 */
function roomActivityFromMessage(message, { serverTimestamp, increment }) {
  if (!message || typeof message !== "object") return null;
  const authorId = String(message.authorId || "").trim();
  if (!authorId) return null;
  // Why: soft-deleted / moderated rows should not keep the room "hot".
  const status = String(message.status || "active").trim() || "active";
  if (status !== "active") return null;
  const patch = {
    lastMessageAt: serverTimestamp(),
    lastMessageAuthorId: authorId.slice(0, 128),
  };
  // Why: per-room red pills need a counter, not only a boolean unread flag.
  if (typeof increment === "function") {
    patch.messageCount = increment(1);
  }
  return patch;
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

/**
 * Unread message count for a room pill (capped at 99). Returns 0 when not unread.
 * Falls back to 1 when the room is unread but messageCount is not backfilled yet.
 */
function roomUnreadCount({
  lastMessageAt,
  lastMessageAuthorId,
  lastReadAt,
  viewerUid,
  messageCount,
  lastReadMessageCount,
}) {
  if (
    !roomIsUnread({
      lastMessageAt,
      lastMessageAuthorId,
      lastReadAt,
      viewerUid,
    })
  ) {
    return 0;
  }
  const total = Number(messageCount);
  const readThrough = Number(lastReadMessageCount);
  if (Number.isFinite(total) && Number.isFinite(readThrough)) {
    const delta = Math.floor(total) - Math.floor(readThrough);
    // Why: seq caught up ⇒ read even if timestamps disagree slightly.
    // Returning 1 here left sticky unread pills after mark-read.
    if (delta <= 0) return 0;
    return Math.min(99, delta);
  }
  return 1;
}

module.exports = {
  roomActivityFromMessage,
  roomIsUnread,
  roomUnreadCount,
};
