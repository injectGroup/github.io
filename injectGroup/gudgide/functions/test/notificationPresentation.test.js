const test = require("node:test");
const assert = require("node:assert/strict");
const {
  sanitizeNotificationImageUrl,
  sanitizeNotificationActor,
  isPersonNotificationType,
  buildPersonPresentation,
  buildSystemPresentation,
  resolveNotificationFamily,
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

test("resolveNotificationFamily maps types to presentation families", () => {
  assert.equal(resolveNotificationFamily("chat_reply"), "person");
  assert.equal(resolveNotificationFamily("chat_mention"), "person");
  assert.equal(resolveNotificationFamily("reputation"), "community");
  assert.equal(resolveNotificationFamily("badge"), "community");
  assert.equal(resolveNotificationFamily("hitl_status"), "guide");
  assert.equal(resolveNotificationFamily("country_launch"), "news");
  assert.equal(resolveNotificationFamily("journey_task"), "system");
  assert.equal(resolveNotificationFamily("falling_behind"), "system");
  assert.equal(resolveNotificationFamily("moderation"), "system");
  assert.equal(resolveNotificationFamily("unknown_future_type"), "system");
});

test("isPersonNotificationType covers reply and mention only", () => {
  assert.equal(isPersonNotificationType("chat_reply"), true);
  assert.equal(isPersonNotificationType("chat_mention"), true);
  assert.equal(isPersonNotificationType("journey_task"), false);
  assert.equal(isPersonNotificationType("reputation"), false);
});

test("buildPersonPresentation is WhatsApp-style (name title + body + avatar)", () => {
  const p = buildPersonPresentation({
    displayName: "Bob",
    photoUrl: "https://cdn.example.com/bob.jpg",
    uid: "bob",
    body: "Use an approved clinic.",
    kind: "reply",
  });
  assert.equal(p.family, "person");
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

test("buildSystemPresentation keeps event title/body and drops peer avatar", () => {
  const like = buildSystemPresentation({
    type: "reputation",
    title: "Community recognition",
    body: "A member marked your reply as Helpful. +1 trust point.",
    imageUrl: "https://cdn.example.com/peer.jpg",
  });
  assert.equal(like.family, "community");
  assert.equal(like.title, "Community recognition");
  assert.match(like.body, /Helpful/);
  assert.equal(like.imageUrl, null);
  assert.equal(like.channelKind, "system");
  assert.equal(like.actor, null);

  const guide = buildSystemPresentation({
    type: "hitl_status",
    title: "Support update",
    body: "A human adviser will follow up.",
  });
  assert.equal(guide.family, "guide");
  assert.equal(guide.channelKind, "system");
});

test("buildSystemPresentation allows HTTPS hero image for news only", () => {
  const news = buildSystemPresentation({
    type: "country_launch",
    title: "Canada is live",
    body: "Your waitlist destination is now available.",
    imageUrl: "https://cdn.example.com/canada.jpg",
  });
  assert.equal(news.family, "news");
  assert.equal(news.imageUrl, "https://cdn.example.com/canada.jpg");

  const system = buildSystemPresentation({
    type: "journey_task",
    title: "Journey task verified",
    body: "Keep going.",
    imageUrl: "https://cdn.example.com/x.jpg",
  });
  assert.equal(system.imageUrl, null);
});

test("resolvePushPresentation picks channel + image by family", () => {
  const person = resolvePushPresentation({
    type: "chat_reply",
    imageUrl: "https://cdn.example.com/bob.jpg",
  });
  assert.equal(person.family, "person");
  assert.equal(person.channelId, "gudgide_messages");
  assert.equal(person.imageUrl, "https://cdn.example.com/bob.jpg");

  const news = resolvePushPresentation({
    type: "country_launch",
    imageUrl: "https://cdn.example.com/hero.jpg",
  });
  assert.equal(news.family, "news");
  assert.equal(news.channelId, "gudgide_system");
  assert.equal(news.imageUrl, "https://cdn.example.com/hero.jpg");

  const system = resolvePushPresentation({
    type: "journey_task",
    imageUrl: "https://cdn.example.com/bob.jpg",
  });
  assert.equal(system.channelId, "gudgide_system");
  assert.equal(system.imageUrl, null);
});
