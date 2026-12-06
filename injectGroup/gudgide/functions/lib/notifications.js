/**
 * In-app notification inbox helpers.
 * Why: durable member alerts live under users/{uid}/notifications; closed-app
 * OS banners go through the same create → sendInboxPush hub.
 */

const { FieldValue } = require("firebase-admin/firestore");
const { createHash } = require("crypto");
const { sendInboxPush } = require("./fcmPush");
const {
  sanitizeNotificationActor,
  sanitizeNotificationImageUrl,
  resolvePushPresentation,
} = require("./notificationPresentation");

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
 * @param {{ uid?: string, displayName?: string, photoUrl?: string }} [opts.actor]
 * @param {string} [opts.imageUrl]
 * @param {'message'|'system'} [opts.channelKind]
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
  const actor = sanitizeNotificationActor(opts?.actor);
  const imageUrl =
    sanitizeNotificationImageUrl(opts?.imageUrl) ||
    actor?.photoUrl ||
    null;
  const pushPresentation = resolvePushPresentation({
    type,
    imageUrl,
    channelKind: opts?.channelKind,
  });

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
  const row = {
    type,
    title,
    body,
    createdAt: FieldValue.serverTimestamp(),
    readAt: null,
    deepLink,
    sourceId,
    target,
    schemaVersion: SCHEMA_VERSION,
  };
  // Why: optional actor lets inbox UI + FCM share one person-style payload.
  if (actor) row.actor = actor;
  batch.set(notifRef, row);
  batch.set(
    metaRef,
    {
      unreadCount: FieldValue.increment(1),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  await batch.commit();

  // Why: read the post-increment unread so APNs badge matches inbox while the
  // app is force-quit (local DeviceOsNotifications cannot run then).
  let badge = 1;
  try {
    const metaSnap = await metaRef.get();
    const raw = metaSnap.data()?.unreadCount;
    badge = Math.max(0, Number(raw) || 0);
  } catch (_) {
    badge = 1;
  }

  await sendInboxPush(db, {
    uid,
    title,
    body,
    deepLink,
    notificationId: notifRef.id,
    type,
    badge,
    target,
    imageUrl: pushPresentation.imageUrl,
    channelKind: pushPresentation.channelKind,
    senderName: actor?.displayName || "",
  }).catch((err) =>
    console.warn("fcm_inbox_push_failed", err?.message || String(err)),
  );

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
    await batch.commit();
  }

  // Why: recount unread rows instead of increment — stays correct after each
  // per-id read even if meta previously drifted.
  const unreadCount = await countUnreadNotifications(col);
  await metaRef.set(
    {
      unreadCount,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  return { ok: true, marked, unreadCount };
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

  const batch = db.batch();
  for (const snap of docs) {
    batch.delete(snap.ref);
  }
  await batch.commit();

  // Why: same recount as mark-read — delete of unread rows must drop the badge.
  const unreadCount = await countUnreadNotifications(col);
  await metaRef.set(
    {
      unreadCount,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  return { ok: true, deleted: docs.length, unreadCount };
}

/**
 * Delete inbox rows by type + sourceId (stable deterministic ids).
 * Why: when a Journey task is done, obsolete revise/freeze alerts must leave
 * the gold strip without the member opening the notification window.
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 * @param {Array<{ type: string, sourceId: string }>} entries
 */
async function clearUserNotificationsBySource(db, uid, entries) {
  const owner = String(uid || "").trim();
  if (!owner) {
    return { ok: false, error: "uid_required" };
  }
  const list = Array.isArray(entries) ? entries : [];
  const ids = [];
  for (const entry of list) {
    const type = String(entry?.type || "").trim();
    const sourceId = String(entry?.sourceId || "").trim();
    if (!type || !sourceId) continue;
    ids.push(stableNotificationId(type, sourceId));
  }
  if (!ids.length) {
    return { ok: true, deleted: 0 };
  }
  return deleteNotifications(db, owner, { ids });
}

/**
 * Count unread inbox rows (readAt == null), capped for badge safety.
 * @param {FirebaseFirestore.CollectionReference} col
 */
async function countUnreadNotifications(col) {
  const snap = await col.where("readAt", "==", null).limit(200).get();
  return snap.size;
}

module.exports = {
  createUserNotification,
  sanitizeNotificationTarget,
  markNotificationsRead,
  deleteNotifications,
  clearUserNotificationsBySource,
  stableNotificationId,
  countUnreadNotifications,
  SCHEMA_VERSION,
};
