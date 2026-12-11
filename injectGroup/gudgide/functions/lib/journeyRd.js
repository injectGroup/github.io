/**
 * Journey Path R&D board (JRN-001 §3.5) — staff research surface.
 *
 * Why: automate the phased roadmap + risk validation as AI/data gathering
 * without rewriting the member Journey stack. Metrics stay gated until a
 * minimum unique Journey cohort exists (same north-star as Build Solution k=20).
 */
const { FieldValue } = require("firebase-admin/firestore");

const BOARD_COLLECTION = "journeyRd";
const BOARD_DOC = "board";
const METRICS_DOC = "metrics";

/** Align with keyword Build Solution / relocationGapAgg k-anon. */
const MIN_UNIQUE_USERS = 20;

const PHASE_STATUSES = new Set([
  "todo",
  "in_progress",
  "validating",
  "done",
  "killed",
  "deferred",
]);

const RISK_STATUSES = new Set([
  "open",
  "validating",
  "passed",
  "failed",
  "mitigated",
  "deferred",
]);

function defaultPhases() {
  return [
    {
      id: "phase-0",
      number: 0,
      title: "Validate the retention assumption",
      windowWeeks: "2–3",
      goal:
        "Kill or confirm binge-then-churn: users who clear available tasks leave before the next real-world date.",
      build:
        "Throwaway Between Stages for one corridor (NG→UK students) + Stage 3; compare 7-day return vs empty state.",
      successCriterion: "≥30% relative lift in 7-day return with Between Stages.",
      killCriterion:
        "If 7-day return lift <15%, redesign the between-stages loop before scaling.",
      status: "todo",
      staffNote: "",
    },
    {
      id: "phase-1",
      number: 1,
      title: "MVP hardening",
      windowWeeks: "4–6",
      goal:
        "stageProgress denormalization, scheduledNotices mirror, Cloud-Function Verified + DLP path, journey_funnel BigQuery.",
      build:
        "Keep Between Stages behind a flag for the Phase 0 cohort until metrics clear the retention risk.",
      successCriterion:
        "Overview is single-doc reads; notices reconcile on app open; Verified is Functions-only; funnel export lands in BQ.",
      killCriterion:
        "If p95 Overview load stays >400ms after stageProgress, stop scaling Journey UI until fixed.",
      status: "todo",
      staffNote: "",
    },
    {
      id: "phase-2",
      number: 2,
      title: "Verification and revision integrity",
      windowWeeks: "6–8",
      goal:
        "Proof tiers 0/1/2, revision severity (non-blocking), SelfAttested track, Between Stages + Axis B peer bridge for all corridors.",
      build:
        "Ship tiered verification and revision scoping; Between Stages becomes the daily wait-room surface.",
      successCriterion:
        "Corrective revisions never block forward stages; SelfAttested is visually de-emphasised vs Verified.",
      killCriterion:
        "If >30% of substantive revisions are abandoned >14 days, revise severity policy before broader rollout.",
      status: "todo",
      staffNote: "",
    },
    {
      id: "phase-3",
      number: 3,
      title: "Scale and lifetime loop",
      windowWeeks: "8–12",
      goal:
        "Weekly journeyEnrichment, lifetime medal celebrations as moment events, funnel/revision tools on Ask Insights; optional SFT after ≥500 labelled audits.",
      build:
        "Connect journey_funnel + journey_revisions to Admin Ask Insights; celebrate First 90 / 1 Year at award time only.",
      successCriterion:
        "Ask Insights cites funnel stuck-points; lifetime medals are identity moments, not countdown nags.",
      killCriterion:
        "If proof-audit false-pass rate stays >20% after Tier 2, freeze medal weight until external confirmation ships.",
      status: "todo",
      staffNote: "",
    },
  ];
}

function defaultRisks() {
  return [
    {
      id: "binge-then-churn",
      title: "Binge-then-churn",
      whyExistential:
        "If users clear Stages 1–3 and leave, the lifetime engagement thesis is false.",
      validation: "Phase 0 Between Stages A/B on 7-day return.",
      killCriterion: "7-day return lift <15% → redesign between-stages before scaling.",
      status: "open",
      staffNote: "",
      relatedPhaseId: "phase-0",
    },
    {
      id: "proof-fraud",
      title: "Proof fraud",
      whyExistential:
        "If Axis A can be gamed, dossier / mentorship / Sovereign lose meaning.",
      validation: "Red-team audit with ~20 fabricated submissions.",
      killCriterion: ">20% pass audit → add Tier 2 external confirmation before medals.",
      status: "open",
      staffNote: "",
      relatedPhaseId: "phase-2",
    },
    {
      id: "revision-rage",
      title: "Revision rage",
      whyExistential:
        "Upstream edits that feel like punishment drive churn and support load.",
      validation: "Instrument revision resolution time and drop-off.",
      killCriterion:
        ">30% of substantive revisions abandoned >14 days → revise severity policy.",
      status: "open",
      staffNote: "",
      relatedPhaseId: "phase-2",
    },
    {
      id: "notification-loss",
      title: "Notification loss",
      whyExistential:
        "Reminders that vanish on reinstall cause missed real-world dates.",
      validation: "Test reinstall / device-switch + scheduledNotices reconciliation.",
      killCriterion:
        "Reconciliation fails on >5% of devices → consider FCM for critical notices only.",
      status: "open",
      staffNote: "",
      relatedPhaseId: "phase-1",
    },
    {
      id: "read-cost",
      title: "Data model read cost",
      whyExistential:
        "Overview fan-out (~100 task reads) is a latency and cost problem at scale.",
      validation: "Load-test with ~10k synthetic users; ship stageProgress.",
      killCriterion: "p95 Overview load >400ms → ship stageProgress before scaling.",
      status: "open",
      staffNote: "",
      relatedPhaseId: "phase-1",
    },
  ];
}

function evaluateGatheringGate(uniqueUsers, minUsers = MIN_UNIQUE_USERS) {
  const unique = Math.max(0, Number(uniqueUsers) || 0);
  const min = Math.max(1, Number(minUsers) || MIN_UNIQUE_USERS);
  const gatheringActive = unique >= min;
  return {
    gatheringActive,
    remaining: Math.max(0, min - unique),
    progress: Math.min(1, unique / min),
  };
}

function isBingeWaitCandidate(journey) {
  if (!journey || typeof journey !== "object") return false;
  if (journey.arrivedAt) return false;
  const active = String(journey.activeStageId || "stage-1");
  if (!/^stage-[123]$/.test(active)) return false;
  const statusMap = journey.stageStatus || {};
  const ui = String(statusMap[active] || "").toLowerCase();
  if (ui === "completed" || ui === "complete") return true;
  if (active === "stage-3" && (ui === "active" || ui === "")) {
    const s1 = String(statusMap["stage-1"] || "").toLowerCase();
    const s2 = String(statusMap["stage-2"] || "").toLowerCase();
    if (
      (s1 === "completed" || s1 === "skippedunverified" || s1 === "skipped_unverified") &&
      (s2 === "completed" || s2 === "skippedunverified" || s2 === "skipped_unverified")
    ) {
      return true;
    }
  }
  return false;
}

function aggregateJourneyRdMetrics(journeys, opts = {}) {
  const minUniqueUsers = Number(opts.minUniqueUsers) || MIN_UNIQUE_USERS;
  const list = Array.isArray(journeys) ? journeys : [];
  const uniqueJourneyUsers = list.length;
  const gate = evaluateGatheringGate(uniqueJourneyUsers, minUniqueUsers);

  const stageActiveMix = {};
  const stageCompletedMix = {};
  let bingeWaitCount = 0;
  let withArrivedAt = 0;
  let skippedUnverifiedUsers = 0;

  for (const j of list) {
    const active = String(j.activeStageId || "stage-1");
    stageActiveMix[active] = (stageActiveMix[active] || 0) + 1;
    const statusMap = j.stageStatus || {};
    for (const [stageId, raw] of Object.entries(statusMap)) {
      const ui = String(raw || "").toLowerCase();
      if (ui === "completed" || ui === "complete") {
        stageCompletedMix[stageId] = (stageCompletedMix[stageId] || 0) + 1;
      }
      if (
        ui === "skippedunverified" ||
        ui === "skipped_unverified" ||
        ui === "skipped"
      ) {
        skippedUnverifiedUsers += 1;
        break;
      }
    }
    if (j.arrivedAt) withArrivedAt += 1;
    if (isBingeWaitCandidate(j)) bingeWaitCount += 1;
  }

  const base = {
    uniqueJourneyUsers,
    minUniqueUsers,
    gatheringActive: gate.gatheringActive,
    remainingToThreshold: gate.remaining,
    thresholdProgress: gate.progress,
    sampleSize: uniqueJourneyUsers,
  };

  if (!gate.gatheringActive) {
    return {
      ...base,
      metricsSuppressed: true,
      suppressReason: `Need ${gate.remaining} more unique Journey member${
        gate.remaining === 1 ? "" : "s"
      } before funnel metrics populate (min ${minUniqueUsers}).`,
      bingeWaitEstimate: null,
      stageActiveMix: {},
      stageCompletedMix: {},
      withArrivedAt: 0,
      skippedUnverifiedUsers: 0,
      needsRevisionApprox: null,
    };
  }

  return {
    ...base,
    metricsSuppressed: false,
    suppressReason: null,
    bingeWaitEstimate: {
      count: bingeWaitCount,
      shareOfUnique:
        uniqueJourneyUsers > 0
          ? Math.round((bingeWaitCount / uniqueJourneyUsers) * 1000) / 1000
          : 0,
      definition:
        "Pre-arrival members whose Stage 1–3 UI looks cleared/parked without arrivedAt — Phase 0 retention risk cohort.",
    },
    stageActiveMix,
    stageCompletedMix,
    withArrivedAt,
    skippedUnverifiedUsers,
    needsRevisionApprox: null,
  };
}

function boardRef(db) {
  return db.collection(BOARD_COLLECTION).doc(BOARD_DOC);
}

function metricsRef(db) {
  return db.collection(BOARD_COLLECTION).doc(METRICS_DOC);
}

async function ensureJourneyRdBoard(db) {
  const ref = boardRef(db);
  const snap = await ref.get();
  const defaultsPhases = defaultPhases();
  const defaultsRisks = defaultRisks();
  if (!snap.exists) {
    const payload = {
      documentId: "JRN-001",
      version: "1.0",
      title: "Journey Path — Phased R&D roadmap",
      minUniqueUsers: MIN_UNIQUE_USERS,
      schemaVersion: 1,
      phases: defaultsPhases,
      risks: defaultsRisks,
      createdAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    };
    await ref.set(payload);
    return { seeded: true, board: payload };
  }

  const data = snap.data() || {};
  const existingPhases = Array.isArray(data.phases) ? data.phases : [];
  const existingRisks = Array.isArray(data.risks) ? data.risks : [];
  const byId = (rows) =>
    Object.fromEntries(
      rows.filter((r) => r && r.id).map((r) => [String(r.id), r])
    );
  const phaseMap = byId(existingPhases);
  const riskMap = byId(existingRisks);

  const phases = defaultsPhases.map((p) => {
    const prev = phaseMap[p.id] || {};
    return {
      ...p,
      status: PHASE_STATUSES.has(String(prev.status || ""))
        ? String(prev.status)
        : p.status,
      staffNote: String(prev.staffNote || "").slice(0, 2000),
      updatedAt: prev.updatedAt || null,
      updatedBy: prev.updatedBy || null,
    };
  });
  const risks = defaultsRisks.map((r) => {
    const prev = riskMap[r.id] || {};
    return {
      ...r,
      status: RISK_STATUSES.has(String(prev.status || ""))
        ? String(prev.status)
        : r.status,
      staffNote: String(prev.staffNote || "").slice(0, 2000),
      updatedAt: prev.updatedAt || null,
      updatedBy: prev.updatedBy || null,
    };
  });

  const patch = {
    documentId: "JRN-001",
    version: "1.0",
    title: "Journey Path — Phased R&D roadmap",
    minUniqueUsers: MIN_UNIQUE_USERS,
    schemaVersion: 1,
    phases,
    risks,
    updatedAt: FieldValue.serverTimestamp(),
  };
  await ref.set(patch, { merge: true });
  return { seeded: false, board: { ...data, ...patch } };
}

async function runJourneyRdRollup(db, opts = {}) {
  await ensureJourneyRdBoard(db);
  const limit = Math.min(Number(opts.limit) || 2000, 5000);
  const snap = await db.collection("journeys").limit(limit).get();
  const journeys = snap.docs.map((d) => d.data() || {});
  const metrics = aggregateJourneyRdMetrics(journeys, {
    minUniqueUsers: MIN_UNIQUE_USERS,
  });

  let needsRevisionApprox = null;
  if (metrics.gatheringActive) {
    try {
      const rev = await db
        .collectionGroup("tasks")
        .where("status", "==", "needsRevision")
        .limit(500)
        .get();
      needsRevisionApprox = rev.size;
    } catch (err) {
      console.warn(
        "journey_rd_needs_revision_skip",
        err?.message || String(err)
      );
      needsRevisionApprox = null;
    }
  }

  const payload = {
    ...metrics,
    needsRevisionApprox,
    schemaVersion: 1,
    source: "journeys_scan",
    scannedAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  };
  await metricsRef(db).set(payload, { merge: true });
  return {
    ok: true,
    uniqueJourneyUsers: metrics.uniqueJourneyUsers,
    gatheringActive: metrics.gatheringActive,
    remainingToThreshold: metrics.remainingToThreshold,
    bingeWaitCount: metrics.bingeWaitEstimate?.count ?? null,
    needsRevisionApprox,
  };
}

async function updateJourneyRdItem(db, staffUid, args = {}) {
  const kind = String(args.kind || "").toLowerCase();
  const id = String(args.id || "").trim();
  const status = String(args.status || "").trim();
  const staffNote =
    args.staffNote != null ? String(args.staffNote).slice(0, 2000) : undefined;

  if (!["phase", "risk"].includes(kind)) {
    return { ok: false, error: "kind must be phase|risk" };
  }
  if (!id) return { ok: false, error: "id required" };

  await ensureJourneyRdBoard(db);
  const ref = boardRef(db);
  const snap = await ref.get();
  const data = snap.data() || {};
  const key = kind === "phase" ? "phases" : "risks";
  const allowed = kind === "phase" ? PHASE_STATUSES : RISK_STATUSES;
  const rows = Array.isArray(data[key]) ? [...data[key]] : [];
  const idx = rows.findIndex((r) => String(r?.id) === id);
  if (idx < 0) return { ok: false, error: `${kind} not found: ${id}` };

  if (status && !allowed.has(status)) {
    return {
      ok: false,
      error: `Invalid status. Allowed: ${[...allowed].join(", ")}`,
    };
  }

  const next = { ...rows[idx] };
  if (status) next.status = status;
  if (staffNote !== undefined) next.staffNote = staffNote;
  next.updatedAt = new Date().toISOString();
  next.updatedBy = staffUid;
  rows[idx] = next;

  await ref.set(
    {
      [key]: rows,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, kind, id, item: next };
}

async function readJourneyRdBoard(db) {
  await ensureJourneyRdBoard(db);
  const [boardSnap, metricsSnap] = await Promise.all([
    boardRef(db).get(),
    metricsRef(db).get(),
  ]);
  const board = boardSnap.data() || {};
  const metrics = metricsSnap.exists ? metricsSnap.data() || {} : null;
  const unique = Number(metrics?.uniqueJourneyUsers) || 0;
  const gate = evaluateGatheringGate(
    unique,
    Number(board.minUniqueUsers) || MIN_UNIQUE_USERS
  );
  return {
    ok: true,
    documentId: board.documentId || "JRN-001",
    title: board.title || "Journey Path — Phased R&D roadmap",
    minUniqueUsers: Number(board.minUniqueUsers) || MIN_UNIQUE_USERS,
    phases: Array.isArray(board.phases) ? board.phases : defaultPhases(),
    risks: Array.isArray(board.risks) ? board.risks : defaultRisks(),
    metrics: metrics
      ? {
          uniqueJourneyUsers: unique,
          gatheringActive: Boolean(metrics.gatheringActive),
          remainingToThreshold:
            metrics.remainingToThreshold ?? gate.remaining,
          thresholdProgress: metrics.thresholdProgress ?? gate.progress,
          metricsSuppressed: Boolean(metrics.metricsSuppressed),
          suppressReason: metrics.suppressReason || null,
          bingeWaitEstimate: metrics.bingeWaitEstimate || null,
          stageActiveMix: metrics.stageActiveMix || {},
          stageCompletedMix: metrics.stageCompletedMix || {},
          withArrivedAt: Number(metrics.withArrivedAt) || 0,
          skippedUnverifiedUsers: Number(metrics.skippedUnverifiedUsers) || 0,
          needsRevisionApprox:
            metrics.needsRevisionApprox == null
              ? null
              : Number(metrics.needsRevisionApprox),
          scannedAt: metrics.scannedAt || null,
        }
      : {
          uniqueJourneyUsers: 0,
          gatheringActive: false,
          remainingToThreshold: MIN_UNIQUE_USERS,
          thresholdProgress: 0,
          metricsSuppressed: true,
          suppressReason: `No rollup yet. Need ${MIN_UNIQUE_USERS} unique Journey members before metrics populate.`,
          bingeWaitEstimate: null,
          stageActiveMix: {},
          stageCompletedMix: {},
          withArrivedAt: 0,
          skippedUnverifiedUsers: 0,
          needsRevisionApprox: null,
          scannedAt: null,
        },
  };
}

module.exports = {
  BOARD_COLLECTION,
  BOARD_DOC,
  METRICS_DOC,
  MIN_UNIQUE_USERS,
  PHASE_STATUSES,
  RISK_STATUSES,
  defaultPhases,
  defaultRisks,
  evaluateGatheringGate,
  isBingeWaitCandidate,
  aggregateJourneyRdMetrics,
  ensureJourneyRdBoard,
  runJourneyRdRollup,
  updateJourneyRdItem,
  readJourneyRdBoard,
};
