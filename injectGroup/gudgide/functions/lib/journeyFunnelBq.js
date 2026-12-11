/**
 * JRN-001: stream Journey funnel events into BigQuery (Ask Insights / R&D).
 * Why: stage/task transitions must outlive Firestore TTL for stuck-point analysis.
 */
const { BigQuery } = require("@google-cloud/bigquery");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const DATASET = process.env.ANALYTICS_BQ_DATASET || "gudgide_analytics";
const TABLE = process.env.JOURNEY_FUNNEL_BQ_TABLE || "journey_funnel";

function bigquery() {
  return new BigQuery({ projectId: PROJECT });
}

async function ensureJourneyFunnelTable() {
  const bq = bigquery();
  const [datasets] = await bq.getDatasets();
  if (!datasets.some((d) => d.id === DATASET)) {
    await bq.createDataset(DATASET, { location: "EU" });
  }
  const dataset = bq.dataset(DATASET);
  const table = dataset.table(TABLE);
  const [exists] = await table.exists();
  if (!exists) {
    await dataset.createTable(TABLE, {
      schema: {
        fields: [
          { name: "eventId", type: "STRING" },
          { name: "userIdHash", type: "STRING" },
          { name: "eventType", type: "STRING" },
          { name: "stageId", type: "STRING" },
          { name: "taskId", type: "STRING" },
          { name: "status", type: "STRING" },
          { name: "proofTier", type: "STRING" },
          { name: "revisionSeverity", type: "STRING" },
          { name: "pathway", type: "STRING" },
          { name: "corridor", type: "STRING" },
          { name: "createdAt", type: "TIMESTAMP" },
          { name: "ingestedAt", type: "TIMESTAMP" },
        ],
      },
      timePartitioning: { type: "DAY", field: "createdAt" },
    });
  }
  return table;
}

function hashUid(uid) {
  // Why: staff tools must not join raw UIDs from BQ; keep a stable opaque token.
  const crypto = require("crypto");
  return crypto
    .createHash("sha256")
    .update(`gudgide_journey_funnel:${uid}`)
    .digest("hex")
    .slice(0, 32);
}

/**
 * @param {{
 *   eventId?: string,
 *   userId: string,
 *   eventType: string,
 *   stageId?: string,
 *   taskId?: string,
 *   status?: string,
 *   proofTier?: string,
 *   revisionSeverity?: string,
 *   pathway?: string,
 *   corridor?: string,
 *   createdAt?: Date,
 * }} row
 */
async function insertJourneyFunnelRow(row) {
  const table = await ensureJourneyFunnelTable();
  const created = row.createdAt instanceof Date ? row.createdAt : new Date();
  const payload = {
    eventId: String(row.eventId || `${row.eventType}_${Date.now()}`).slice(0, 120),
    userIdHash: hashUid(String(row.userId || "")),
    eventType: String(row.eventType || "unknown").slice(0, 80),
    stageId: String(row.stageId || "").slice(0, 40),
    taskId: String(row.taskId || "").slice(0, 80),
    status: String(row.status || "").slice(0, 40),
    proofTier: String(row.proofTier || "").slice(0, 40),
    revisionSeverity: String(row.revisionSeverity || "").slice(0, 40),
    pathway: String(row.pathway || "").slice(0, 40),
    corridor: String(row.corridor || "").slice(0, 16),
    createdAt: BigQuery.timestamp(created),
    ingestedAt: BigQuery.timestamp(new Date()),
  };
  await table.insert([payload], {
    skipInvalidRows: false,
    ignoreUnknownValues: true,
  });
  return { dataset: DATASET, table: TABLE, eventId: payload.eventId };
}

/**
 * Aggregate recent funnel stuck-points for Ask Insights (no PII).
 * Falls back to empty when BQ is unavailable.
 */
async function queryJourneyFunnelStuck(args = {}) {
  const days = Math.min(Math.max(Number(args.days) || 30, 7), 90);
  const limit = Math.min(Math.max(Number(args.limit) || 20, 5), 50);
  try {
    await ensureJourneyFunnelTable();
    const bq = bigquery();
    const sql = `
      SELECT stageId, status, COUNT(1) AS cnt
      FROM \`${PROJECT}.${DATASET}.${TABLE}\`
      WHERE createdAt >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL @days DAY)
        AND eventType IN ('task_status', 'between_stages_return', 'binge_wait')
      GROUP BY stageId, status
      ORDER BY cnt DESC
      LIMIT @limit
    `;
    const [job] = await bq.createQueryJob({
      query: sql,
      params: { days, limit },
      location: "EU",
    });
    const [rows] = await job.getQueryResults();
    return {
      ok: true,
      days,
      stuck: (rows || []).map((r) => ({
        stageId: r.stageId || null,
        status: r.status || null,
        count: Number(r.cnt) || 0,
      })),
    };
  } catch (err) {
    return {
      ok: false,
      error: String(err?.message || err).slice(0, 200),
      stuck: [],
    };
  }
}

module.exports = {
  insertJourneyFunnelRow,
  ensureJourneyFunnelTable,
  queryJourneyFunnelStuck,
  hashUid,
  DATASET,
  TABLE,
};
