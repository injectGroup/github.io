#!/usr/bin/env node
/**
 * Create or refresh `publicProfiles/{uid}` for every member.
 *
 * Why: the `syncPublicProfile` trigger only reacts to future `users/{uid}`
 * writes, so run this once after the first deploy (and again if a sync ever
 * logs `public_profile_sync_failed`). Safe to re-run: it applies the same
 * allowlisted projection as the trigger and removes cards that must not exist.
 *
 * Usage:
 *   node scripts/backfillPublicProfiles.js            # dry run, prints counts
 *   node scripts/backfillPublicProfiles.js --write    # apply
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");
const { buildPublicProfile } = require("../lib/publicProfile");

const write = process.argv.includes("--write");
const PAGE_SIZE = 300;

initializeApp({
  credential: applicationDefault(),
  projectId: process.env.GCLOUD_PROJECT || "gudgide",
});
const db = getFirestore();

async function main() {
  const counts = { published: 0, removed: 0, scanned: 0 };
  let last = null;
  for (;;) {
    let query = db.collection("users").orderBy("__name__").limit(PAGE_SIZE);
    if (last) query = query.startAfter(last);
    const page = await query.get();
    if (page.empty) break;

    const batch = db.batch();
    for (const userDoc of page.docs) {
      counts.scanned += 1;
      const ref = db.collection("publicProfiles").doc(userDoc.id);
      const profile = buildPublicProfile(userDoc.data());
      if (profile) {
        counts.published += 1;
        batch.set(ref, { ...profile, updatedAt: FieldValue.serverTimestamp() });
      } else {
        counts.removed += 1;
        batch.delete(ref);
      }
    }
    if (write) await batch.commit();
    last = page.docs[page.docs.length - 1];
  }
  console.log(
    `${write ? "Applied" : "Dry run"}: scanned ${counts.scanned}, ` +
      `publish ${counts.published}, remove ${counts.removed}`
  );
  if (!write) console.log("Re-run with --write to apply.");
}

main().catch((err) => {
  console.error("backfill_public_profiles_failed", err?.message || String(err));
  process.exit(1);
});
