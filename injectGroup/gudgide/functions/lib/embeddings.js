/**
 * Vertex text embeddings for ISO knowledge retrieve.
 * Why: semantic pre-flight fetch without standing up Matching Engine yet.
 * Store on Firestore vector fields; promote to Vertex Vector Search if QPS demands.
 */
const { GoogleGenAI } = require("@google/genai");
const { FieldValue } = require("firebase-admin/firestore");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const LOCATION = process.env.VERTEX_LOCATION || "global";
const EMBED_MODEL = process.env.VERTEX_EMBED_MODEL || "text-embedding-004";
const EMBED_DIMS = Number(process.env.VERTEX_EMBED_DIMS || 768);

function client() {
  return new GoogleGenAI({
    vertexai: true,
    project: PROJECT,
    location: LOCATION,
  });
}

/**
 * @param {string} text
 * @returns {Promise<number[]>}
 */
async function embedText(text) {
  const input = String(text || "").trim().slice(0, 8000);
  if (!input) return [];
  const ai = client();
  const res = await ai.models.embedContent({
    model: EMBED_MODEL,
    contents: input,
  });
  const values =
    res?.embeddings?.[0]?.values ||
    res?.embedding?.values ||
    res?.embeddings?.[0]?.value ||
    [];
  return Array.isArray(values) ? values.map(Number) : [];
}

function embedSourceText(doc = {}) {
  return [
    doc.title || "",
    doc.summary || "",
    doc.ruleKey || "",
    doc.value || "",
    Array.isArray(doc.tags) ? doc.tags.join(" ") : "",
  ]
    .join("\n")
    .trim();
}

/**
 * Write embedding onto a knowledge doc (Admin SDK).
 */
async function upsertDocEmbedding(db, collection, documentId, doc) {
  const text = embedSourceText(doc);
  const values = await embedText(text);
  if (!values.length) {
    throw new Error("empty_embedding");
  }
  await db.collection(collection).doc(documentId).set(
    {
      embedding: FieldValue.vector(values),
      embeddingModel: EMBED_MODEL,
      embeddingDims: values.length || EMBED_DIMS,
      embeddedAt: new Date(),
    },
    { merge: true }
  );
  return { dims: values.length, model: EMBED_MODEL };
}

/**
 * Vector nearest neighbours over ragCorpus (Firestore findNearest).
 * Falls back to [] if index/API unavailable.
 */
async function vectorSearchCorpus(db, queryText, opts = {}) {
  const limit = Math.min(Number(opts.limit) || 6, 10);
  const q = String(queryText || "").trim();
  if (!q) return [];
  let queryVec;
  try {
    queryVec = await embedText(q);
  } catch (e) {
    console.warn("embed_query_failed", e?.message || e);
    return [];
  }
  if (!queryVec.length) return [];

  try {
    const coll = db.collection("ragCorpus");
    // Firestore vector search API (Admin SDK).
    const vectorQuery = coll.findNearest("embedding", queryVec, {
      limit,
      distanceMeasure: "COSINE",
    });
    const snap = await vectorQuery.get();
    return snap.docs.map((d) => ({ id: d.id, ...d.data() }));
  } catch (e) {
    console.warn("vector_search_unavailable", e?.message || e);
    return [];
  }
}

module.exports = {
  EMBED_MODEL,
  EMBED_DIMS,
  embedText,
  embedSourceText,
  upsertDocEmbedding,
  vectorSearchCorpus,
};
