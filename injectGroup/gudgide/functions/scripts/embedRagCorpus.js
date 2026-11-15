/**
 * Backfill Vertex embeddings onto ragCorpus (and optional verifiedRules).
 * Usage: node scripts/embedRagCorpus.js
 * Requires ADC + Vertex AI API enabled on gudgide.
 */
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { upsertDocEmbedding } = require("../lib/embeddings");

initializeApp({
  credential: applicationDefault(),
  projectId: process.env.GCLOUD_PROJECT || "gudgide",
});
const db = getFirestore();

async function embedCollection(name, limit = 40) {
  const snap = await db.collection(name).limit(limit).get();
  let ok = 0;
  let failed = 0;
  for (const doc of snap.docs) {
    try {
      const r = await upsertDocEmbedding(db, name, doc.id, {
        id: doc.id,
        ...doc.data(),
      });
      console.log(`embedded ${name}/${doc.id} dims=${r.dims}`);
      ok += 1;
    } catch (e) {
      console.warn(`fail ${name}/${doc.id}`, e?.message || e);
      failed += 1;
    }
  }
  return { ok, failed };
}

async function main() {
  const a = await embedCollection("ragCorpus", 40);
  const b = await embedCollection("verifiedRules", 20);
  console.log("embed complete", { ragCorpus: a, verifiedRules: b });
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
