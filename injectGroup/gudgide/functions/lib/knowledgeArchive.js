/**
 * ISO knowledge audit archive — BigQuery mirror + GCS export.
 * Why: prove what the AI knew on date X without relying on hot Firestore alone.
 * Bucket Lock stays DPIA-gated (ops docs).
 */
const { BigQuery } = require("@google-cloud/bigquery");
const { getStorage } = require("firebase-admin/storage");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const DATASET = process.env.KNOWLEDGE_BQ_DATASET || "gudgide_iso";
const TABLE = process.env.KNOWLEDGE_BQ_TABLE || "knowledge_versions";
const ARCHIVE_BUCKET =
  process.env.KNOWLEDGE_ARCHIVE_BUCKET || `${PROJECT}-knowledge-archive`;

function bigquery() {
  return new BigQuery({ projectId: PROJECT });
}

async function ensureDatasetAndTable() {
  const bq = bigquery();
  const [datasets] = await bq.getDatasets();
  const exists = datasets.some((d) => d.id === DATASET);
  if (!exists) {
    await bq.createDataset(DATASET, { location: "EU" });
  }
  const dataset = bq.dataset(DATASET);
  const table = dataset.table(TABLE);
  const [tableExists] = await table.exists();
  if (!tableExists) {
    await dataset.createTable(TABLE, {
      schema: {
        fields: [
          { name: "id", type: "STRING" },
          { name: "collection", type: "STRING" },
          { name: "documentId", type: "STRING" },
          { name: "versionNumber", type: "INTEGER" },
          { name: "reason", type: "STRING" },
          { name: "changedBy", type: "STRING" },
          { name: "validFrom", type: "STRING" },
          { name: "validTo", type: "STRING" },
          { name: "archivedAt", type: "TIMESTAMP" },
          { name: "isoTier", type: "INTEGER" },
          { name: "sourceUrl", type: "STRING" },
          { name: "contentHash", type: "STRING" },
          { name: "snapshotJson", type: "STRING" },
          { name: "ingestedAt", type: "TIMESTAMP" },
        ],
      },
      timePartitioning: { type: "DAY", field: "archivedAt" },
    });
  }
  return table;
}

function rowFromVersion(id, data) {
  const snap = data.snapshot || {};
  const archivedAt = data.archivedAt
    ? new Date(data.archivedAt)
    : new Date();
  return {
    id: String(id),
    collection: String(data.collection || ""),
    documentId: String(data.documentId || ""),
    versionNumber: Number(data.versionNumber) || 0,
    reason: String(data.reason || ""),
    changedBy: String(data.changedBy || ""),
    validFrom:
      typeof data.validFrom === "string"
        ? data.validFrom
        : data.validFrom
          ? String(data.validFrom)
          : null,
    validTo:
      typeof data.validTo === "string"
        ? data.validTo
        : data.validTo
          ? String(data.validTo)
          : null,
    archivedAt: BigQuery.timestamp(archivedAt),
    isoTier: Number(snap.isoTier) || null,
    sourceUrl: String(snap.sourceUrl || snap.url || ""),
    contentHash: String(snap.contentHash || ""),
    snapshotJson: JSON.stringify(snap).slice(0, 900000),
    ingestedAt: BigQuery.timestamp(new Date()),
  };
}

/**
 * Mirror one knowledgeVersions doc into BigQuery.
 */
async function insertKnowledgeVersionRow(id, data) {
  const table = await ensureDatasetAndTable();
  const row = rowFromVersion(id, data);
  await table.insert([row], { skipInvalidRows: false, ignoreUnknownValues: true });
  return { dataset: DATASET, table: TABLE, id };
}

/**
 * Export recent knowledgeVersions JSONL to GCS (no Bucket Lock).
 */
async function exportKnowledgeVersionsToGcs(db, opts = {}) {
  const limit = Math.min(Number(opts.limit) || 500, 2000);
  const snap = await db.collection("knowledgeVersions").limit(limit).get();
  const lines = snap.docs.map((d) =>
    JSON.stringify({ id: d.id, ...d.data() })
  );
  const bucketName = ARCHIVE_BUCKET;
  const storage = getStorage();
  let bucket = storage.bucket(bucketName);
  const [exists] = await bucket.exists();
  if (!exists) {
    await storage.createBucket(bucketName, {
      location: "EU",
      // Why: no retention lock until DPIA — plain versioned bucket.
      versioning: { enabled: true },
    });
    bucket = storage.bucket(bucketName);
  }
  const day = new Date().toISOString().slice(0, 10);
  const objectPath = `knowledge-versions/${day}/export-${Date.now()}.jsonl`;
  const file = bucket.file(objectPath);
  await file.save(lines.join("\n") + (lines.length ? "\n" : ""), {
    contentType: "application/x-ndjson",
    resumable: false,
    metadata: {
      cacheControl: "no-store",
      metadata: { purpose: "iso_knowledge_audit", dpiABucketLock: "deferred" },
    },
  });
  return {
    bucket: bucketName,
    objectPath,
    rows: lines.length,
    gsUri: `gs://${bucketName}/${objectPath}`,
  };
}

module.exports = {
  PROJECT,
  DATASET,
  TABLE,
  ARCHIVE_BUCKET,
  ensureDatasetAndTable,
  insertKnowledgeVersionRow,
  exportKnowledgeVersionsToGcs,
  rowFromVersion,
};
