#!/usr/bin/env node
/**
 * Grant or revoke gudgide Plus for a member (staff / testing until payment
 * webhooks exist). Plan tier is Functions-owned: clients cannot write it.
 *
 * Usage:
 *   node scripts/grantPlan.js <uid> plus [days]   # days = prepaid pass length; omit for open-ended
 *   node scripts/grantPlan.js <uid> free
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");

const [uid, tier, daysArg] = process.argv.slice(2);
if (!uid || !["plus", "free"].includes(tier)) {
  console.error("Usage: node scripts/grantPlan.js <uid> <plus|free> [days]");
  process.exit(1);
}
const days = daysArg === undefined ? null : Number(daysArg);
if (days !== null && (!Number.isFinite(days) || days <= 0)) {
  console.error("days must be a positive number");
  process.exit(1);
}

initializeApp({
  credential: applicationDefault(),
  projectId: process.env.GCLOUD_PROJECT || "gudgide",
});
const db = getFirestore();

async function main() {
  const ref = db.collection("users").doc(uid);
  const snap = await ref.get();
  if (!snap.exists) {
    console.error(`No users/${uid} document`);
    process.exit(1);
  }
  const expiresAt =
    tier === "plus" && days !== null
      ? Timestamp.fromMillis(Date.now() + days * 24 * 60 * 60 * 1000)
      : FieldValue.delete();
  await ref.set(
    { planTier: tier, planExpiresAt: expiresAt, planUpdatedAt: FieldValue.serverTimestamp() },
    { merge: true }
  );
  console.log(
    `users/${uid}: planTier=${tier}` + (days !== null && tier === "plus" ? ` for ${days} days` : "")
  );
}

main().catch((err) => {
  console.error("grantPlan failed:", err?.message || err);
  process.exit(1);
});
