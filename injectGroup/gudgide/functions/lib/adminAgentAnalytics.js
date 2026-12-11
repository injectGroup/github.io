/**
 * Log staff_insights (and optional other staff AI) turns to Firestore + BigQuery.
 * Why: Agent Improvement Cycle — prompts, tools, citations, later adminFeedback.
 */
const { BigQuery } = require("@google-cloud/bigquery");
const { FieldValue } = require("firebase-admin/firestore");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const DATASET = process.env.ANALYTICS_BQ_DATASET || "gudgide_analytics";
const TABLE = process.env.ADMIN_AGENT_BQ_TABLE || "admin_agent_turns";

function bigquery() {
  return new BigQuery({ projectId: PROJECT });
}

async function ensureAdminAgentTable() {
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
          { name: "sessionId", type: "STRING" },
          { name: "turnId", type: "STRING" },
          { name: "adminUid", type: "STRING" },
          { name: "surface", type: "STRING" },
          { name: "prompt", type: "STRING" },
          { name: "responseSummary", type: "STRING" },
          { name: "toolsUsedJson", type: "STRING" },
          { name: "citationsJson", type: "STRING" },
          { name: "filtersJson", type: "STRING" },
          { name: "model", type: "STRING" },
          { name: "createdAt", type: "TIMESTAMP" },
        ],
      },
      timePartitioning: { type: "DAY", field: "createdAt" },
    });
  }
  return table;
}

/**
 * Persist one admin-agent turn. Never throws to caller (non-fatal).
 */
async function logAdminAgentTurn(db, {
  sessionId,
  adminUid,
  surface = "staff_insights",
  prompt,
  responseSummary,
  toolsUsed = [],
  citations = [],
  filters = null,
  model = null,
}) {
  const sid = String(sessionId || `sess_${adminUid}_${Date.now()}`).slice(0, 120);
  const turnId = `turn_${Date.now()}_${Math.random().toString(36).slice(2, 8)}`;
  const promptSafe = String(prompt || "").slice(0, 2000);
  const summarySafe = String(responseSummary || "").slice(0, 1500);
  const tools = Array.isArray(toolsUsed) ? toolsUsed.map(String).slice(0, 20) : [];
  const cites = Array.isArray(citations) ? citations.slice(0, 12) : [];

  try {
    const sessionRef = db.collection("adminAgentSessions").doc(sid);
    await sessionRef.set(
      {
        adminUid,
        surface,
        updatedAt: FieldValue.serverTimestamp(),
        createdAt: FieldValue.serverTimestamp(),
        lastPrompt: promptSafe.slice(0, 400),
        lastTools: tools,
      },
      { merge: true }
    );
    await sessionRef.collection("turns").doc(turnId).set({
      prompt: promptSafe,
      responseSummary: summarySafe,
      toolsUsed: tools,
      citations: cites,
      filters: filters || null,
      model: model || null,
      createdAt: FieldValue.serverTimestamp(),
    });
  } catch (err) {
    console.warn("admin_agent_fs_log_failed", err?.message || String(err));
  }

  try {
    const table = await ensureAdminAgentTable();
    await table.insert(
      [
        {
          sessionId: sid,
          turnId,
          adminUid: String(adminUid || ""),
          surface: String(surface),
          prompt: promptSafe,
          responseSummary: summarySafe,
          toolsUsedJson: JSON.stringify(tools),
          citationsJson: JSON.stringify(cites),
          filtersJson: filters ? JSON.stringify(filters).slice(0, 2000) : null,
          model: model ? String(model) : null,
          createdAt: BigQuery.timestamp(new Date()),
        },
      ],
      { skipInvalidRows: false, ignoreUnknownValues: true }
    );
  } catch (err) {
    console.warn("admin_agent_bq_log_failed", err?.message || String(err));
  }

  return { sessionId: sid, turnId };
}

module.exports = {
  logAdminAgentTurn,
  ensureAdminAgentTable,
  DATASET,
  TABLE,
};
