/**
 * Staff CRM callables — ops-safe customer payloads + audited PII layers.
 * Why: Flutter must not read full users/{uid} for staff; App Store gate.
 */

const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const { HttpsError } = require("firebase-functions/v2/https");
const { getAuth } = require("firebase-admin/auth");

const ASSIGNABLE = new Set([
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
]);

const TRAINING_BY_PRIVILEGE = {
  dashboard: "session.dashboard",
  customers: "session.customers",
  customerContactPii: "session.customerContact",
  customerIdentityPii: "session.customerIdentity",
  deletions: "session.deletions",
  feedback: "session.feedback",
  safety: "session.safety",
  knowledge: "session.knowledge",
  partners: "session.partners",
  insights: "session.insights",
  team: "session.team",
};

const PII_VIEW_HOURLY_LIMIT = 20;

function opaqueCode(uid) {
  const id = String(uid || "").trim();
  if (!id) return "M-????";
  let h = 0;
  for (let i = 0; i < id.length; i++) {
    h = (Math.imul(31, h) + id.charCodeAt(i)) | 0;
  }
  const s = Math.abs(h).toString(36).toUpperCase().padStart(4, "0");
  return `M-${s.slice(0, 4)}`;
}

async function loadRoles(db, uid) {
  const snap = await db.collection("users").doc(uid).get();
  return snap.data()?.roles || [];
}

function expandLegacyPrivileges(list) {
  const out = new Set();
  for (const p of list || []) {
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

function effectivePrivileges(roles, data) {
  const roleSet = new Set((roles || []).map(String));
  if (roleSet.has("superAdmin")) return [...ASSIGNABLE];
  if (!roleSet.has("staff") && roleSet.has("partner")) return ["partners"];
  if (!roleSet.has("staff")) return [];
  const stored = data?.adminPrivileges;
  if (!Array.isArray(stored) || stored.length === 0) return [];
  const meta = data?.adminPrivilegeMeta || {};
  const now = Date.now();
  const expanded = expandLegacyPrivileges(stored);
  return expanded
    .filter((p) => ASSIGNABLE.has(p))
    .filter((p) => {
      const exp = meta[p]?.expiresAt;
      if (!exp) return true;
      const ms = exp.toMillis ? exp.toMillis() : Number(exp);
      return Number.isFinite(ms) ? ms > now : true;
    })
    .sort();
}

function hasPriv(privileges, id) {
  return (privileges || []).includes(id);
}

async function requireStaffActor(db, uid) {
  const roles = await loadRoles(db, uid);
  if (!roles.includes("staff") && !roles.includes("superAdmin")) {
    throw new HttpsError("permission-denied", "Staff only");
  }
  const snap = await db.collection("users").doc(uid).get();
  const privileges = effectivePrivileges(roles, snap.data() || {});
  return { roles, privileges, isSuper: roles.includes("superAdmin") };
}

async function assertTrainingComplete(db, uid, privileges, requiredPriv) {
  const sessionIds = new Set(["session.system"]);
  if (requiredPriv && TRAINING_BY_PRIVILEGE[requiredPriv]) {
    sessionIds.add(TRAINING_BY_PRIVILEGE[requiredPriv]);
  }
  // Why: privacy/dual-hat briefing lives on system + contact session when PII.
  if (
    requiredPriv === "customerContactPii" ||
    requiredPriv === "customerIdentityPii" ||
    requiredPriv === "customers"
  ) {
    sessionIds.add("session.system");
  }
  const snap = await db.collection("staffTraining").doc(uid).get();
  const sessions = snap.data()?.sessions || {};
  for (const sid of sessionIds) {
    if (sessions[sid]?.status !== "completed") {
      throw new HttpsError(
        "failed-precondition",
        `Complete training session ${sid} before continuing`
      );
    }
  }
}

async function assertNotSelfOrColleague(db, actorUid, targetUid, isSuper) {
  const target = String(targetUid || "").trim();
  if (!target) return;
  if (target === actorUid) {
    throw new HttpsError(
      "failed-precondition",
      "Cannot open or act on your own member account"
    );
  }
  if (isSuper) return;
  const roles = await loadRoles(db, target);
  if (roles.includes("staff") || roles.includes("superAdmin")) {
    throw new HttpsError(
      "failed-precondition",
      "Colleague accounts require super admin"
    );
  }
}

async function writeAdminAudit(db, entry) {
  await db.collection("adminAudit").add({
    ...entry,
    at: FieldValue.serverTimestamp(),
  });
}

async function checkPiiRateLimit(db, actorUid) {
  const since = Timestamp.fromMillis(Date.now() - 60 * 60 * 1000);
  let snap;
  try {
    // Why: needs composite index adminAudit(action, actorUid, at) — see firestore.indexes.json.
    snap = await db
      .collection("adminAudit")
      .where("actorUid", "==", actorUid)
      .where("action", "in", [
        "viewCustomerContactPii",
        "viewCustomerIdentityPii",
      ])
      .where("at", ">=", since)
      .limit(PII_VIEW_HOURLY_LIMIT + 1)
      .get();
  } catch (err) {
    // Why: missing/building index must not 500 the CRM dossier; audit writes still record views.
    console.warn(
      "checkPiiRateLimit skipped",
      err?.code || "",
      err?.details || err?.message || err
    );
    return;
  }
  if (snap.size > PII_VIEW_HOURLY_LIMIT) {
    await writeAdminAudit(db, {
      actorUid,
      action: "piiViewRateAnomaly",
      targetUid: null,
      count: snap.size,
    });
    throw new HttpsError(
      "resource-exhausted",
      "PII view rate limit exceeded — super admin has been notified"
    );
  }
}

function opsRowFromUser(uid, data) {
  const created = data.createdAt;
  return {
    uid,
    opaqueCode: opaqueCode(uid),
    planTier: String(data.planTier || "free").toLowerCase(),
    emailVerified: data.emailVerified === true,
    corridor: String(data.corridor || "").toLowerCase(),
    pathway: String(data.pathway || ""),
    readinessStage: String(data.readinessStage || ""),
    identityLevel:
      typeof data.identityLevel === "number" ? data.identityLevel : 0,
    banned: data.banned === true,
    banStrikes: typeof data.banStrikes === "number" ? data.banStrikes : 0,
    accountStatus: String(data.accountStatus || ""),
    createdAt: created?.toMillis ? created.toMillis() : null,
    roles: Array.isArray(data.roles) ? data.roles.map(String) : [],
  };
}

/** Known Journey companion gap keys (keep in sync with Flutter kRelocationProfileKeys). */
const RELOCATION_PROFILE_KEYS = [
  "highestQualification",
  "institution",
  "course",
  "grade",
  "jobTitle",
  "yearsExperience",
  "salaryAmount",
  "salaryCurrency",
  "targetJob",
  "englishScore",
  "professionalBody",
  "fundingSource",
  "openToOtherDestinations",
  "timelineNote",
  "otherNote",
];

/**
 * Denormalised member briefing for tickets (escalations / feedback).
 * Stores ops fields + contact layer; clients filter contact by privilege.
 * Why: HITL rows previously had only uid + snippet — staff could not brief.
 */
function buildTicketUserSnapshot(uid, data) {
  const ops = opsRowFromUser(uid, data || {});
  const contact = contactLayer(data || {});
  return {
    uid: ops.uid,
    opaqueCode: ops.opaqueCode,
    planTier: ops.planTier,
    emailVerified: ops.emailVerified,
    corridor: ops.corridor,
    pathway: ops.pathway,
    readinessStage: ops.readinessStage,
    identityLevel: ops.identityLevel,
    banned: ops.banned,
    banStrikes: ops.banStrikes,
    accountStatus: ops.accountStatus,
    fullLegalName: contact.fullLegalName,
    email: contact.email,
    phone: contact.phone,
    phoneUk: contact.phoneUk,
    phoneNg: contact.phoneNg,
  };
}

function relocationProfileSummary(data) {
  const raw = data?.relocationProfile;
  if (!raw || typeof raw !== "object" || Array.isArray(raw)) return null;
  const out = {};
  for (const key of RELOCATION_PROFILE_KEYS) {
    const v = raw[key];
    if (v == null) continue;
    const s = String(v).trim();
    if (!s) continue;
    out[key] = s.slice(0, 500);
  }
  if (Object.keys(out).length === 0) return null;
  const updated = raw.updatedAt;
  if (updated?.toMillis) {
    out.updatedAt = updated.toMillis();
  } else if (typeof updated === "number") {
    out.updatedAt = updated;
  }
  return out;
}

function contactLayer(data) {
  // Why: some older accounts only have Auth/displayName mirrored; CRM cards
  // should still show a human name when contact PII is allowed.
  const legal = String(data.fullLegalName || "").trim();
  const display = String(data.displayName || "").trim();
  return {
    fullLegalName: legal || display,
    email: String(data.email || "").trim().toLowerCase(),
    phone: String(data.phone || data.phoneUk || data.phoneNg || "").trim(),
    phoneUk: String(data.phoneUk || "").trim(),
    phoneNg: String(data.phoneNg || "").trim(),
  };
}

function identityLayer(data) {
  return {
    profilePhotoUrl: String(data.profilePhotoUrl || "").trim(),
    fullAddress: String(data.fullAddress || "").trim(),
    ukFullAddress: String(data.ukFullAddress || "").trim(),
    ngFullAddress: String(data.ngFullAddress || "").trim(),
    nin: String(data.nin || "").trim(),
    ninImageUrl: String(data.ninImageUrl || "").trim(),
    passportNumber: String(data.passportNumber || "").trim(),
    passportImageUrl: String(data.passportImageUrl || "").trim(),
    ukIdNumber: String(data.ukIdNumber || "").trim(),
    ukIdImageUrl: String(data.ukIdImageUrl || "").trim(),
    ukIdType: String(data.ukIdType || "").trim(),
    dateOfBirth: data.dateOfBirth || null,
  };
}

async function listCustomersSafe(db, actorUid, { limit, cursorCreatedAt }) {
  const actor = await requireStaffActor(db, actorUid);
  if (!actor.isSuper && !hasPriv(actor.privileges, "customers")) {
    throw new HttpsError("permission-denied", "customers privilege required");
  }
  if (!actor.isSuper) {
    await assertTrainingComplete(db, actorUid, actor.privileges, "customers");
  }
  const lim = Math.min(Math.max(Number(limit) || 40, 1), 80);
  let q = db.collection("users").orderBy("createdAt", "desc").limit(lim);
  if (cursorCreatedAt) {
    q = q.startAfter(Timestamp.fromMillis(Number(cursorCreatedAt)));
  }
  const snap = await q.get();
  const canContact =
    actor.isSuper || hasPriv(actor.privileges, "customerContactPii");
  const canIdentity =
    actor.isSuper || hasPriv(actor.privileges, "customerIdentityPii");
  const rows = [];
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    // Why: staff directory never lists other staff/superAdmin accounts.
    const roles = data.roles || [];
    if (
      !actor.isSuper &&
      (roles.includes("staff") || roles.includes("superAdmin"))
    ) {
      continue;
    }
    if (doc.id === actorUid) continue;
    const row = opsRowFromUser(doc.id, data);
    if (canContact) {
      Object.assign(row, contactLayer(data));
    }
    // Why: CRM cards show a face next to name/email. Same http(s) URL is already
    // on publicProfiles for chat — attach here whenever personal details are allowed.
    if (canContact || canIdentity) {
      const photo = String(data.profilePhotoUrl || "").trim();
      if (photo) row.profilePhotoUrl = photo;
    }
    rows.push(row);
  }
  return {
    ok: true,
    rows,
    canViewContact: canContact,
    canViewIdentity: canIdentity,
  };
}

async function getCustomerSafe(db, actorUid, { userId, reason }) {
  const actor = await requireStaffActor(db, actorUid);
  if (!actor.isSuper && !hasPriv(actor.privileges, "customers")) {
    throw new HttpsError("permission-denied", "customers privilege required");
  }
  if (!actor.isSuper) {
    await assertTrainingComplete(db, actorUid, actor.privileges, "customers");
  }
  const uid = String(userId || "").trim();
  if (!uid) throw new HttpsError("invalid-argument", "userId required");
  await assertNotSelfOrColleague(db, actorUid, uid, actor.isSuper);

  const snap = await db.collection("users").doc(uid).get();
  if (!snap.exists) throw new HttpsError("not-found", "Customer not found");
  const data = snap.data() || {};
  const canContact =
    actor.isSuper || hasPriv(actor.privileges, "customerContactPii");
  const canIdentity =
    actor.isSuper || hasPriv(actor.privileges, "customerIdentityPii");

  if (canContact || canIdentity) {
    await checkPiiRateLimit(db, actorUid);
  }

  const row = opsRowFromUser(uid, data);
  const payload = {
    ok: true,
    row,
    canViewContact: canContact,
    canViewIdentity: canIdentity,
    contact: null,
    identity: null,
    journey: null,
    relocationProfile: null,
    counts: { openFlags: 0, openEscalations: 0, openFeedback: 0 },
    workspace: { fallingBehind: false, streak: 0 },
    reputationPoints: 0,
  };

  // Why: ops-safe readiness lives on users/{uid}; list rows already carry it via opsRow.
  row.readinessStage = String(data.readinessStage || "");
  payload.relocationProfile = relocationProfileSummary(data);

  if (canContact) {
    payload.contact = contactLayer(data);
    await writeAdminAudit(db, {
      actorUid,
      action: "viewCustomerContactPii",
      targetUid: uid,
      reason: String(reason || "").trim().slice(0, 500) || null,
    });
  }
  if (canIdentity) {
    payload.identity = identityLayer(data);
    await writeAdminAudit(db, {
      actorUid,
      action: "viewCustomerIdentityPii",
      targetUid: uid,
      reason: String(reason || "").trim().slice(0, 500) || null,
    });
  }
  // Why: dossier hero + directory reuse row.profilePhotoUrl; keep it on the ops
  // row whenever contact or identity PII is allowed (same public chat face URL).
  if (canContact || canIdentity) {
    const photo = String(data.profilePhotoUrl || "").trim();
    if (photo) row.profilePhotoUrl = photo;
  }

  let journeyDoc = {
    activeStageId: "",
    pathway: "",
    readinessStage: "",
    completedStages: 0,
    activeStages: 0,
    badgeCount: 0,
  };
  try {
    const j = await db.collection("journeys").doc(uid).get();
    if (j.exists) {
      const jd = j.data() || {};
      const stageStatus =
        jd.stageStatus && typeof jd.stageStatus === "object"
          ? jd.stageStatus
          : {};
      let completedStages = 0;
      let activeStages = 0;
      for (const v of Object.values(stageStatus)) {
        const s = String(v || "").toLowerCase();
        if (s === "completed") completedStages += 1;
        else if (s === "active") activeStages += 1;
      }
      const badges = Array.isArray(jd.badges) ? jd.badges : [];
      journeyDoc = {
        activeStageId: String(jd.activeStageId || ""),
        pathway: String(jd.pathway || ""),
        readinessStage: String(jd.readinessStage || ""),
        completedStages,
        activeStages,
        badgeCount: badges.length,
      };
      payload.journey = journeyDoc;
    }
  } catch (_) {
    /* optional */
  }

  async function countOpen(col, field) {
    try {
      const c = await db
        .collection(col)
        .where(field, "==", uid)
        .where("status", "==", "open")
        .count()
        .get();
      return c.data().count || 0;
    } catch (_) {
      const s = await db
        .collection(col)
        .where(field, "==", uid)
        .where("status", "==", "open")
        .limit(25)
        .get();
      return s.size;
    }
  }

  async function countOwnerSubcollection(name) {
    try {
      const c = await db
        .collection("users")
        .doc(uid)
        .collection(name)
        .count()
        .get();
      return c.data().count || 0;
    } catch (_) {
      try {
        const s = await db
          .collection("users")
          .doc(uid)
          .collection(name)
          .limit(50)
          .get();
        return s.size;
      } catch {
        return 0;
      }
    }
  }

  async function countJourneyTasks() {
    try {
      const c = await db
        .collection("journeys")
        .doc(uid)
        .collection("tasks")
        .count()
        .get();
      return c.data().count || 0;
    } catch (_) {
      try {
        const s = await db
          .collection("journeys")
          .doc(uid)
          .collection("tasks")
          .limit(80)
          .get();
        return s.size;
      } catch {
        return 0;
      }
    }
  }

  payload.counts.openFlags = await countOpen("moderationFlags", "userId");
  payload.counts.openEscalations = await countOpen("escalations", "userId");
  payload.counts.openFeedback = await countOpen("feedback", "userId");

  let workspace = { fallingBehind: false, streak: 0 };
  try {
    const meta = await db
      .collection("users")
      .doc(uid)
      .collection("workspaceMeta")
      .doc("state")
      .get();
    if (meta.exists) {
      const md = meta.data() || {};
      workspace = {
        fallingBehind: md.fallingBehind === true,
        streak: typeof md.streak === "number" ? md.streak : 0,
      };
    }
  } catch (_) {
    /* optional */
  }
  payload.workspace = workspace;

  const [
    notesCount,
    documentsCount,
    goalsCount,
    journeyTaskCount,
  ] = await Promise.all([
    countOwnerSubcollection("workspaceNotes"),
    countOwnerSubcollection("workspaceDocuments"),
    countOwnerSubcollection("workspaceGoals"),
    countJourneyTasks(),
  ]);

  const rep = data.reputation && typeof data.reputation === "object"
    ? data.reputation
    : {};
  const reputationPoints =
    typeof rep.points === "number" ? rep.points : 0;
  payload.reputationPoints = reputationPoints;
  const trustScore =
    typeof rep.trustScore === "number" ? rep.trustScore : null;
  const reputationLevel =
    typeof rep.level === "number" ? rep.level : null;
  const reputationTier = String(rep.tier || "").trim();

  const savedListingIds = Array.isArray(data.savedListingIds)
    ? data.savedListingIds
    : [];
  const reloc = payload.relocationProfile || null;
  const relocationGapCount = reloc
    ? Object.keys(reloc).filter((k) => k !== "updatedAt").length
    : 0;

  const phoneOnFile = Boolean(
    String(data.phone || data.phoneUk || data.phoneNg || "").trim()
  );
  const addressOnFile = Boolean(
    String(
      data.fullAddress || data.ukFullAddress || data.ngFullAddress || ""
    ).trim()
  );
  const idDocOnFile = Boolean(
    String(
      data.nin ||
        data.passportNumber ||
        data.ukIdNumber ||
        data.ninImageUrl ||
        data.passportImageUrl ||
        data.ukIdImageUrl ||
        ""
    ).trim()
  );
  const photoOnFile = Boolean(String(data.profilePhotoUrl || "").trim());
  const hasNearMeAnchor =
    typeof data.addressLat === "number" &&
    typeof data.addressLng === "number";

  // Why: five shell menus — staff scan scorecards then drill into ops-safe detail.
  payload.menus = {
    chat: {
      openFlags: payload.counts.openFlags,
      openEscalations: payload.counts.openEscalations,
      reputationPoints,
      trustScore,
      level: reputationLevel,
      tier: reputationTier || null,
      helpfulCount:
        typeof rep.helpfulCount === "number" ? rep.helpfulCount : 0,
      aiVerifiedCount:
        typeof rep.aiVerifiedCount === "number" ? rep.aiVerifiedCount : 0,
    },
    discover: {
      savedListings: savedListingIds.length,
      nearMeAnchor: hasNearMeAnchor,
    },
    journey: {
      activeStageId: journeyDoc.activeStageId,
      pathway: journeyDoc.pathway || String(data.pathway || ""),
      readinessStage:
        journeyDoc.readinessStage || String(data.readinessStage || ""),
      completedStages: journeyDoc.completedStages,
      activeStages: journeyDoc.activeStages,
      badgeCount: journeyDoc.badgeCount,
      taskCount: journeyTaskCount,
      relocationGapCount,
    },
    workspace: {
      streak: workspace.streak,
      fallingBehind: workspace.fallingBehind,
      notesCount,
      documentsCount,
      goalsCount,
    },
    profile: {
      identityLevel: row.identityLevel,
      planTier: row.planTier,
      corridor: row.corridor,
      emailVerified: row.emailVerified,
      banned: row.banned,
      banStrikes: row.banStrikes,
      accountStatus: row.accountStatus || "active",
      openFeedback: payload.counts.openFeedback,
      phoneOnFile,
      addressOnFile,
      idDocOnFile,
      photoOnFile,
      shellTourComplete: data.shellTourComplete === true,
    },
  };

  return payload;
}

/**
 * Strip expired privilege grants (scheduled).
 */
async function stripExpiredPrivileges(db) {
  const snap = await db
    .collection("users")
    .where("roles", "array-contains", "staff")
    .limit(200)
    .get();
  const now = Date.now();
  let updated = 0;
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const priv = Array.isArray(data.adminPrivileges)
      ? data.adminPrivileges.map(String)
      : [];
    const meta = data.adminPrivilegeMeta || {};
    if (!priv.length) continue;
    const next = [];
    const nextMeta = { ...meta };
    let changed = false;
    for (const p of priv) {
      const exp = meta[p]?.expiresAt;
      const ms = exp?.toMillis ? exp.toMillis() : null;
      if (ms != null && ms <= now) {
        changed = true;
        delete nextMeta[p];
        continue;
      }
      next.push(p);
    }
    if (!changed) continue;
    await doc.ref.set(
      {
        adminPrivileges: next,
        adminPrivilegeMeta: nextMeta,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    updated += 1;
  }
  return { ok: true, updated };
}

/**
 * Require a second sign-in step: Firebase Auth MFA claim, or a short-lived
 * staff Email OTP trust stamped after verifyLoginOtp when method is emailOtp.
 * Soft mfaSessionOkUntil is no longer accepted.
 */
async function requireAuthSecondFactor(db, request, message) {
  const token = request.auth?.token || {};
  const firebaseClaim = token.firebase || {};
  const secondFactor = firebaseClaim.sign_in_second_factor;
  if (secondFactor) return;

  const uid = request.auth?.uid;
  if (uid && db) {
    const snap = await db.collection("users").doc(uid).get();
    const data = snap.exists ? snap.data() || {} : {};
    const method =
      data.signInSecurityMethod ||
      (data.emailLoginOtpEnabled === true ? "emailOtp" : "");
    const until = data.staffSecondStepOkUntil;
    let untilMs = 0;
    if (until && typeof until.toMillis === "function") {
      untilMs = until.toMillis();
    } else if (typeof until === "number") {
      untilMs = until;
    } else if (until && typeof until._seconds === "number") {
      untilMs = until._seconds * 1000;
    }
    if (method === "emailOtp" && untilMs > Date.now()) {
      return;
    }
  }

  throw new HttpsError(
    "failed-precondition",
    message ||
      "Sign in with a second factor (authenticator / email code) before this action"
  );
}

/**
 * Super-admin privileged ops: require second factor on the ID token.
 */
async function requireSuperAdminMfa(db, request, actorUid) {
  const roles = await loadRoles(db, actorUid);
  if (!roles.includes("superAdmin")) return;
  await requireAuthSecondFactor(
    db,
    request,
    "Super admin must enroll and use MFA before this action"
  );
}

/**
 * CRM PII: staff/superAdmin with contact or identity grants need MFA.
 */
async function requireStaffPiiMfa(db, request, actorUid) {
  const roles = await loadRoles(db, actorUid);
  if (!roles.includes("superAdmin") && !roles.includes("staff")) return;
  const snap = await db.collection("users").doc(actorUid).get();
  const privileges = effectivePrivileges(roles, snap.data() || {});
  const needs =
    roles.includes("superAdmin") ||
    hasPriv(privileges, "customerContactPii") ||
    hasPriv(privileges, "customerIdentityPii");
  if (!needs) return;
  await requireAuthSecondFactor(
    db,
    request,
    "Staff must use MFA before viewing customer contact or identity details"
  );
}

module.exports = {
  listCustomersSafe,
  getCustomerSafe,
  buildTicketUserSnapshot,
  relocationProfileSummary,
  stripExpiredPrivileges,
  requireSuperAdminMfa,
  requireStaffPiiMfa,
  requireAuthSecondFactor,
  effectivePrivileges,
  assertNotSelfOrColleague,
  assertTrainingComplete,
  hasPriv,
  writeAdminAudit,
  TRAINING_BY_PRIVILEGE,
  ASSIGNABLE,
  RELOCATION_PROFILE_KEYS,
  opaqueCode,
  loadRoles,
  getAuth,
};
