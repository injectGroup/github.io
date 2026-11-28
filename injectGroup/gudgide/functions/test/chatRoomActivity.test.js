const { test } = require("node:test");
const assert = require("node:assert/strict");
const {
  roomActivityFromMessage,
  roomIsUnread,
  roomUnreadCount,
} = require("../lib/chatRoomActivity");

test("roomActivityFromMessage stamps author and timestamp", () => {
  const stamp = Symbol("ts");
  const patch = roomActivityFromMessage(
    { authorId: "u1", status: "active" },
    { serverTimestamp: () => stamp },
  );
  assert.equal(patch.lastMessageAuthorId, "u1");
  assert.equal(patch.lastMessageAt, stamp);
  assert.equal(patch.messageCount, undefined);
});

test("roomActivityFromMessage bumps messageCount when increment is provided", () => {
  const patch = roomActivityFromMessage(
    { authorId: "u1", status: "active" },
    {
      serverTimestamp: () => "ts",
      increment: (n) => ({ incr: n }),
    },
  );
  assert.deepEqual(patch.messageCount, { incr: 1 });
});

test("roomActivityFromMessage skips inactive / missing author", () => {
  assert.equal(
    roomActivityFromMessage(
      { authorId: "u1", status: "removed" },
      { serverTimestamp: () => 1 },
    ),
    null,
  );
  assert.equal(
    roomActivityFromMessage({ status: "active" }, { serverTimestamp: () => 1 }),
    null,
  );
});

test("roomIsUnread needs a newer foreign message after a watermark", () => {
  const t0 = new Date("2026-01-01T00:00:00Z");
  const t1 = new Date("2026-01-01T01:00:00Z");
  assert.equal(
    roomIsUnread({
      lastMessageAt: t1,
      lastMessageAuthorId: "peer",
      lastReadAt: t0,
      viewerUid: "me",
    }),
    true,
  );
  assert.equal(
    roomIsUnread({
      lastMessageAt: t1,
      lastMessageAuthorId: "me",
      lastReadAt: t0,
      viewerUid: "me",
    }),
    false,
  );
  assert.equal(
    roomIsUnread({
      lastMessageAt: t1,
      lastMessageAuthorId: "peer",
      lastReadAt: null,
      viewerUid: "me",
    }),
    false,
  );
});

test("roomUnreadCount uses messageCount delta and falls back to 1", () => {
  const t0 = new Date("2026-01-01T00:00:00Z");
  const t1 = new Date("2026-01-01T01:00:00Z");
  assert.equal(
    roomUnreadCount({
      lastMessageAt: t1,
      lastMessageAuthorId: "peer",
      lastReadAt: t0,
      viewerUid: "me",
      messageCount: 12,
      lastReadMessageCount: 10,
    }),
    2,
  );
  assert.equal(
    roomUnreadCount({
      lastMessageAt: t1,
      lastMessageAuthorId: "peer",
      lastReadAt: t0,
      viewerUid: "me",
    }),
    1,
  );
  assert.equal(
    roomUnreadCount({
      lastMessageAt: t1,
      lastMessageAuthorId: "peer",
      lastReadAt: t0,
      viewerUid: "me",
      messageCount: 12,
      lastReadMessageCount: 12,
    }),
    0,
    "seq caught up clears sticky 1",
  );
  assert.equal(
    roomUnreadCount({
      lastMessageAt: t1,
      lastMessageAuthorId: "me",
      lastReadAt: t0,
      viewerUid: "me",
      messageCount: 12,
      lastReadMessageCount: 10,
    }),
    0,
  );
});
