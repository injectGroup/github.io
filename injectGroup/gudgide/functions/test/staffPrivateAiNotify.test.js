const test = require("node:test");
const assert = require("node:assert/strict");
const {
  privateAiOwnerUid,
  decideStaffPrivateAiNotification,
  buildStaffPrivateAiNotification,
} = require("../lib/staffPrivateAiNotify");

const roomId = "pai_member1";
const message = {
  authorId: "staff1",
  text: "We checked your CAS — reply here if the portal still blocks you.",
  authorNametag: { displayName: "gudgide team" },
};

test("privateAiOwnerUid reads pai_{uid} and rejects other rooms", () => {
  assert.equal(privateAiOwnerUid("pai_abc123"), "abc123");
  assert.equal(privateAiOwnerUid("uk_general"), null);
  assert.equal(privateAiOwnerUid("pai_"), null);
  assert.equal(privateAiOwnerUid(""), null);
});

test("notifies the Private AI owner when staff posts", () => {
  assert.deepEqual(
    decideStaffPrivateAiNotification({
      roomId,
      message,
      authorIsStaff: true,
    }),
    { notify: true, uid: "member1" },
  );
});

test("skips owner posts, non-staff, AI, empty text, and non-PAI rooms", () => {
  assert.equal(
    decideStaffPrivateAiNotification({
      roomId,
      message: { ...message, authorId: "member1" },
      authorIsStaff: true,
    }).reason,
    "owner_message",
  );
  assert.equal(
    decideStaffPrivateAiNotification({
      roomId,
      message,
      authorIsStaff: false,
    }).reason,
    "not_staff",
  );
  assert.equal(
    decideStaffPrivateAiNotification({
      roomId,
      message: { ...message, fromAi: true },
      authorIsStaff: true,
    }).reason,
    "automated",
  );
  assert.equal(
    decideStaffPrivateAiNotification({
      roomId,
      message: { ...message, text: "   " },
      authorIsStaff: true,
    }).reason,
    "empty_text",
  );
  assert.equal(
    decideStaffPrivateAiNotification({
      roomId: "uk_general",
      message,
      authorIsStaff: true,
    }).reason,
    "not_private_ai",
  );
});

test("notification is WhatsApp-style and opens the PAI room", () => {
  const n = buildStaffPrivateAiNotification({
    roomId,
    messageId: "m9",
    message: {
      ...message,
      authorNametag: {
        displayName: "Support",
        photoUrl: "https://cdn.example.com/team.jpg",
      },
    },
  });
  assert.equal(n.type, "chat_reply");
  assert.equal(n.title, "Support");
  assert.match(n.body, /CAS/);
  assert.equal(n.deepLink, "chat.home");
  assert.equal(n.sourceId, "staff_pai_pai_member1_m9");
  assert.deepEqual(n.target, { roomId, messageId: "m9" });
  assert.equal(n.actor.photoUrl, "https://cdn.example.com/team.jpg");
});
