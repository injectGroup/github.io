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

/**
 * Close or annotate a moderationFlags row.
 */
async function updateModerationFlag(db, actorUid, { flagId, status, staffNote }) {
  const id = String(flagId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "flagId required");
  const nextStatus = String(status || "").trim();
  if (!["open", "closed", "reviewed"].includes(nextStatus)) {
    throw new HttpsError("invalid-argument", "status must be open, reviewed, or closed");
  }
  const ref = db.collection("moderationFlags").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Flag not found");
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
  const id = String(feedbackId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "feedbackId required");
  const next = String(status || "").trim();
  if (!["open", "reviewed", "closed"].includes(next)) {
    throw new HttpsError("invalid-argument", "status must be open, reviewed, or closed");
  }
  const ref = db.collection("feedback").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Feedback not found");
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

async function markDeletionContacted(db, actorUid, { requestId, note }) {
  const id = String(requestId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "requestId required");
  const ref = db.collection("accountDeletionRequests").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Deletion request not found");
  await ref.set(
    {
      staffContactedAt: FieldValue.serverTimestamp(),
      staffContactedByUid: actorUid,
      staffContactNote: String(note || "").trim().slice(0, 2000) || null,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, requestId: id };
}

async function resolveEscalation(db, actorUid, { caseId, status, note }) {
  const id = String(caseId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "caseId required");
  const next = String(status || "closed").trim();
  if (!["open", "closed", "resolved"].includes(next)) {
    throw new HttpsError("invalid-argument", "status must be open, closed, or resolved");
  }
  const ref = db.collection("escalations").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Escalation not found");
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
  "customerPii",
  "deletions",
  "feedback",
  "safety",
  "knowledge",
  "partners",
  "insights",
  "team",
];

/**
 * Super admin replaces staff adminPrivileges[] (least-privilege Admin modules).
 */
async function setAdminPrivileges(db, actorUid, { userId, privileges }) {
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
      raw
        .map((p) => String(p || "").trim())
        .filter((p) => allowed.has(p))
    ),
  ].sort();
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
  return { ok: true, userId: uid, privileges: next };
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
  dashboard: "session.dashboard",
  safety: "session.safety",
  knowledge: "session.knowledge",
  partners: "session.partners",
  insights: "session.insights",
  team: "session.team",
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

module.exports = {
  updateModerationFlag,
  reinstateMember,
  markFeedbackStatus,
  markDeletionContacted,
  resolveEscalation,
  grantMemberPlan,
  setClusterStatus,
  revokeAdminInvite,
  setAdminPrivileges,
  setStaffRoles,
  ASSIGNABLE_ADMIN_PRIVILEGES,
  normalizeEmail,
};
