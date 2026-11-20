/**
 * One-off: move ragCorpus documents the old watcher left on
 * status "pending_review" back to "active" with reviewState "pending".
 *
 * Why: only status "active" documents ground chat answers, so the old watcher
 * silently removed Tier 1 sources from chat while a change waited for review.
 * The last approved text stays live; the open review is tracked in reviewState.
 *
 * Usage (dry run, writes nothing):  node scripts/migrateReviewState.js
 *       (write):                    node scripts/migrateReviewState.js --apply
 * Requires application-default credentials for project gudgide.
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore, FieldValue } = require("firebase-admin/firestore");

/**
 * Decide the patch for one document, or null when it needs no change.
 * Tier 2 partner price jumps also use pending_review, but on purpose: the
 * jumped value must not go live, so only documents with a pending content hash
 * and no partnerId are migrated.
 */
function reviewStatePatch(data) {
  if (!data || data.status !== "pending_review") return null;
  if (data.partnerId) return null;
  if (!data.pendingContentHash) return null;
  return { status: "active", reviewState: "pending" };
}

async function main() {
  const apply = process.argv.includes("--apply");
  initializeApp({
    credential: applicationDefault(),
    projectId: process.env.GCLOUD_PROJECT || "gudgide",
  });
  const db = getFirestore();
  const snap = await db.collection("ragCorpus").get();
  let changed = 0;
  for (const doc of snap.docs) {
    const patch = reviewStatePatch(doc.data());
    if (!patch) continue;
    changed += 1;
    console.log(`${apply ? "migrate" : "would migrate"}: ${doc.id}`);
    if (apply) {
      await doc.ref.set(
        { ...patch, updatedAt: FieldValue.serverTimestamp() },
        { merge: true }
      );
    }
  }
  console.log(
    `${apply ? "Migrated" : "Dry run: would migrate"} ${changed} of ${snap.size} ragCorpus documents.`
  );
  if (!apply && changed > 0) console.log("Re-run with --apply to write.");
}

if (require.main === module) {
  main().catch((e) => {
    console.error(e);
    process.exit(1);
  });
}

module.exports = { reviewStatePatch };
