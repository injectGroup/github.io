/**
 * In-app notification inbox helpers.
 * Why: durable member alerts live under users/{uid}/notifications; FCM deferred.
 */

const { FieldValue } = require("firebase-admin/firestore");
const { createHash } = require("crypto");

const SCHEMA_VERSION = 1;

/**
 * Optional in-app target (e.g. the chat message a reply alert points at).
 * Why: the deep link stays a catalog id; ids travel as data so the client can
 * focus one exact item. Anything malformed is dropped rather than stored.
 * @param {unknown} raw
 * @returns {{ roomId: string, messageId: string } | null}
 */
function sanitizeNotificationTarget(raw) {
  if (!raw || typeof raw !== "object") return null;
  const roomId = String(raw.roomId || "").trim();
  const messageId = String(raw.messageId || "").trim();
  // Firestore ids cannot contain "/"; reject so a target cannot point at another path.
  const isSafeId = (id) => id.length > 0 && id.length <= 120 && !id.includes("/");
  if (!isSafeId(roomId) || !isSafeId(messageId)) return null;
  return { roomId, messageId };
}

function stableNotificationId(type, sourceId) {
  const raw = `${type}__${sourceId}`;
  if (raw.length <= 80 && /^[a-zA-Z0-9_-]+$/.test(raw)) return raw;
  const hash = createHash("sha256").update(raw).digest("hex").slice(0, 24);
  return `${type}_${hash}`.slice(0, 80);
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {object} opts
 * @param {string} opts.uid
 * @param {string} opts.type
 * @param {string} opts.title
 * @param {string} opts.body
 * @param {string} [opts.deepLink]
 * @param {string} [opts.sourceId]
 * @param {{ roomId: string, messageId: string }} [opts.target]
 * @returns {Promise<{ ok: boolean, skipped?: string, id?: string }>}
 */
async function createUserNotification(db, opts) {
  const uid = String(opts?.uid || "").trim();
  const type = String(opts?.type || "").trim();
  const title = String(opts?.title || "").trim().slice(0, 200);
  const body = String(opts?.body || "").trim().slice(0, 1000);
  const deepLink = opts?.deepLink
    ? String(opts.deepLink).trim().slice(0, 120)
    : null;
  const sourceId = opts?.sourceId
    ? String(opts.sourceId).trim().slice(0, 160)
    : null;
  const target = sanitizeNotificationTarget(opts?.target);
  
  if (!uid || !type || !title) {
    return { ok: false, skipped: "invalid_args" };
  }

  const userRef = db.collection("users").doc(uid);
  const userSnap = await userRef.get();
  if (userSnap.exists && userSnap.data()?.notificationsEnabled === false) {
    return { ok: true, skipped: "notifications_disabled" };
  }

  // Why: deterministic id when sourceId is set — idempotent without composite indexes.
  const notifRef = sourceId
    ? userRef.collection("notifications").doc(stableNotificationId(type, sourceId))
    : userRef.collection("notifications").doc();

  if (sourceId) {
    const existing = await notifRef.get();
    if (existing.exists) {
      return { ok: true, skipped: "duplicate", id: notifRef.id };
    }
  }

  const metaRef = userRef.collection("notificationMeta").doc("state");

  const batch = db.batch();
  batch.set(notifRef, {
    type,
    title,
    body,
    createdAt: FieldValue.serverTimestamp(),
    readAt: null,
    deepLink,
    sourceId,
    target,
    schemaVersion: SCHEMA_VERSION,
  });
  batch.set(
    metaRef,
    {
      unreadCount: FieldValue.increment(1),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  await batch.commit();
  return { ok: true, id: notifRef.id };
}

/**
 * Mark notifications read for the signed-in owner.
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 * @param {{ ids?: string[], all?: boolean }} opts
 */
async function markNotificationsRead(db, uid, opts = {}) {
  const owner = String(uid || "").trim();
  if (!owner) {
    return { ok: false, error: "uid_required" };
  }

  const col = db.collection("users").doc(owner).collection("notifications");
  const metaRef = db
    .collection("users")
    .doc(owner)
    .collection("notificationMeta")
    .doc("state");

  let docs = [];
  if (opts.all) {
    const snap = await col.where("readAt", "==", null).limit(200).get();
    docs = snap.docs;
  } else {
    const ids = Array.isArray(opts.ids)
      ? opts.ids.map((id) => String(id || "").trim()).filter(Boolean)
      : [];
    if (!ids.length) {
      return { ok: false, error: "ids_or_all_required" };
    }
    const snaps = await Promise.all(ids.map((id) => col.doc(id).get()));
    docs = snaps.filter((s) => s.exists);
  }

  let marked = 0;
  const batch = db.batch();
  const now = FieldValue.serverTimestamp();
  for (const snap of docs) {
    const data = snap.data() || {};
    if (data.readAt != null) continue;
    batch.update(snap.ref, { readAt: now });
    marked += 1;
  }
  if (marked > 0) {
    batch.set(
      metaRef,
      {
        unreadCount: FieldValue.increment(-marked),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    await batch.commit();

    // Clamp unreadCount at zero if over-decremented.
    const metaSnap = await metaRef.get();
    const count = Number(metaSnap.data()?.unreadCount || 0);
    if (count < 0) {
      await metaRef.set({ unreadCount: 0 }, { merge: true });
    }
  }

  return { ok: true, marked };
}

/**
 * Delete notification docs for the signed-in owner.
 * Decrements unreadCount when a deleted row was still unread.
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 * @param {{ ids?: string[] }} opts
 */
async function deleteNotifications(db, uid, opts = {}) {
  const owner = String(uid || "").trim();
  if (!owner) {
    return { ok: false, error: "uid_required" };
  }

  const ids = Array.isArray(opts.ids)
    ? opts.ids.map((id) => String(id || "").trim()).filter(Boolean)
    : [];
  if (!ids.length) {
    return { ok: false, error: "ids_required" };
  }

  const col = db.collection("users").doc(owner).collection("notifications");
  const metaRef = db
    .collection("users")
    .doc(owner)
    .collection("notificationMeta")
    .doc("state");

  const snaps = await Promise.all(ids.map((id) => col.doc(id).get()));
  const docs = snaps.filter((s) => s.exists);
  if (!docs.length) {
    return { ok: true, deleted: 0 };
  }

  let unreadRemoved = 0;
  const batch = db.batch();
  for (const snap of docs) {
    const data = snap.data() || {};
    if (data.readAt == null) unreadRemoved += 1;
    batch.delete(snap.ref);
  }
  if (unreadRemoved > 0) {
    batch.set(
      metaRef,
      {
        unreadCount: FieldValue.increment(-unreadRemoved),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }
  await batch.commit();

  if (unreadRemoved > 0) {
    const metaSnap = await metaRef.get();
    const count = Number(metaSnap.data()?.unreadCount || 0);
    if (count < 0) {
      await metaRef.set({ unreadCount: 0 }, { merge: true });
    }
  }

  return { ok: true, deleted: docs.length };
}

module.exports = {
  createUserNotification,
  sanitizeNotificationTarget,
  markNotificationsRead,
  deleteNotifications,
  SCHEMA_VERSION,
};
