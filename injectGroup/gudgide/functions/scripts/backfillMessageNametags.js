#!/usr/bin/env node
/**
 * Stamp server-built nametags on chat messages written before
 * `stampMessageNametag` existed (or when it failed).
 *
 * Why: readers only trust level / tier / Trust Score on messages marked
 * `nametagVerified`. Run once after deploying the trigger so history keeps its
 * badges; safe to re-run (verified, AI, system and anonymized messages are skipped).
 *
 * Usage:
 *   node scripts/backfillMessageNametags.js            # dry run, prints counts
 *   node scripts/backfillMessageNametags.js --write    # apply
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { nametagFromUser } = require("../lib/publicProfile");

const write = process.argv.includes("--write");
const PAGE_SIZE = 300;

initializeApp({
  credential: applicationDefault(),
  projectId: process.env.GCLOUD_PROJECT || "gudgide",
});
const db = getFirestore();

const nametagByAuthor = new Map();
async function nametagFor(authorId) {
  if (!authorId) return nametagFromUser(null);
  if (!nametagByAuthor.has(authorId)) {
    const snap = await db.collection("users").doc(authorId).get();
    nametagByAuthor.set(authorId, nametagFromUser(snap.exists ? snap.data() : null));
  }
  return nametagByAuthor.get(authorId);
}

async function main() {
  const counts = { scanned: 0, stamped: 0, skipped: 0 };
  const rooms = await db.collection("chatRooms").get();
  for (const room of rooms.docs) {
    let last = null;
    for (;;) {
      let query = room.ref.collection("messages").orderBy("__name__").limit(PAGE_SIZE);
      if (last) query = query.startAfter(last);
      const page = await query.get();
      if (page.empty) break;

      const batch = db.batch();
      for (const message of page.docs) {
        counts.scanned += 1;
        const data = message.data();
        // Why: account erasure already replaced the nametag with "Former Member".
        if (data.fromAi || data.isSystem || data.nametagVerified === true || data.anonymizedAt) {
          counts.skipped += 1;
          continue;
        }
        counts.stamped += 1;
        batch.update(message.ref, {
          authorNametag: await nametagFor(String(data.authorId || "")),
          nametagVerified: true,
        });
      }
      if (write) await batch.commit();
      last = page.docs[page.docs.length - 1];
    }
  }
  console.log(
    `${write ? "Applied" : "Dry run"}: scanned ${counts.scanned}, ` +
      `stamp ${counts.stamped}, skip ${counts.skipped}`
  );
  if (!write) console.log("Re-run with --write to apply.");
}

main().catch((err) => {
  console.error("backfill_message_nametags_failed", err?.message || String(err));
  process.exit(1);
});
