/**
 * Tier 2: stream chat message create/update into BigQuery (lifetime analytics).
 * Why: Firestore TTL ~30d; analytics + Layer B need durable message text.
 * Prefer this Function until Stream Firestore→BigQuery extension is installed.
 */
const { BigQuery } = require("@google-cloud/bigquery");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const DATASET = process.env.ANALYTICS_BQ_DATASET || "gudgide_analytics";
const TABLE = process.env.CHAT_BQ_TABLE || "chat_messages";

function bigquery() {
  return new BigQuery({ projectId: PROJECT });
}

async function ensureChatMessagesTable() {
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
          { name: "messageId", type: "STRING" },
          { name: "roomId", type: "STRING" },
          { name: "userId", type: "STRING" },
          { name: "text", type: "STRING" },
          { name: "status", type: "STRING" },
          { name: "corridor", type: "STRING" },
          { name: "eventType", type: "STRING" },
          { name: "createdAt", type: "TIMESTAMP" },
          { name: "ingestedAt", type: "TIMESTAMP" },
        ],
      },
      timePartitioning: { type: "DAY", field: "createdAt" },
    });
  }
  return table;
}

function rowFromMessage(roomId, messageId, data, eventType) {
  const created = data.createdAt?.toDate
    ? data.createdAt.toDate()
    : data.createdAt
      ? new Date(data.createdAt)
      : new Date();
  return {
    messageId: String(messageId),
    roomId: String(roomId),
    userId: String(data.userId || data.uid || ""),
    text: String(data.text || data.body || "").slice(0, 4000),
    status: String(data.status || "active"),
    corridor: String(data.corridor || ""),
    eventType: String(eventType || "create"),
    createdAt: BigQuery.timestamp(created),
    ingestedAt: BigQuery.timestamp(new Date()),
  };
}

async function insertChatMessageRow(roomId, messageId, data, eventType = "create") {
  const table = await ensureChatMessagesTable();
  const row = rowFromMessage(roomId, messageId, data || {}, eventType);
  await table.insert([row], { skipInvalidRows: false, ignoreUnknownValues: true });
  return { dataset: DATASET, table: TABLE, messageId };
}

module.exports = {
  insertChatMessageRow,
  ensureChatMessagesTable,
  DATASET,
  TABLE,
};
