const test = require("node:test");
const assert = require("node:assert/strict");
const { tokenDocId, buildInboxPushMulticast } = require("../lib/fcmPush");

test("tokenDocId is stable and short enough for a Firestore doc id", () => {
  const a = tokenDocId("abc.fcm.token");
  const b = tokenDocId("abc.fcm.token");
  assert.equal(a, b);
  assert.equal(a.length, 40);
  assert.notEqual(tokenDocId("other"), a);
});

test("person push uses message channel + image on Android/APNs/notification", () => {
  const msg = buildInboxPushMulticast({
    tokens: ["t1"],
    title: "Bob",
    body: "Hello",
    type: "chat_reply",
    imageUrl: "https://cdn.example.com/bob.jpg",
    channelKind: "message",
    badge: 2,
    senderName: "Bob",
  });
  assert.equal(msg.notification.imageUrl, "https://cdn.example.com/bob.jpg");
  assert.equal(msg.android.notification.channelId, "gudgide_messages");
  assert.equal(msg.android.notification.imageUrl, "https://cdn.example.com/bob.jpg");
  assert.equal(msg.apns.fcmOptions.imageUrl, "https://cdn.example.com/bob.jpg");
  assert.equal(msg.apns.payload.aps["mutable-content"], 1);
  assert.equal(msg.data.imageUrl, "https://cdn.example.com/bob.jpg");
  assert.equal(msg.data.senderName, "Bob");
});

test("system push keeps system channel and drops peer image", () => {
  const msg = buildInboxPushMulticast({
    tokens: ["t1"],
    title: "Journey task verified",
    body: "Keep going",
    type: "journey_task",
    imageUrl: "https://cdn.example.com/bob.jpg",
  });
  assert.equal(msg.notification.imageUrl, undefined);
  assert.equal(msg.android.notification.channelId, "gudgide_system");
  assert.equal(msg.android.notification.imageUrl, undefined);
  assert.equal(msg.data.imageUrl, "");
});

test("news push keeps system channel but may attach a hero image", () => {
  const msg = buildInboxPushMulticast({
    tokens: ["t1"],
    title: "Canada is live",
    body: "Your waitlist destination is now available.",
    type: "country_launch",
    imageUrl: "https://cdn.example.com/canada.jpg",
  });
  assert.equal(msg.android.notification.channelId, "gudgide_system");
  assert.equal(msg.notification.imageUrl, "https://cdn.example.com/canada.jpg");
  assert.equal(msg.android.notification.imageUrl, "https://cdn.example.com/canada.jpg");
});
