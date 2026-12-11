/**
 * Functions-owned Journey Verified + stageProgress + funnel (JRN-001).
 * Why: clients must not promote tasks to verified/self_attested in Firestore.
 */
const { FieldValue } = require("firebase-admin/firestore");
const { evaluateJourneyTaskAudit } = require("./journeyTaskAudit");
const {
  scrubJourneySubmissionText,
  resolveProofTier,
  classifyRevisionSeverity,
} = require("./journeyProofDlp");
const { insertJourneyFunnelRow } = require("./journeyFunnelBq");

const ADVISORS_ENABLED = process.env.GUDGIDE_FEATURE_ADVISORS === "1";
const TIER2_ENABLED = process.env.GUDGIDE_FEATURE_JOURNEY_TIER2 !== "0";

/**
 * Recompute denormalized stageProgress from task docs.
 * @param {FirebaseFirestore.Firestore} db
 * @param {string} uid
 */
async function recomputeStageProgress(db, uid) {
  const snap = await db.collection("journeys").doc(uid).collection("tasks").get();
  const byStage = new Map();
  for (const doc of snap.docs) {
    const d = doc.data() || {};
    const stageId = String(d.stageId || "").trim();
    if (!stageId) continue;
    const kind = String(d.kind || "");
    if (!ADVISORS_ENABLED && kind === "advisorCheckpoint") continue;
    if (!byStage.has(stageId)) byStage.set(stageId, []);
    byStage.get(stageId).push(d);
  }
  const journeySnap = await db.collection("journeys").doc(uid).get();
  const stageStatus = (journeySnap.data() || {}).stageStatus || {};
  const out = {};
  for (const [stageId, tasks] of byStage.entries()) {
    const total = tasks.length;
    let completed = 0;
    let anySelf = false;
    for (const t of tasks) {
      const st = String(t.status || "");
      if (st === "verified" || st === "self_attested") {
        completed += 1;
        if (st === "self_attested" || t.proofTier === "self_attested") {
          anySelf = true;
        }
      }
    }
    const ui = String(stageStatus[stageId] || "");
    let verificationState = "empty";
    if (total === 0) verificationState = "empty";
    else if (completed >= total && ui === "completed") {
      verificationState = anySelf ? "self_attested" : "verified";
    } else if (completed > 0) verificationState = "in_progress";
    out[stageId] = { completed, total, verificationState };
  }
  await db.collection("journeys").doc(uid).set(
    {
      stageProgress: out,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return out;
}

/**
 * Upsert a durable notice mirror for Workspace / Between Stages reminders.
 */
async function upsertScheduledNotice(db, uid, notice) {
  const id = String(notice.id || "").trim().slice(0, 80);
  if (!id) return null;
  const fireAt = notice.fireAt instanceof Date ? notice.fireAt : new Date(notice.fireAt);
  if (Number.isNaN(fireAt.getTime())) return null;
  const ref = db
    .collection("journeys")
    .doc(uid)
    .collection("scheduledNotices")
    .doc(id);
  await ref.set(
    {
      id,
      title: String(notice.title || "gudgide reminder").slice(0, 120),
      body: String(notice.body || "").slice(0, 280),
      deepLink: String(notice.deepLink || "workspace.calendar").slice(0, 80),
      fireAt,
      source: String(notice.source || "journey").slice(0, 40),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return id;
}

/**
 * Finalize a Journey task submission (audit + write Verified / needs_revision).
 */
async function finalizeJourneyTaskSubmission(db, uid, data = {}) {
  const taskId = String(data.taskId || "")
    .trim()
    .replace(/[^a-zA-Z0-9_-]/g, "_")
    .slice(0, 80);
  if (!taskId) {
    const err = new Error("taskId required");
    err.code = "invalid-argument";
    throw err;
  }

  const title = String(data.title || "").trim();
  const kind = String(data.kind || "").trim();
  const pathway = String(data.pathway || "").trim();
  const corridor = String(data.corridor || "").trim();
  const stageId = String(data.stageId || "").trim();
  const attachedFileUrl = String(data.attachedFileUrl || "").trim();
  const externalConfirmationRef = String(
    data.externalConfirmationRef || ""
  ).trim();
  const selfAttested = data.selfAttested === true;

  const scrubbed = scrubJourneySubmissionText(
    String(data.submissionText || "")
  );
  const submissionText = scrubbed.clean;

  const taskRef = db
    .collection("journeys")
    .doc(uid)
    .collection("tasks")
    .doc(taskId);

  let status;
  let feedback;
  let freeze = false;
  let reason = "ok";
  let proofTier;
  let revision = null;

  if (selfAttested) {
    status = "self_attested";
    feedback =
      "Self-attested. This step counts for your plan but does not add Axis A medal weight.";
    proofTier = "self_attested";
  } else if (kind === "learn") {
    status = "verified";
    feedback = "Briefing acknowledged.";
    proofTier = "tier0";
  } else {
    const audit = evaluateJourneyTaskAudit({
      taskId,
      title,
      kind,
      submissionText,
      attachedFileUrl,
      advisorsEnabled: ADVISORS_ENABLED,
    });
    freeze = !!audit.freeze;
    reason = audit.reason || "ok";
    feedback = audit.feedback;
    if (audit.verified) {
      status = "verified";
      proofTier = resolveProofTier({
        kind,
        externalConfirmationRef,
        tier2Enabled: TIER2_ENABLED,
      });
    } else {
      status = "needs_revision";
      proofTier = resolveProofTier({
        kind,
        externalConfirmationRef,
        tier2Enabled: TIER2_ENABLED,
      });
      const severity = classifyRevisionSeverity(audit);
      revision = {
        severity,
        reason: reason,
      };
    }
  }

  if (scrubbed.hits.length) {
    feedback = `${feedback} (Sensitive ID-like text was redacted from the stored answer.)`;
  }

  const patch = {
    status,
    submissionText,
    attachedFileUrl,
    aiAuditFeedback: feedback,
    proofTier,
    updatedAt: FieldValue.serverTimestamp(),
  };
  if (externalConfirmationRef) {
    patch.externalConfirmationRef = externalConfirmationRef.slice(0, 64);
  }
  if (revision) {
    patch.revision = revision;
  } else {
    patch.revision = FieldValue.delete();
  }
  if (status === "verified" || status === "self_attested") {
    patch.completedAt = new Date().toISOString();
  }
  if (title) patch.title = title;
  if (kind) patch.kind = kind;
  if (stageId) patch.stageId = stageId;

  await taskRef.set(patch, { merge: true });

  const stageProgress = await recomputeStageProgress(db, uid);

  const eventId = `${uid.slice(0, 8)}_${taskId}_${status}_${Date.now()}`;
  try {
    await insertJourneyFunnelRow({
      eventId,
      userId: uid,
      eventType: "task_status",
      stageId,
      taskId,
      status,
      proofTier,
      revisionSeverity: revision?.severity || "",
      pathway,
      corridor,
    });
  } catch (err) {
    console.warn("journey_funnel_insert_failed", err?.message || String(err));
  }

  // Durable return / ACT notice when client supplies a remindAt.
  if (data.remindAt) {
    try {
      await upsertScheduledNotice(db, uid, {
        id: `act_${taskId}`,
        title: "gudgide Journey reminder",
        body: title || "Open Journey — an ACT date is coming up.",
        deepLink: "journey.overview",
        fireAt: data.remindAt,
        source: "between_stages",
      });
    } catch (err) {
      console.warn("scheduled_notice_upsert_failed", err?.message || String(err));
    }
  }

  return {
    ok: true,
    taskId,
    status,
    verified: status === "verified",
    selfAttested: status === "self_attested",
    freeze,
    feedback,
    proofTier,
    revision,
    dlpHits: scrubbed.hits,
    stageProgress,
  };
}

/**
 * Record Between Stages / binge-wait return instrumentation.
 */
async function recordJourneyFunnelEvent(db, uid, data = {}) {
  const eventType = String(data.eventType || "between_stages_return").slice(0, 80);
  const stageId = String(data.stageId || "").slice(0, 40);
  const pathway = String(data.pathway || "").slice(0, 40);
  const corridor = String(data.corridor || "").slice(0, 16);
  const eventId = `${uid.slice(0, 8)}_${eventType}_${Date.now()}`;
  await db
    .collection("journeys")
    .doc(uid)
    .collection("events")
    .doc(eventId)
    .set(
      {
        eventType,
        stageId,
        pathway,
        corridor,
        createdAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  try {
    await insertJourneyFunnelRow({
      eventId,
      userId: uid,
      eventType,
      stageId,
      status: String(data.status || "shown").slice(0, 40),
      pathway,
      corridor,
    });
  } catch (err) {
    console.warn("journey_funnel_event_failed", err?.message || String(err));
  }
  return { ok: true, eventId };
}

module.exports = {
  finalizeJourneyTaskSubmission,
  recomputeStageProgress,
  upsertScheduledNotice,
  recordJourneyFunnelEvent,
};
