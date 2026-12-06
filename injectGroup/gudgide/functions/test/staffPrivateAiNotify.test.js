const test = require("node:test");
const assert = require("node:assert/strict");
const {
  privateAiOwnerUid,
  decideStaffPrivateAiNotification,
  buildStaffPrivateAiNotification,
  decideMemberPrivateAiAdminNotification,
  buildMemberPrivateAiAdminNotification,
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

const ownerMessage = {
  authorId: "member1",
  text: "The portal still says pending — can you check again?",
  authorNametag: { displayName: "Ada" },
};

test("admin alert when owner replies after staff engagement", () => {
  assert.deepEqual(
    decideMemberPrivateAiAdminNotification({
      roomId,
      message: ownerMessage,
      staffEngaged: true,
    }),
    { notify: true, uid: "member1" },
  );
});

test("admin alert when owner replyTo is staff even without stamp", () => {
  assert.deepEqual(
    decideMemberPrivateAiAdminNotification({
      roomId,
      message: ownerMessage,
      staffEngaged: false,
      replyParentIsStaff: true,
    }),
    { notify: true, uid: "member1" },
  );
});

test("skips owner PAI posts before staff engagement", () => {
  assert.equal(
    decideMemberPrivateAiAdminNotification({
      roomId,
      message: ownerMessage,
      staffEngaged: false,
      replyParentIsStaff: false,
    }).reason,
    "staff_not_engaged",
  );
  assert.equal(
    decideMemberPrivateAiAdminNotification({
      roomId,
      message: { ...ownerMessage, authorId: "staff1" },
      staffEngaged: true,
    }).reason,
    "not_owner",
  );
  assert.equal(
    decideMemberPrivateAiAdminNotification({
      roomId,
      message: { ...ownerMessage, fromAi: true },
      staffEngaged: true,
    }).reason,
    "automated",
  );
});

test("admin alert deep link opens member Private AI on Admin", () => {
  const n = buildMemberPrivateAiAdminNotification({
    roomId,
    messageId: "m12",
    message: ownerMessage,
    ownerUid: "member1",
  });
  assert.equal(n.type, "private_ai_reply");
  assert.match(n.title, /Ada/);
  assert.match(n.body, /portal/);
  assert.equal(n.deepLink, "admin.customer.member1.privateAi");
  assert.equal(n.sourceId, "member_pai_pai_member1_m12");
  assert.equal(n.priority, "high");
});
