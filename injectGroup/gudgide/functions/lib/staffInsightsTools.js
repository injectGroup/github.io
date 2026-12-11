/**
 * Read-only tools for ragChat surface staff_insights (Admin Intelligence Layer).
 * Why: agent must cite Firestore/BQ evidence; never write clusters or PII profiles.
 */
const { FieldValue } = require("firebase-admin/firestore");
const {
  runVerifiedAnalyticsQuery,
} = require("./verifiedAnalyticsQueries");

const BUILD_THRESHOLD = 20;

function anonymiseInsight(data) {
  return {
    title: String(data.taskTitle || data.title || "Insight").slice(0, 120),
    summary: String(data.summary || "").slice(0, 280),
    corridor: data.corridor || null,
    pathway: data.pathway || null,
    stageId: data.stageId || null,
    bank: data.bank || null,
    processingDays: data.processingDays ?? null,
    processingUnit: data.processingUnit || null,
    source: data.source || null,
    // Why: never return userId / emails to the model.
  };
}

async function readProblemClusters(db, args = {}) {
  const status = args.status ? String(args.status) : null;
  const corridor = args.corridor ? String(args.corridor).toUpperCase() : null;
  const limit = Math.min(Number(args.limit) || 40, 80);
  const snap = await db.collection("problemClusters").limit(80).get();
  const clusters = [];
  for (const doc of snap.docs) {
    const d = doc.data() || {};
    const uniqueCount =
      Number(d.uniqueCount) ||
      (Array.isArray(d.uniqueUserIds) ? d.uniqueUserIds.length : 0);
    const st = String(d.status || "monitoring");
    if (status && st !== status) continue;
    const breakdown = d.corridorBreakdown || {};
    if (corridor && corridor !== "ALL") {
      const cCount = Number(breakdown[corridor] || breakdown[corridor.toLowerCase()] || 0);
      if (!cCount && String(d.corridor || "").toUpperCase() !== corridor) {
        // Keep if no corridor filter data but status matched — still useful.
        if (Object.keys(breakdown).length) continue;
      }
    }
    clusters.push({
      id: doc.id,
      title: String(d.title || doc.id),
      subCategory: d.subCategory || null,
      status: st,
      uniqueCount,
      buildThreshold: BUILD_THRESHOLD,
      readyToBuild:
        st === "ready_to_build" || uniqueCount >= BUILD_THRESHOLD,
      sampleQuotes: Array.isArray(d.sampleQuotes)
        ? d.sampleQuotes.map((q) => String(q).slice(0, 160)).slice(0, 5)
        : [],
      corridorBreakdown: breakdown,
      yuzuTaskId: d.yuzuTaskId || null,
      roadmapNote: d.roadmapNote || null,
      shippedRelease: d.shippedRelease || null,
    });
    if (clusters.length >= limit) break;
  }
  clusters.sort((a, b) => b.uniqueCount - a.uniqueCount);
  return {
    ok: true,
    buildThreshold: BUILD_THRESHOLD,
    rollingWindowDays: 30,
    clusters,
  };
}

async function readSafetyFlags(db, args = {}) {
  const limit = Math.min(Number(args.limit) || 20, 40);
  const snap = await db
    .collection("moderationFlags")
    .where("status", "==", "open")
    .limit(limit)
    .get();
  const flags = snap.docs.map((doc) => {
    const d = doc.data() || {};
    return {
      id: doc.id,
      reason: String(d.reason || "flag").slice(0, 120),
      snippet: String(d.text || d.snippet || "").slice(0, 200),
      subCategory: d.subCategory || null,
      roomId: d.roomId || null,
    };
  });
  return { ok: true, openCount: flags.length, flags };
}

async function readJourneyInsights(db, args = {}) {
  const limit = Math.min(Number(args.limit) || 30, 50);
  const corridor = args.corridor ? String(args.corridor).toUpperCase() : null;
  let query = db.collection("journeyInsights").orderBy("createdAt", "desc").limit(limit);
  const snap = await query.get();
  const rows = [];
  for (const doc of snap.docs) {
    const d = doc.data() || {};
    if (corridor && String(d.corridor || "").toUpperCase() !== corridor) continue;
    rows.push(anonymiseInsight(d));
  }
  return { ok: true, count: rows.length, insights: rows };
}

/**
 * Staff Insights: JRN-001 phased R&D board + gated funnel metrics.
 */
async function readJourneyRd(db) {
  const journeyRd = require("./journeyRd");
  return journeyRd.readJourneyRdBoard(db);
}

/**
 * Staff Insights: journey_funnel BigQuery stuck-points (hashed uids only).
 */
async function readJourneyFunnel(args = {}) {
  const { queryJourneyFunnelStuck } = require("./journeyFunnelBq");
  return queryJourneyFunnelStuck(args);
}

async function listEmergingSignals(db, args = {}) {
  const limit = Math.min(Number(args.limit) || 20, 40);
  const snap = await db
    .collection("emergingSignals")
    .orderBy("uniqueApprox", "desc")
    .limit(limit)
    .get()
    .catch(async () =>
      db.collection("emergingSignals").limit(limit).get()
    );
  const signals = snap.docs.map((doc) => {
    const d = doc.data() || {};
    return {
      id: doc.id,
      theme: String(d.theme || doc.id).slice(0, 160),
      uniqueApprox: Number(d.uniqueApprox) || 0,
      sampleQuotes: Array.isArray(d.sampleQuotes)
        ? d.sampleQuotes.map((q) => String(q).slice(0, 160)).slice(0, 3)
        : [],
      status: d.status || "emerging",
      layer: "b",
    };
  });
  return { ok: true, signals };
}

async function getRelocationGapAggregate(db, args = {}) {
  const corridor = args.corridor ? String(args.corridor).toUpperCase() : "ALL";
  const pathway = args.pathway ? String(args.pathway) : "ALL";
  const docId = `${corridor}__${pathway}`;
  const snap = await db.collection("relocationGapAgg").doc(docId).get();
  if (!snap.exists) {
    // Fall back to latest rollup summary doc.
    const latest = await db
      .collection("relocationGapAgg")
      .orderBy("updatedAt", "desc")
      .limit(5)
      .get()
      .catch(() => null);
    if (!latest || latest.empty) {
      return {
        ok: true,
        available: false,
        message: "No k-anonymised relocation aggregates yet (run weekly job).",
      };
    }
    return {
      ok: true,
      available: true,
      cells: latest.docs.map((d) => ({ id: d.id, ...(d.data() || {}) })),
    };
  }
  const data = snap.data() || {};
  if ((Number(data.memberCount) || 0) < 20) {
    return {
      ok: true,
      available: false,
      message: "Cell below k=20 — suppressed.",
    };
  }
  return { ok: true, available: true, cell: { id: snap.id, ...data } };
}

async function queryAnalyticsVerified(db, args = {}) {
  const queryId = String(args.queryId || "").trim();
  const params = args.params && typeof args.params === "object" ? args.params : {};
  return runVerifiedAnalyticsQuery(queryId, params);
}

/**
 * Structured proposal helpers — return draft JSON only (no Firestore write).
 */
function proposeBuildSpec(args = {}) {
  const clusterId = String(args.clusterId || "").trim();
  const problem = String(args.problem || "").trim().slice(0, 500);
  const evidence = String(args.evidence || "").trim().slice(0, 800);
  const feature = String(args.proposedFeature || "").trim().slice(0, 500);
  const metric = String(args.successMetric || "").trim().slice(0, 300);
  const risks = String(args.risks || "").trim().slice(0, 400);
  if (!problem || !feature) {
    return { ok: false, error: "problem and proposedFeature required" };
  }
  return {
    ok: true,
    draft: true,
    proposalType: "build_spec",
    proposal: {
      clusterId: clusterId || null,
      problem,
      evidence,
      proposedFeature: feature,
      successMetric: metric || "Drop in unique cluster mentions over 30d",
      risks: risks || "Insufficient evidence — validate with staff",
      falsifyIf: String(args.falsifyIf || "Unique mentions do not drop after ship").slice(0, 300),
      northStarNote: "Do not build below 20 unique / 30d unless safety.",
    },
  };
}

function proposeKnowledgeReview(args = {}) {
  const claim = String(args.claim || "").trim().slice(0, 500);
  const reason = String(args.reason || "").trim().slice(0, 400);
  if (!claim) return { ok: false, error: "claim required" };
  return {
    ok: true,
    draft: true,
    proposalType: "knowledge_review",
    proposal: {
      claim,
      reason: reason || "Staff should verify against Tier-1 corpus",
      suggestedDeepLink: "admin.knowledge.reviews",
    },
  };
}

/**
 * Optional admin feedback on a prior session turn (human-initiated callable).
 */
async function recordAdminAgentFeedback(db, adminUid, { sessionId, turnId, rating, correction }) {
  const sid = String(sessionId || "").trim();
  if (!sid) return { ok: false, error: "sessionId required" };
  const r = String(rating || "").toLowerCase();
  if (!["up", "down"].includes(r)) return { ok: false, error: "rating must be up|down" };
  const ref = db.collection("adminAgentSessions").doc(sid);
  await ref.set(
    {
      feedback: {
        turnId: turnId || null,
        rating: r,
        correction: String(correction || "").slice(0, 1000),
        byUid: adminUid,
        at: FieldValue.serverTimestamp(),
      },
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, sessionId: sid, rating: r };
}

module.exports = {
  BUILD_THRESHOLD,
  readProblemClusters,
  readSafetyFlags,
  readJourneyInsights,
  readJourneyRd,
  readJourneyFunnel,
  listEmergingSignals,
  getRelocationGapAggregate,
  queryAnalyticsVerified,
  proposeBuildSpec,
  proposeKnowledgeReview,
  recordAdminAgentFeedback,
};
