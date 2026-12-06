/**
 * Staff reply on a member support ticket → Private AI message.
 * Why: HITL escalations are closed in Admin; the member-facing answer must
 * land in pai_{uid} so onStaffPrivateAiMessage can alert them.
 */

const { FieldValue, Timestamp } = require("firebase-admin/firestore");

/**
 * Ensure the per-member Private AI room exists (minimal merge).
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} ownerUid
 * @param {string} [corridor]
 */
async function ensurePrivateAiRoomDoc(db, ownerUid, corridor = "UK") {
  const uid = String(ownerUid || "").trim();
  if (!uid || !/^[A-Za-z0-9]+$/.test(uid) || uid.length > 128) {
    return null;
  }
  const roomId = `pai_${uid}`;
  const corr = String(corridor || "UK").trim().toUpperCase() === "NG" ? "NG" : "UK";
  await db
    .collection("chatRooms")
    .doc(roomId)
    .set(
      {
        corridor: corr,
        topic: "private_ai",
        macroPhase: "private_ai",
        stageMin: 1,
        stageMax: 7,
        title: "Private AI",
        kind: "private_ai",
        ownerUid: uid,
        memberPolicy: "identity100",
        educationOnly: false,
        active: true,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true },
    );
  return roomId;
}

/**
 * Pure decision: whether a ticket resolve should post a member-facing reply.
 * @param {{ memberUid?: string, replyText?: string }} args
 */
function decideTicketReplyPost({ memberUid, replyText }) {
  const uid = String(memberUid || "").trim();
  const text = String(replyText || "").trim();
  if (!uid) return { post: false, reason: "no_member" };
  if (!text) return { post: false, reason: "empty_reply" };
  if (text.length > 4000) return { post: false, reason: "reply_too_long" };
  return { post: true, uid, text };
}

/**
 * Post a staff ticket reply into the member's Private AI thread.
 * Triggers onStaffPrivateAiMessage for inbox + FCM.
 *
 * @param {FirebaseFirestore.Firestore} db
 * @param {object} opts
 * @param {string} opts.memberUid
 * @param {string} opts.staffUid
 * @param {string} opts.replyText
 * @param {string} [opts.escalationId]
 * @param {string} [opts.corridor]
 * @param {{ displayName?: string, photoUrl?: string }} [opts.staffNametag]
 * @returns {Promise<{ ok: boolean, skipped?: string, roomId?: string, messageId?: string }>}
 */
async function postStaffTicketReplyToPrivateAi(db, opts) {
  const decision = decideTicketReplyPost({
    memberUid: opts?.memberUid,
    replyText: opts?.replyText,
  });
  if (!decision.post) {
    return { ok: true, skipped: decision.reason };
  }

  const staffUid = String(opts?.staffUid || "").trim();
  if (!staffUid) return { ok: false, skipped: "no_staff" };

  const roomId = await ensurePrivateAiRoomDoc(
    db,
    decision.uid,
    opts?.corridor || "UK",
  );
  if (!roomId) return { ok: false, skipped: "bad_member_uid" };

  const tag = opts?.staffNametag || {};
  const displayName =
    String(tag.displayName || "").trim().slice(0, 80) || "gudgide team";
  const photoUrl = String(tag.photoUrl || "").trim();
  const escalationId = String(opts?.escalationId || "").trim();
  const clientId = escalationId
    ? `ticket-reply-${escalationId}`
    : `ticket-reply-${Date.now()}`;

  // Why: one reply per escalation id — Resolve retries stay idempotent.
  if (escalationId) {
    const existing = await db
      .collection("chatRooms")
      .doc(roomId)
      .collection("messages")
      .where("clientId", "==", clientId)
      .limit(1)
      .get();
    if (!existing.empty) {
      return {
        ok: true,
        skipped: "duplicate",
        roomId,
        messageId: existing.docs[0].id,
      };
    }
  }

  const expireAt = Timestamp.fromDate(
    new Date(Date.now() + 30 * 24 * 60 * 60 * 1000),
  );
  const ref = await db
    .collection("chatRooms")
    .doc(roomId)
    .collection("messages")
    .add({
      authorId: staffUid,
      text: decision.text,
      createdAt: FieldValue.serverTimestamp(),
      expireAt,
      status: "active",
      clientId,
      corridor: String(opts?.corridor || "UK").trim().toUpperCase() === "NG"
        ? "NG"
        : "UK",
      topic: "private_ai",
      fromAi: false,
      fromStaff: true,
      isSystem: false,
      skipAiAudit: true,
      nametagVerified: true,
      helpfulCount: 0,
      verifiedCount: 0,
      authorNametag: {
        displayName,
        photoUrl,
        level: 0,
        tier: "member",
        trustScore: 0,
        topBadge: "Team",
      },
      ...(escalationId ? { escalationId } : {}),
    });

  return { ok: true, roomId, messageId: ref.id };
}

/** Open-ended Plus entitlement fields for staff / superAdmin accounts. */
function staffPlusPlanFields(actorUid) {
  return {
    planTier: "plus",
    planExpiresAt: FieldValue.delete(),
    planUpdatedAt: FieldValue.serverTimestamp(),
    planGrantedByUid: actorUid || "system:staff_role",
  };
}

function rolesIncludeStaffClearance(roles) {
  const list = Array.isArray(roles) ? roles.map(String) : [];
  return list.includes("staff") || list.includes("superAdmin");
}

module.exports = {
  decideTicketReplyPost,
  ensurePrivateAiRoomDoc,
  postStaffTicketReplyToPrivateAi,
  rolesIncludeStaffClearance,
  staffPlusPlanFields,
};
