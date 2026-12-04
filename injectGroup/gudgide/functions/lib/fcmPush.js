/**
 * Send FCM (→ APNs on iOS) after an inbox row is created.
 * Why: local notifications die when the process is killed; remote push is
 * what fills Notification Center + icon badge with the app closed.
 */

const { getMessaging } = require("firebase-admin/messaging");
const { createHash } = require("crypto");
const { resolvePushPresentation } = require("./notificationPresentation");

/**
 * @param {string} token
 */
function tokenDocId(token) {
  return createHash("sha256").update(String(token || "")).digest("hex").slice(0, 40);
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 * @returns {Promise<string[]>}
 */
async function listFcmTokens(db, uid) {
  const snap = await db
    .collection("users")
    .doc(uid)
    .collection("fcmTokens")
    .limit(40)
    .get();
  const out = [];
  for (const doc of snap.docs) {
    const token = String(doc.data()?.token || "").trim();
    if (token) out.push(token);
  }
  return out;
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 * @param {string} token
 */
async function deleteFcmToken(db, uid, token) {
  const id = tokenDocId(token);
  await db
    .collection("users")
    .doc(uid)
    .collection("fcmTokens")
    .doc(id)
    .delete()
    .catch(() => {});
}

/**
 * Pure multicast body for unit tests (no Admin SDK call).
 * @param {object} opts
 * @param {string[]} opts.tokens
 * @param {string} opts.title
 * @param {string} opts.body
 * @param {string} [opts.deepLink]
 * @param {string} [opts.notificationId]
 * @param {string} [opts.type]
 * @param {number} [opts.badge]
 * @param {{ roomId?: string, messageId?: string }|null} [opts.target]
 * @param {string|null} [opts.imageUrl]
 * @param {'message'|'system'} [opts.channelKind]
 */
function buildInboxPushMulticast(opts) {
  const title = String(opts?.title || "").trim().slice(0, 200);
  const body = String(opts?.body || "").trim().slice(0, 1000);
  const badge = Math.max(0, Number(opts.badge) || 0);
  const presentation = resolvePushPresentation({
    type: opts.type,
    imageUrl: opts.imageUrl,
    channelKind: opts.channelKind,
  });
  const imageUrl = presentation.imageUrl;

  const data = {
    type: String(opts.type || ""),
    deepLink: String(opts.deepLink || ""),
    notificationId: String(opts.notificationId || ""),
    roomId: String(opts.target?.roomId || ""),
    messageId: String(opts.target?.messageId || ""),
    imageUrl: imageUrl || "",
    senderName: String(opts.senderName || "").slice(0, 80),
  };

  /** @type {import('firebase-admin/messaging').MulticastMessage} */
  const message = {
    tokens: opts.tokens,
    notification: {
      title,
      body,
      ...(imageUrl ? { imageUrl } : {}),
    },
    data,
    apns: {
      payload: {
        aps: {
          alert: { title, body },
          sound: "default",
          badge,
          // Why: ensures Notification Center list + banner on locked phone.
          "content-available": 1,
          // Why: required later for iOS Notification Service Extension image attach.
          ...(imageUrl ? { "mutable-content": 1 } : {}),
        },
      },
      headers: {
        "apns-priority": "10",
      },
      ...(imageUrl ? { fcmOptions: { imageUrl } } : {}),
    },
    android: {
      priority: "high",
      notification: {
        channelId: presentation.channelId,
        sound: "default",
        notificationCount: badge,
        ...(imageUrl ? { imageUrl } : {}),
      },
    },
  };

  return message;
}

/**
 * Push one inbox alert to every registered device for [uid].
 * @param {FirebaseFirestore.Firestore} db
 * @param {object} opts
 * @param {string} opts.uid
 * @param {string} opts.title
 * @param {string} opts.body
 * @param {string} [opts.deepLink]
 * @param {string} [opts.notificationId]
 * @param {string} [opts.type]
 * @param {number} [opts.badge]
 * @param {{ roomId?: string, messageId?: string }|null} [opts.target]
 * @param {string} [opts.imageUrl]
 * @param {'message'|'system'} [opts.channelKind]
 * @param {string} [opts.senderName]
 */
async function sendInboxPush(db, opts) {
  const uid = String(opts?.uid || "").trim();
  const title = String(opts?.title || "").trim().slice(0, 200);
  const body = String(opts?.body || "").trim().slice(0, 1000);
  if (!uid || !title) return { ok: false, skipped: "invalid_args" };

  const tokens = await listFcmTokens(db, uid);
  if (tokens.length === 0) return { ok: true, skipped: "no_tokens", sent: 0 };

  const messaging = getMessaging();
  let sent = 0;
  const stale = [];

  // Why: sendEachForMulticast keeps per-token error codes for prune.
  const response = await messaging.sendEachForMulticast(
    buildInboxPushMulticast({
      tokens,
      title,
      body,
      deepLink: opts.deepLink,
      notificationId: opts.notificationId,
      type: opts.type,
      badge: opts.badge,
      target: opts.target,
      imageUrl: opts.imageUrl,
      channelKind: opts.channelKind,
      senderName: opts.senderName,
    }),
  );

  response.responses.forEach((res, i) => {
    if (res.success) {
      sent += 1;
      return;
    }
    const code = res.error?.code || "";
    if (
      code.includes("registration-token-not-registered") ||
      code.includes("invalid-registration-token") ||
      code.includes("invalid-argument")
    ) {
      stale.push(tokens[i]);
    } else {
      console.warn("fcm_send_failed", code, res.error?.message || "");
    }
  });

  await Promise.all(stale.map((t) => deleteFcmToken(db, uid, t)));
  return { ok: true, sent, pruned: stale.length };
}

module.exports = {
  tokenDocId,
  listFcmTokens,
  deleteFcmToken,
  buildInboxPushMulticast,
  sendInboxPush,
};
