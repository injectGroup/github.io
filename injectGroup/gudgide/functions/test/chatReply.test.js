const test = require("node:test");
const assert = require("node:assert/strict");
const {
  buildReplyNotification,
  decideReplyNotification,
  replyTargetId,
  threadRootIdForCount,
  snippetOf,
} = require("../lib/chatReply");

const parent = { authorId: "alice", status: "active", text: "Where do I get a TB test?" };
const reply = {
  authorId: "bob",
  text: "Use an approved clinic from the GOV.UK list.",
  authorNametag: { displayName: "Bob" },
  replyTo: { messageId: "m1" },
};

test("replyTargetId reads a plain message id and rejects path-like ids", () => {
  assert.equal(replyTargetId(reply), "m1");
  assert.equal(replyTargetId({ replyTo: { messageId: "a/b" } }), null);
  assert.equal(replyTargetId({ replyTo: {} }), null);
  assert.equal(replyTargetId({}), null);
});

test("threadRootIdForCount only accepts safe thread roots", () => {
  assert.equal(threadRootIdForCount({ threadRootId: "root1" }), "root1");
  assert.equal(threadRootIdForCount({ threadRootId: "a/b" }), null);
  assert.equal(threadRootIdForCount({ replyTo: { messageId: "m1" } }), null);
  assert.equal(threadRootIdForCount({}), null);
});

test("notifies the parent author when another member replies", () => {
  assert.deepEqual(decideReplyNotification({ reply, parent }), {
    notify: true,
    uid: "alice",
  });
});

test("never notifies for self replies", () => {
  const d = decideReplyNotification({ reply: { ...reply, authorId: "alice" }, parent });
  assert.equal(d.notify, false);
  assert.equal(d.reason, "self_reply");
});

test("never notifies when the parent is the AI guide or a system message", () => {
  assert.equal(
    decideReplyNotification({ reply, parent: { ...parent, authorId: "gudgide_ai" } }).notify,
    false
  );
  assert.equal(
    decideReplyNotification({ reply, parent: { ...parent, fromAi: true } }).notify,
    false
  );
  assert.equal(
    decideReplyNotification({ reply, parent: { ...parent, isSystem: true } }).notify,
    false
  );
});

test("skips missing or removed parents and automated replies", () => {
  assert.equal(decideReplyNotification({ reply, parent: null }).reason, "parent_missing");
  assert.equal(
    decideReplyNotification({ reply, parent: { ...parent, status: "removed" } }).reason,
    "parent_inactive"
  );
  assert.equal(
    decideReplyNotification({ reply: { ...reply, fromAi: true }, parent }).reason,
    "automated_reply"
  );
});

test("notification is WhatsApp-style (name title + body + actor) and idempotent", () => {
  const n = buildReplyNotification({
    roomId: "uk_launchpad",
    messageId: "r9",
    reply: {
      ...reply,
      authorNametag: {
        displayName: "Bob",
        photoUrl: "https://cdn.example.com/bob.jpg",
      },
    },
  });
  assert.equal(n.type, "chat_reply");
  assert.equal(n.title, "Bob");
  assert.match(n.body, /approved clinic/);
  assert.equal(n.deepLink, "chat.home");
  assert.equal(n.sourceId, "chat_reply_uk_launchpad_r9");
  assert.deepEqual(n.target, { roomId: "uk_launchpad", messageId: "r9" });
  assert.equal(n.actor.displayName, "Bob");
  assert.equal(n.actor.photoUrl, "https://cdn.example.com/bob.jpg");
  assert.equal(n.channelKind, "message");
  assert.equal(n.imageUrl, "https://cdn.example.com/bob.jpg");
});

test("long replies are shortened and nameless authors fall back to 'A member'", () => {
  assert.ok(snippetOf("x".repeat(500)).length <= 90);
  const n = buildReplyNotification({
    roomId: "r",
    messageId: "m",
    reply: { text: "hi" },
  });
  assert.equal(n.title, "A member");
});
