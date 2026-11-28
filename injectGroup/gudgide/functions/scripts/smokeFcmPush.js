#!/usr/bin/env node
/**
 * Smoke-test FCM → APNs for a signed-in member (force-quit device verify).
 *
 * Usage:
 *   node scripts/smokeFcmPush.js                 # list users that have tokens
 *   node scripts/smokeFcmPush.js <uid>           # send a test inbox push
 *   node scripts/smokeFcmPush.js --list
 *
 * Why: after uploading the APNs Auth Key in Firebase Console, prove delivery
 * with a real multicast before relying on chat mentions.
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { sendInboxPush, listFcmTokens } = require("../lib/fcmPush");

initializeApp({
  credential: applicationDefault(),
  projectId: process.env.GCLOUD_PROJECT || "gudgide",
});
const db = getFirestore();

async function listTokenHolders() {
  const snap = await db.collectionGroup("fcmTokens").limit(50).get();
  const byUid = new Map();
  for (const doc of snap.docs) {
    const uid = doc.ref.parent.parent?.id;
    if (!uid) continue;
    const d = doc.data() || {};
    const row = byUid.get(uid) || { uid, count: 0, platforms: new Set() };
    row.count += 1;
    if (d.platform) row.platforms.add(String(d.platform));
    byUid.set(uid, row);
  }
  const rows = [...byUid.values()].map((r) => ({
    uid: r.uid,
    tokens: r.count,
    platforms: [...r.platforms].join(",") || "?",
  }));
  console.log(JSON.stringify({ holders: rows.length, rows }, null, 2));
  return rows;
}

async function sendSmoke(uid) {
  const tokens = await listFcmTokens(db, uid);
  console.log(JSON.stringify({ uid, tokenCount: tokens.length }, null, 2));
  if (tokens.length === 0) {
    console.error(
      "No fcmTokens for this uid. Open GudGuide on the device while signed in, allow notifications, then retry."
    );
    process.exit(2);
  }
  const result = await sendInboxPush(db, {
    uid,
    title: "gudgide push smoke",
    body: "Force-quit APNs check — if you see this banner, FCM → APNs works.",
    deepLink: "profile.notifications",
    notificationId: `smoke_${Date.now()}`,
    type: "smoke_fcm",
    badge: 1,
  });
  console.log(JSON.stringify(result, null, 2));
  if (!result.ok || result.sent === 0) {
    process.exit(3);
  }
}

async function main() {
  const arg = process.argv[2];
  if (!arg || arg === "--list") {
    await listTokenHolders();
    return;
  }
  await sendSmoke(arg);
}

main().catch((err) => {
  console.error("smokeFcmPush failed:", err?.message || err);
  process.exit(1);
});
