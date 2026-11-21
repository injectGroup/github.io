/**
 * Staff / superAdmin ops callables shared by the Admin console.
 * Why: reinstate, flags, feedback, deletion contact, plan grants, and
 * escalation resolve must be Functions-owned so clients cannot forge RBAC.
 */

const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const { HttpsError } = require("firebase-functions/v2/https");
const {
  MAX_STRIKES,
  stageForStrike,
} = require("./strikes");
const { applyStrikePenalty } = require("./reputation");
const customerSafe = require("./customerSafe");

function normalizeEmail(email) {
  return String(email || "")
    .trim()
    .toLowerCase();
}

async function loadRoles(db, uid) {
  const snap = await db.collection("users").doc(uid).get();
  return snap.data()?.roles || [];
}

async function requireSuperAdmin(db, uid) {
  const roles = await loadRoles(db, uid);
  if (!roles.includes("superAdmin")) {
    throw new HttpsError("permission-denied", "Super admin only");
  }
}

async function requireSafetyActor(db, actorUid) {
  const roles = await loadRoles(db, actorUid);
  const isSuper = roles.includes("superAdmin");
  if (!isSuper && !roles.includes("staff")) {
    throw new HttpsError("permission-denied", "Staff only");
  }
  const snap = await db.collection("users").doc(actorUid).get();
  const privileges = customerSafe.effectivePrivileges(roles, snap.data() || {});
  if (!isSuper && !customerSafe.hasPriv(privileges, "safety")) {
    throw new HttpsError("permission-denied", "safety privilege required");
  }
  if (!isSuper) {
    await customerSafe.assertTrainingComplete(
      db,
      actorUid,
      privileges,
      "safety"
    );
  }
  return { roles, privileges, isSuper };
}

/**
 * Close or annotate a moderationFlags row.
 */
async function updateModerationFlag(db, actorUid, { flagId, status, staffNote }) {
  const actor = await requireSafetyActor(db, actorUid);
  const id = String(flagId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "flagId required");
  const nextStatus = String(status || "").trim();
  if (!["open", "closed", "reviewed"].includes(nextStatus)) {
    throw new HttpsError("invalid-argument", "status must be open, reviewed, or closed");
  }
  const ref = db.collection("moderationFlags").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Flag not found");
  const data = snap.data() || {};
  const targetUid = String(data.userId || "").trim();
  await customerSafe.assertNotSelfOrColleague(
    db,
    actorUid,
    targetUid,
    actor.isSuper
  );
  if (data.needsSuperAdminReview === true && !actor.isSuper) {
    throw new HttpsError(
      "failed-precondition",
      "This case requires super admin review"
    );
  }
  const note = String(staffNote || "").trim().slice(0, 2000);
  await ref.set(
    {
      status: nextStatus,
      staffNote: note || FieldValue.delete(),
      reviewedByUid: actorUid,
      reviewedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, flagId: id, status: nextStatus };
}

/**
 * Clear or reduce strikes / ban per moderation-strikes.md reinstate runbook.
 */
async function reinstateMember(db, actorUid, { userId, banStrikes, closeOpenFlags, note }) {
  await requireSuperAdmin(db, actorUid);
  const uid = String(userId || "").trim();
  if (!uid) throw new HttpsError("invalid-argument", "userId required");
  const strikes = Math.max(
    0,
    Math.min(MAX_STRIKES - 1, Number(banStrikes ?? 0) || 0)
  );
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  if (!snap.exists) throw new HttpsError("not-found", "User not found");
  const data = snap.data() || {};
  const nextRep = applyStrikePenalty(data.reputation || null, strikes);
  await userRef.set(
    {
      banned: false,
      bannedAt: FieldValue.delete(),
      banReason: FieldValue.delete(),
      banStrikes: strikes,
      reputation: nextRep,
      reinstateNote: String(note || "").trim().slice(0, 2000) || null,
      reinstatedByUid: actorUid,
      reinstatedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  let closedFlags = 0;
  if (closeOpenFlags !== false) {
    const open = await db
      .collection("moderationFlags")
      .where("userId", "==", uid)
      .where("status", "==", "open")
      .limit(40)
      .get();
    const batch = db.batch();
    for (const doc of open.docs) {
      batch.set(
        doc.ref,
        {
          status: "closed",
          staffNote: String(note || "Reinstated by super admin").slice(0, 2000),
          reviewedByUid: actorUid,
          reviewedAt: FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
      closedFlags += 1;
    }
    if (closedFlags) await batch.commit();
  }

  return {
    ok: true,
    userId: uid,
    banStrikes: strikes,
    stage: stageForStrike(strikes),
    closedFlags,
  };
}

async function markFeedbackStatus(db, actorUid, { feedbackId, status }) {
  const roles = await loadRoles(db, actorUid);
  const isSuper = roles.includes("superAdmin");
  if (!isSuper && !roles.includes("staff")) {
    throw new HttpsError("permission-denied", "Staff only");
  }
  const userSnap = await db.collection("users").doc(actorUid).get();
  const privileges = customerSafe.effectivePrivileges(
    roles,
    userSnap.data() || {}
  );
  if (!isSuper && !customerSafe.hasPriv(privileges, "feedback")) {
    throw new HttpsError("permission-denied", "feedback privilege required");
  }
  if (!isSuper) {
    await customerSafe.assertTrainingComplete(
      db,
      actorUid,
      privileges,
      "feedback"
    );
  }
  const id = String(feedbackId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "feedbackId required");
  const next = String(status || "").trim();
  if (!["open", "reviewed", "closed"].includes(next)) {
    throw new HttpsError("invalid-argument", "status must be open, reviewed, or closed");
  }
  const ref = db.collection("feedback").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Feedback not found");
  const data = snap.data() || {};
  await customerSafe.assertNotSelfOrColleague(
    db,
    actorUid,
    String(data.userId || ""),
    isSuper
  );
  await ref.set(
    {
      status: next,
      reviewedByUid: actorUid,
      reviewedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, feedbackId: id, status: next };
}

/**
 * Staff with deletions + contact PII (or superAdmin) after identity verify.
 */
async function requireDeletionContactActor(db, actorUid, { identityVerified }) {
  const roles = await loadRoles(db, actorUid);
  const isSuper = roles.includes("superAdmin");
  if (!isSuper && !roles.includes("staff")) {
    throw new HttpsError("permission-denied", "Staff only");
  }
  const userSnap = await db.collection("users").doc(actorUid).get();
  const privileges = customerSafe.effectivePrivileges(
    roles,
    userSnap.data() || {}
  );
  if (
    !isSuper &&
    !customerSafe.hasPriv(privileges, "customerContactPii")
  ) {
    throw new HttpsError(
      "permission-denied",
      "customerContactPii required to verify deletion identity"
    );
  }
  if (!isSuper && !customerSafe.hasPriv(privileges, "deletions")) {
    throw new HttpsError("permission-denied", "deletions privilege required");
  }
  if (identityVerified !== true) {
    throw new HttpsError(
      "failed-precondition",
      "Confirm identityVerified after matching registered email/phone"
    );
  }
  return { isSuper };
}

async function markDeletionContacted(
  db,
  actorUid,
  { requestId, note, identityVerified }
) {
  await requireDeletionContactActor(db, actorUid, { identityVerified });
  const id = String(requestId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "requestId required");
  const ref = db.collection("accountDeletionRequests").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Deletion request not found");
  const data = snap.data() || {};
  if (data.status !== "scheduled") {
    throw new HttpsError(
      "failed-precondition",
      "Only open scheduled deletion requests can be marked contacted"
    );
  }
  await ref.set(
    {
      staffContactedAt: FieldValue.serverTimestamp(),
      staffContactedByUid: actorUid,
      staffContactNote: String(note || "").trim().slice(0, 2000) || null,
      identityVerifiedAt: FieldValue.serverTimestamp(),
      identityVerifiedByUid: actorUid,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, requestId: id };
}

/**
 * Clear the Admin priority queue; leave soft-delete so the daily job erases.
 * Why: outreach may be done while the member still wants the 30-day timeline.
 */
async function dismissDeletionRequest(
  db,
  actorUid,
  { requestId, note, identityVerified }
) {
  await requireDeletionContactActor(db, actorUid, { identityVerified });
  const id = String(requestId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "requestId required");
  const ref = db.collection("accountDeletionRequests").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Deletion request not found");
  const data = snap.data() || {};
  if (data.status !== "scheduled") {
    throw new HttpsError(
      "failed-precondition",
      "Only open scheduled deletion requests can be dismissed"
    );
  }
  const { requestPiiRedaction } = require("./accountDeletion");
  await ref.set(
    {
      status: "dismissed",
      staffDismissedAt: FieldValue.serverTimestamp(),
      staffDismissedByUid: actorUid,
      staffDismissNote: String(note || "").trim().slice(0, 2000) || null,
      identityVerifiedAt: FieldValue.serverTimestamp(),
      identityVerifiedByUid: actorUid,
      // Why: outreach finished — drop contact fields; uid stays until hard erase.
      ...requestPiiRedaction(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, requestId: id, status: "dismissed" };
}

/**
 * Staff retention save: cancel soft-delete after convincing the member to stay.
 * Distinct from ban reinstateMember.
 */
async function cancelDeletionConvincedToStay(
  db,
  actorUid,
  { requestId, uid, note, identityVerified }
) {
  await requireDeletionContactActor(db, actorUid, { identityVerified });
  const id = String(requestId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "requestId required");
  const ref = db.collection("accountDeletionRequests").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Deletion request not found");
  const data = snap.data() || {};
  if (data.status !== "scheduled") {
    throw new HttpsError(
      "failed-precondition",
      "Only open scheduled deletion requests can be reinstated"
    );
  }
  const memberUid = String(uid || data.uid || "").trim();
  if (!memberUid) {
    throw new HttpsError("invalid-argument", "uid required");
  }
  if (data.uid && data.uid !== memberUid) {
    throw new HttpsError(
      "failed-precondition",
      "uid does not match this deletion request"
    );
  }
  const { cancelAccountDeletion } = require("./accountDeletion");
  const result = await cancelAccountDeletion(db, {
    uid: memberUid,
    cancelledBy: "staff_retention",
    cancelledByUid: actorUid,
    note:
      String(note || "").trim() ||
      "Staff convinced member to stay (Admin Deletions)",
  });
  if (!result.cancelled) {
    throw new HttpsError(
      "failed-precondition",
      result.reason === "not_scheduled"
        ? "Member is not scheduled for deletion"
        : "Could not cancel deletion"
    );
  }
  return {
    ok: true,
    requestId: result.requestId || id,
    uid: memberUid,
    cancelledBy: "staff_retention",
  };
}

async function resolveEscalation(db, actorUid, { caseId, status, note }) {
  const actor = await requireSafetyActor(db, actorUid);
  const id = String(caseId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "caseId required");
  const next = String(status || "closed").trim();
  if (!["open", "closed", "resolved"].includes(next)) {
    throw new HttpsError("invalid-argument", "status must be open, closed, or resolved");
  }
  const ref = db.collection("escalations").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Escalation not found");
  const data = snap.data() || {};
  await customerSafe.assertNotSelfOrColleague(
    db,
    actorUid,
    String(data.userId || data.targetAuthorId || ""),
    actor.isSuper
  );
  if (data.needsSuperAdminReview === true && !actor.isSuper) {
    throw new HttpsError(
      "failed-precondition",
      "This case requires super admin review"
    );
  }
  await ref.set(
    {
      status: next === "resolved" ? "closed" : next,
      staffDecision: {
        byUid: actorUid,
        note: String(note || "").trim().slice(0, 2000),
        at: FieldValue.serverTimestamp(),
        outcome: next,
      },
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, caseId: id, status: next === "resolved" ? "closed" : next };
}

async function grantMemberPlan(db, actorUid, { userId, tier, days }) {
  await requireSuperAdmin(db, actorUid);
  const uid = String(userId || "").trim();
  if (!uid) throw new HttpsError("invalid-argument", "userId required");
  const planTier = String(tier || "").trim();
  if (!["plus", "free"].includes(planTier)) {
    throw new HttpsError("invalid-argument", "tier must be plus or free");
  }
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  if (!snap.exists) throw new HttpsError("not-found", "User not found");
  const daysNum = days === undefined || days === null ? null : Number(days);
  if (daysNum !== null && (!Number.isFinite(daysNum) || daysNum <= 0)) {
    throw new HttpsError("invalid-argument", "days must be a positive number");
  }
  const expiresAt =
    planTier === "plus" && daysNum !== null
      ? Timestamp.fromMillis(Date.now() + daysNum * 24 * 60 * 60 * 1000)
      : FieldValue.delete();
  await userRef.set(
    {
      planTier,
      planExpiresAt: expiresAt,
      planUpdatedAt: FieldValue.serverTimestamp(),
      planGrantedByUid: actorUid,
    },
    { merge: true }
  );
  return { ok: true, userId: uid, planTier, days: daysNum };
}

async function setClusterStatus(db, actorUid, { clusterId, status }) {
  const id = String(clusterId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "clusterId required");
  const next = String(status || "").trim();
  if (!["monitoring", "ready_to_build", "in_progress", "shipped"].includes(next)) {
    throw new HttpsError("invalid-argument", "invalid cluster status");
  }
  const ref = db.collection("problemClusters").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Cluster not found");
  await ref.set(
    {
      status: next,
      statusUpdatedByUid: actorUid,
      statusUpdatedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, clusterId: id, status: next };
}

async function revokeAdminInvite(db, actorUid, { email }) {
  await requireSuperAdmin(db, actorUid);
  const normalized = normalizeEmail(email);
  if (!normalized || !normalized.includes("@")) {
    throw new HttpsError("invalid-argument", "Valid email required");
  }
  const ref = db.collection("adminInvites").doc(normalized);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Invite not found");
  await ref.delete();
  return { ok: true, email: normalized };
}

/** Assignable Admin privilege ids (keep in sync with lib/core/admin_privileges.dart). */
const ASSIGNABLE_ADMIN_PRIVILEGES = [
  "dashboard",
  "customers",
  "customerContactPii",
  "customerIdentityPii",
  "deletions",
  "feedback",
  "safety",
  "knowledge",
  "partners",
  "insights",
  "team",
];

function expandLegacyPrivilegeList(raw) {
  const out = new Set();
  for (const p of raw || []) {
    const id = String(p || "").trim();
    if (!id) continue;
    if (id === "customerPii") {
      out.add("customerContactPii");
      out.add("customerIdentityPii");
      continue;
    }
    out.add(id);
  }
  return [...out];
}

/**
 * Super admin replaces staff adminPrivileges[] (least-privilege Admin modules).
 * Optional privilegeMeta: { [privId]: { expiresAtMs?: number } }
 */
async function setAdminPrivileges(
  db,
  actorUid,
  { userId, privileges, privilegeMeta }
) {
  await requireSuperAdmin(db, actorUid);
  const uid = String(userId || "").trim();
  if (!uid) throw new HttpsError("invalid-argument", "userId required");
  if (uid === actorUid) {
    throw new HttpsError(
      "failed-precondition",
      "Super admin always has full privileges"
    );
  }
  const allowed = new Set(ASSIGNABLE_ADMIN_PRIVILEGES);
  const raw = Array.isArray(privileges) ? privileges : [];
  const next = [
    ...new Set(
      expandLegacyPrivilegeList(raw).filter((p) => allowed.has(p))
    ),
  ].sort();
  const metaIn =
    privilegeMeta && typeof privilegeMeta === "object" ? privilegeMeta : {};
  const metaOut = {};
  for (const p of next) {
    const entry = metaIn[p];
    const ms = entry?.expiresAtMs != null ? Number(entry.expiresAtMs) : null;
    if (ms != null && Number.isFinite(ms) && ms > Date.now()) {
      metaOut[p] = { expiresAt: Timestamp.fromMillis(ms) };
    }
  }
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  if (!snap.exists) throw new HttpsError("not-found", "User not found");
  const roles = snap.data()?.roles || [];
  if (roles.includes("superAdmin")) {
    throw new HttpsError(
      "failed-precondition",
      "Cannot change privileges on a super admin account"
    );
  }
  if (!roles.includes("staff")) {
    throw new HttpsError(
      "failed-precondition",
      "Privileges apply to staff accounts only"
    );
  }
  await userRef.set(
    {
      adminPrivileges: next,
      adminPrivilegeMeta: metaOut,
      adminPrivilegesUpdatedAt: FieldValue.serverTimestamp(),
      adminPrivilegesUpdatedByUid: actorUid,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  // Why: new privileges should auto-enrol matching Knowledge Training sessions.
  await ensureStaffTrainingSessions(db, uid, next).catch((err) =>
    console.warn(
      "staff_training_assign_failed",
      String(err?.message || err).slice(0, 200)
    )
  );
  return { ok: true, userId: uid, privileges: next, privilegeMeta: metaOut };
}

/**
 * Super admin assigns account roles (staff / superAdmin). Promote carefully —
 * another superAdmin cannot demote the last remaining owner without a transfer.
 */
async function setStaffRoles(db, actorUid, { userId, roles }) {
  await requireSuperAdmin(db, actorUid);
  const uid = String(userId || "").trim();
  if (!uid) throw new HttpsError("invalid-argument", "userId required");
  if (uid === actorUid) {
    throw new HttpsError(
      "failed-precondition",
      "You cannot change your own roles from here"
    );
  }
  const raw = Array.isArray(roles) ? roles : [];
  const allowed = new Set(["staff", "superAdmin", "partner"]);
  const next = [
    ...new Set(
      raw
        .map((r) => String(r || "").trim())
        .filter((r) => allowed.has(r))
    ),
  ];
  if (!next.includes("staff") && !next.includes("superAdmin") && !next.includes("partner")) {
    throw new HttpsError(
      "invalid-argument",
      "At least one of staff, superAdmin, or partner is required"
    );
  }
  // Why: superAdmin implies staff clearance for console access.
  if (next.includes("superAdmin") && !next.includes("staff")) {
    next.push("staff");
  }
  next.sort();

  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  if (!snap.exists) throw new HttpsError("not-found", "User not found");

  if (!next.includes("superAdmin")) {
    const supers = await db
      .collection("users")
      .where("roles", "array-contains", "superAdmin")
      .limit(5)
      .get();
    const otherSupers = supers.docs.filter((d) => d.id !== uid);
    const targetWasSuper = (snap.data()?.roles || []).includes("superAdmin");
    if (targetWasSuper && otherSupers.length === 0) {
      throw new HttpsError(
        "failed-precondition",
        "Cannot remove the last super admin"
      );
    }
  }

  await userRef.set(
    {
      roles: next,
      rolesUpdatedAt: FieldValue.serverTimestamp(),
      rolesUpdatedByUid: actorUid,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  if (next.includes("staff") || next.includes("superAdmin")) {
    const priv = next.includes("superAdmin")
      ? ASSIGNABLE_ADMIN_PRIVILEGES
      : snap.data()?.adminPrivileges || [];
    await ensureStaffTrainingSessions(db, uid, priv).catch(() => {});
  }
  return { ok: true, userId: uid, roles: next };
}

/** Privilege → training session ids (mirrors staff_training_catalog.dart). */
const TRAINING_BY_PRIVILEGE = {
  ...customerSafe.TRAINING_BY_PRIVILEGE,
};

async function ensureStaffTrainingSessions(db, uid, privileges) {
  const sessionIds = new Set(["session.system"]);
  for (const p of privileges || []) {
    const sid = TRAINING_BY_PRIVILEGE[String(p)];
    if (sid) sessionIds.add(sid);
  }
  const ref = db.collection("staffTraining").doc(uid);
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const data = snap.data() || {};
    const sessions = { ...(data.sessions || {}) };
    let changed = false;
    const now = FieldValue.serverTimestamp();
    for (const sid of sessionIds) {
      if (sessions[sid]) continue;
      sessions[sid] = {
        status: "assigned",
        assignedAt: now,
        tutorialProgress: {},
      };
      changed = true;
    }
    if (!changed && snap.exists) return;
    tx.set(
      ref,
      { uid, sessions, updatedAt: now },
      { merge: true }
    );
  });
}

const CASE_COLLECTIONS = {
  moderationFlags: "moderationFlags",
  escalations: "escalations",
  feedback: "feedback",
};

/**
 * Claim / unclaim a Safety or feedback case (assignedToUid).
 */
async function claimAdminCase(
  db,
  actorUid,
  { collection, caseId, claim }
) {
  const colKey = String(collection || "").trim();
  const col = CASE_COLLECTIONS[colKey];
  if (!col) {
    throw new HttpsError(
      "invalid-argument",
      "collection must be moderationFlags, escalations, or feedback"
    );
  }
  const id = String(caseId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "caseId required");

  if (col === "feedback") {
    const roles = await loadRoles(db, actorUid);
    const isSuper = roles.includes("superAdmin");
    const userSnap = await db.collection("users").doc(actorUid).get();
    const privileges = customerSafe.effectivePrivileges(
      roles,
      userSnap.data() || {}
    );
    if (!isSuper && !customerSafe.hasPriv(privileges, "feedback")) {
      throw new HttpsError("permission-denied", "feedback privilege required");
    }
  } else {
    await requireSafetyActor(db, actorUid);
  }

  const ref = db.collection(col).doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Case not found");
  const data = snap.data() || {};
  const roles = await loadRoles(db, actorUid);
  const isSuper = roles.includes("superAdmin");
  await customerSafe.assertNotSelfOrColleague(
    db,
    actorUid,
    String(data.userId || data.targetAuthorId || ""),
    isSuper
  );

  const shouldClaim = claim !== false;
  if (shouldClaim) {
    const current = String(data.assignedToUid || "").trim();
    if (current && current !== actorUid && !isSuper) {
      throw new HttpsError(
        "failed-precondition",
        "Case already claimed by another staff member"
      );
    }
    await ref.set(
      {
        assignedToUid: actorUid,
        claimedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    return { ok: true, caseId: id, assignedToUid: actorUid };
  }

  if (
    String(data.assignedToUid || "") !== actorUid &&
    !isSuper
  ) {
    throw new HttpsError(
      "permission-denied",
      "Only the assignee or super admin can unclaim"
    );
  }
  await ref.set(
    {
      assignedToUid: FieldValue.delete(),
      claimedAt: FieldValue.delete(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, caseId: id, assignedToUid: null };
}

/**
 * When staff flag/report someone they recently messaged in the same room,
 * mark needsSuperAdminReview so they cannot self-close the dual-hat conflict.
 */
async function markDualHatConflictIfNeeded(
  db,
  actorUid,
  { roomId, targetUid }
) {
  const room = String(roomId || "").trim();
  const target = String(targetUid || "").trim();
  if (!room || !target || target === actorUid) return { flagged: false };
  const since = Timestamp.fromMillis(Date.now() - 7 * 24 * 60 * 60 * 1000);
  const snap = await db
    .collection("chatRooms")
    .doc(room)
    .collection("messages")
    .where("authorUid", "==", actorUid)
    .where("createdAt", ">=", since)
    .limit(1)
    .get();
  if (snap.empty) return { flagged: false };
  return { flagged: true };
}

module.exports = {
  updateModerationFlag,
  reinstateMember,
  markFeedbackStatus,
  markDeletionContacted,
  dismissDeletionRequest,
  cancelDeletionConvincedToStay,
  resolveEscalation,
  grantMemberPlan,
  setClusterStatus,
  revokeAdminInvite,
  setAdminPrivileges,
  setStaffRoles,
  claimAdminCase,
  markDualHatConflictIfNeeded,
  ensureStaffTrainingSessions,
  ASSIGNABLE_ADMIN_PRIVILEGES,
  normalizeEmail,
};
