/**
 * Allowlisted BigQuery SQL for staff_insights query_analytics_verified.
 * Why: trust comes from verified queries + citations, not free-form SQL generation.
 */
const { BigQuery } = require("@google-cloud/bigquery");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const DATASET = process.env.ANALYTICS_BQ_DATASET || "gudgide_analytics";

const QUERIES = {
  cluster_unique_last_30d: {
    description: "Unique users mentioning a problem cluster id in keywordHits last 30 days",
    sql: `
      SELECT clusterId, COUNT(DISTINCT userId) AS unique_users
      FROM \`${PROJECT}.${DATASET}.keyword_hits\`
      WHERE clusterId = @clusterId
        AND createdAt >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 30 DAY)
      GROUP BY clusterId
    `,
    params: ["clusterId"],
  },
  chat_volume_by_day: {
    description: "Chat message volume last N days",
    sql: `
      SELECT DATE(createdAt) AS day, COUNT(*) AS messages
      FROM \`${PROJECT}.${DATASET}.chat_messages\`
      WHERE createdAt >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL @days DAY)
        AND status != 'deleted'
      GROUP BY day
      ORDER BY day DESC
      LIMIT 90
    `,
    params: ["days"],
  },
  admin_agent_downvotes: {
    description: "Admin agent sessions with down feedback last 14 days (Firestore mirror may be empty)",
    sql: `
      SELECT DATE(createdAt) AS day, COUNT(*) AS turns
      FROM \`${PROJECT}.${DATASET}.admin_agent_turns\`
      WHERE createdAt >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 14 DAY)
      GROUP BY day
      ORDER BY day DESC
    `,
    params: [],
  },
};

function bigquery() {
  return new BigQuery({ projectId: PROJECT });
}

async function runVerifiedAnalyticsQuery(queryId, params = {}) {
  const id = String(queryId || "").trim();
  const def = QUERIES[id];
  if (!def) {
    return {
      ok: false,
      error: "unknown_queryId",
      allowed: Object.keys(QUERIES),
    };
  }
  const queryParams = {};
  const types = {};
  for (const key of def.params) {
    if (key === "days") {
      queryParams.days = Math.min(Math.max(Number(params.days) || 30, 1), 90);
      types.days = "INT64";
    } else if (key === "clusterId") {
      queryParams.clusterId = String(params.clusterId || "").slice(0, 200);
      types.clusterId = "STRING";
    }
  }
  try {
    const [rows] = await bigquery().query({
      query: def.sql,
      params: queryParams,
      types,
      location: "EU",
    });
    return {
      ok: true,
      queryId: id,
      description: def.description,
      sql: def.sql.trim(),
      params: queryParams,
      rows: rows.slice(0, 100),
      citation: `BigQuery ${DATASET}.${id}`,
    };
  } catch (err) {
    return {
      ok: false,
      queryId: id,
      description: def.description,
      sql: def.sql.trim(),
      error: err?.message || String(err),
      hint: "Tables may be empty until chat BQ stream / keyword_hits export runs.",
    };
  }
}

module.exports = {
  QUERIES,
  runVerifiedAnalyticsQuery,
};
