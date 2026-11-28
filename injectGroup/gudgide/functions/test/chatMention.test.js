const test = require("node:test");
const assert = require("node:assert/strict");
const {
  buildMentionNotification,
  decideMentionNotifications,
  sanitizeMentionUids,
  snippetOf,
} = require("../lib/chatMention");

const message = {
  authorId: "bob",
  text: "@Alice can you share the TB clinic link?",
  authorNametag: { displayName: "Bob" },
  mentions: ["alice", "bob", "gudgide_ai", "alice", "a/b"],
};

test("sanitizeMentionUids drops self, AI, path-like ids and duplicates", () => {
  assert.deepEqual(sanitizeMentionUids(message.mentions, { authorId: "bob" }), [
    "alice",
  ]);
});

test("decideMentionNotifications returns unique mentioned members", () => {
  assert.deepEqual(decideMentionNotifications(message), { uids: ["alice"] });
});

test("skips automated posts and empty mention lists", () => {
  assert.equal(
    decideMentionNotifications({ ...message, fromAi: true }).reason,
    "automated",
  );
  assert.equal(
    decideMentionNotifications({ authorId: "bob", mentions: [] }).reason,
    "no_mentions",
  );
});

test("notification names the author and is idempotent per recipient", () => {
  const n = buildMentionNotification({
    roomId: "uk_launchpad",
    messageId: "m9",
    message,
    uid: "alice",
  });
  assert.equal(n.type, "chat_mention");
  assert.equal(n.title, "Bob mentioned you");
  assert.match(n.body, /TB clinic/);
  assert.equal(n.deepLink, "chat.home");
  assert.equal(n.sourceId, "chat_mention_uk_launchpad_m9_alice");
  assert.deepEqual(n.target, { roomId: "uk_launchpad", messageId: "m9" });
});

test("long bodies are shortened", () => {
  assert.ok(snippetOf("x".repeat(500)).length <= 90);
});
