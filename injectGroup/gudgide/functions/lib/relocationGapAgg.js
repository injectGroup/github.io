/**
 * K-anonymised relocation gap aggregates (k ≥ 20).
 * Why: agent/product can answer "where do NG→UK students get stuck?" without
 * reading individual users/{uid}.relocationProfile documents.
 */
const { FieldValue } = require("firebase-admin/firestore");
const { BigQuery } = require("@google-cloud/bigquery");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const DATASET = process.env.ANALYTICS_BQ_DATASET || "gudgide_analytics";
const TABLE = "relocation_gap_agg";
const K_MIN = 20;

const GAP_FIELDS = [
  "highestQualification",
  "institution",
  "course",
  "jobTitle",
  "yearsExperience",
  "targetJob",
  "englishScore",
  "fundingSource",
  "openToOtherDestinations",
];

function bigquery() {
  return new BigQuery({ projectId: PROJECT });
}

async function ensureRelocationAggTable() {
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
          { name: "cellId", type: "STRING" },
          { name: "corridor", type: "STRING" },
          { name: "pathway", type: "STRING" },
          { name: "memberCount", type: "INTEGER" },
          { name: "gapFieldCountsJson", type: "STRING" },
          { name: "updatedAt", type: "TIMESTAMP" },
        ],
      },
    });
  }
  return table;
}

/**
 * Scan users with relocationProfile; aggregate missing/present fields by corridor×pathway.
 */
async function runRelocationGapAggJob(db, opts = {}) {
  const limit = Math.min(Number(opts.limit) || 500, 2000);
  const snap = await db
    .collection("users")
    .orderBy("relocationProfile.updatedAt", "desc")
    .limit(limit)
    .get()
    .catch(async () => {
      // Index may be missing — fall back to smaller unscoped sample.
      return db.collection("users").limit(limit).get();
    });

  /** @type {Map<string, { corridor: string, pathway: string, memberCount: number, gapCounts: Record<string, number> }>} */
  const cells = new Map();

  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const rp = data.relocationProfile;
    if (!rp || typeof rp !== "object" || Array.isArray(rp)) continue;
    const corridor = String(
      rp.corridor || data.destinationCountry || data.corridor || "UNK"
    )
      .toUpperCase()
      .slice(0, 8);
    const pathway = String(rp.pathway || data.pathway || "unknown").slice(0, 40);
    const key = `${corridor}__${pathway}`;
    if (!cells.has(key)) {
      cells.set(key, {
        corridor,
        pathway,
        memberCount: 0,
        gapCounts: Object.fromEntries(GAP_FIELDS.map((f) => [f, 0])),
      });
    }
    const cell = cells.get(key);
    cell.memberCount += 1;
    for (const field of GAP_FIELDS) {
      const v = rp[field];
      const empty =
        v == null ||
        v === "" ||
        (typeof v === "string" && !v.trim());
      if (empty) cell.gapCounts[field] += 1;
    }
  }

  let written = 0;
  let suppressed = 0;
  const table = await ensureRelocationAggTable().catch(() => null);

  for (const [cellId, cell] of cells.entries()) {
    if (cell.memberCount < K_MIN) {
      suppressed += 1;
      // Why: delete stale public cell if it dropped below k.
      await db.collection("relocationGapAgg").doc(cellId).delete().catch(() => {});
      continue;
    }
    const payload = {
      corridor: cell.corridor,
      pathway: cell.pathway,
      memberCount: cell.memberCount,
      gapFieldCounts: cell.gapCounts,
      kMin: K_MIN,
      updatedAt: FieldValue.serverTimestamp(),
    };
    await db.collection("relocationGapAgg").doc(cellId).set(payload, { merge: true });
    written += 1;
    if (table) {
      try {
        await table.insert(
          [
            {
              cellId,
              corridor: cell.corridor,
              pathway: cell.pathway,
              memberCount: cell.memberCount,
              gapFieldCountsJson: JSON.stringify(cell.gapCounts),
              updatedAt: BigQuery.timestamp(new Date()),
            },
          ],
          { ignoreUnknownValues: true }
        );
      } catch (err) {
        console.warn("relocation_gap_bq_insert_failed", err?.message || String(err));
      }
    }
  }

  return { ok: true, cellsSeen: cells.size, written, suppressed, kMin: K_MIN };
}

module.exports = {
  runRelocationGapAggJob,
  K_MIN,
  GAP_FIELDS,
};
