const test = require("node:test");
const assert = require("node:assert/strict");
const {
  sanitizeNotificationImageUrl,
  sanitizeNotificationActor,
  isPersonNotificationType,
  buildPersonPresentation,
  resolvePushPresentation,
} = require("../lib/notificationPresentation");

test("sanitizeNotificationImageUrl allows https only", () => {
  assert.equal(
    sanitizeNotificationImageUrl("https://cdn.example.com/a.jpg"),
    "https://cdn.example.com/a.jpg",
  );
  assert.equal(sanitizeNotificationImageUrl("http://insecure.example/a.jpg"), null);
  assert.equal(sanitizeNotificationImageUrl("file:///tmp/a.jpg"), null);
  assert.equal(sanitizeNotificationImageUrl("https://x.com/a.jpg?q=1 space"), null);
  assert.equal(sanitizeNotificationImageUrl(""), null);
});

test("sanitizeNotificationActor requires displayName and sanitizes photo", () => {
  assert.equal(sanitizeNotificationActor(null), null);
  assert.equal(sanitizeNotificationActor({ photoUrl: "https://x.com/a.jpg" }), null);
  assert.deepEqual(
    sanitizeNotificationActor({
      uid: "bob",
      displayName: "Bob",
      photoUrl: "https://cdn.example.com/bob.jpg",
    }),
    {
      uid: "bob",
      displayName: "Bob",
      photoUrl: "https://cdn.example.com/bob.jpg",
    },
  );
  assert.equal(
    sanitizeNotificationActor({
      displayName: "Bob",
      photoUrl: "http://bad.example/bob.jpg",
    }).photoUrl,
    null,
  );
});

test("isPersonNotificationType covers reply and mention only", () => {
  assert.equal(isPersonNotificationType("chat_reply"), true);
  assert.equal(isPersonNotificationType("chat_mention"), true);
  assert.equal(isPersonNotificationType("journey_task"), false);
});

test("buildPersonPresentation is WhatsApp-style (name title + body + avatar)", () => {
  const p = buildPersonPresentation({
    displayName: "Bob",
    photoUrl: "https://cdn.example.com/bob.jpg",
    uid: "bob",
    body: "Use an approved clinic.",
    kind: "reply",
  });
  assert.equal(p.title, "Bob");
  assert.equal(p.body, "Use an approved clinic.");
  assert.equal(p.imageUrl, "https://cdn.example.com/bob.jpg");
  assert.equal(p.channelKind, "message");
  assert.deepEqual(p.actor, {
    uid: "bob",
    displayName: "Bob",
    photoUrl: "https://cdn.example.com/bob.jpg",
  });
});

test("buildPersonPresentation falls back when name/body missing", () => {
  const p = buildPersonPresentation({ kind: "mention" });
  assert.equal(p.title, "A member");
  assert.match(p.body, /community chat/);
  assert.equal(p.imageUrl, null);
});

test("resolvePushPresentation picks message channel + image for person types", () => {
  const person = resolvePushPresentation({
    type: "chat_reply",
    imageUrl: "https://cdn.example.com/bob.jpg",
  });
  assert.equal(person.channelId, "gudgide_messages");
  assert.equal(person.imageUrl, "https://cdn.example.com/bob.jpg");

  const system = resolvePushPresentation({
    type: "journey_task",
    imageUrl: "https://cdn.example.com/bob.jpg",
  });
  assert.equal(system.channelId, "gudgide_system");
  assert.equal(system.imageUrl, null);
});
