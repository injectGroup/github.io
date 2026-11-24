/**
 * Organization layer (Layer B) — seed + staff placement.
 * UI stays behind FeatureFlags.organization / ORGANIZATION_ENABLED.
 */

const { FieldValue } = require("firebase-admin/firestore");
const { HttpsError } = require("firebase-functions/v2/https");
const orgCatalog = require("./orgCatalog");

async function requireSuperAdmin(db, uid) {
  const snap = await db.collection("users").doc(uid).get();
  const roles = snap.data()?.roles || [];
  if (!roles.includes("superAdmin")) {
    throw new HttpsError("permission-denied", "Super admin only");
  }
}

/** Upsert GudGideOrg catalog into departments/{id}/teams/{teamId}. */
async function seedOrgCatalog(db, actorUid) {
  await requireSuperAdmin(db, actorUid);
  const batchWrites = [];
  for (const dept of orgCatalog.DEPARTMENTS) {
    const deptRef = db.collection("departments").doc(dept.id);
    batchWrites.push(
      deptRef.set(
        {
          id: dept.id,
          label: dept.label,
          owns: dept.owns,
          adminSurface: dept.adminSurface,
          suggestedPrivilegePackId: dept.suggestedPrivilegePackId || null,
          leadUid: null,
          updatedAt: FieldValue.serverTimestamp(),
          seededAt: FieldValue.serverTimestamp(),
        },
        { merge: true }
      )
    );
    for (const team of dept.teams) {
      batchWrites.push(
        deptRef.collection("teams").doc(team.id).set(
          {
            id: team.id,
            label: team.label,
            departmentId: dept.id,
            leadUid: null,
            updatedAt: FieldValue.serverTimestamp(),
          },
          { merge: true }
        )
      );
    }
  }
  await Promise.all(batchWrites);
  await db.collection("metrics").doc("org_seed").set(
    {
      id: "org_seed",
      label: "Organization catalog seeded",
      value: orgCatalog.DEPARTMENTS.length,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return {
    ok: true,
    departments: orgCatalog.DEPARTMENTS.length,
  };
}

/** Dual-write employment onto staffProfiles + users (Layer A compatibility). */
async function writeStaffEmployment(db, uid, fields) {
  const payload = {
    ...fields,
    updatedAt: FieldValue.serverTimestamp(),
  };
  await db.collection("users").doc(uid).set(payload, { merge: true });
  await db.collection("staffProfiles").doc(uid).set(
    {
      uid,
      staffDepartmentId: fields.staffDepartmentId || "",
      staffDepartment: fields.staffDepartment || "",
      staffTeamId: fields.staffTeamId || "",
      staffTeam: fields.staffTeam || "",
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
}

/**
 * Super admin moves a staff member between department/team.
 * Audited; does not change privilege packs.
 */
async function moveStaffOrgPlacement(
  db,
  actorUid,
  { userId, departmentId, teamId }
) {
  await requireSuperAdmin(db, actorUid);
  const uid = String(userId || "").trim();
  if (!uid) throw new HttpsError("invalid-argument", "userId required");
  const dept = orgCatalog.departmentById(departmentId);
  if (!dept) {
    throw new HttpsError("invalid-argument", "Valid departmentId required");
  }
  const team = orgCatalog.teamById(dept.id, teamId);
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  if (!snap.exists) throw new HttpsError("not-found", "User not found");
  const before = {
    staffDepartmentId: snap.data()?.staffDepartmentId || "",
    staffTeamId: snap.data()?.staffTeamId || "",
  };
  const employment = {
    staffDepartment: dept.label,
    staffDepartmentId: dept.id,
    staffTeam: team?.label || "",
    staffTeamId: team?.id || "",
  };
  await writeStaffEmployment(db, uid, employment);
  await db.collection("adminAudit").add({
    actorUid,
    targetUid: uid,
    action: "org_move_staff",
    payload: {
      before,
      after: {
        staffDepartmentId: dept.id,
        staffTeamId: team?.id || "",
      },
    },
    at: FieldValue.serverTimestamp(),
  });
  return { ok: true, userId: uid, ...employment };
}

/**
 * Create or update an org meeting (staff rituals — not member Workspace data).
 */
async function upsertOrgMeeting(
  db,
  actorUid,
  { meetingId, title, startsAtMs, endsAtMs, departmentId, notes }
) {
  await requireSuperAdmin(db, actorUid);
  const id = String(meetingId || "").trim() || db.collection("orgMeetings").doc().id;
  const titleClean = String(title || "").trim();
  if (!titleClean) throw new HttpsError("invalid-argument", "title required");
  const ref = db.collection("orgMeetings").doc(id);
  await ref.set(
    {
      id,
      title: titleClean,
      startsAtMs: startsAtMs != null ? Number(startsAtMs) : null,
      endsAtMs: endsAtMs != null ? Number(endsAtMs) : null,
      departmentId: departmentId || null,
      notes: String(notes || "").slice(0, 4000),
      updatedByUid: actorUid,
      updatedAt: FieldValue.serverTimestamp(),
      createdAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, meetingId: id };
}

/**
 * Upsert a metrics/OKR row (KPI source of truth for Organization hub).
 */
async function upsertOrgMetric(
  db,
  actorUid,
  { metricId, label, value, unit, target }
) {
  await requireSuperAdmin(db, actorUid);
  const id = String(metricId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "metricId required");
  await db.collection("metrics").doc(id).set(
    {
      id,
      label: String(label || id).trim(),
      value: value != null ? Number(value) : null,
      unit: String(unit || "").trim(),
      target: target != null ? Number(target) : null,
      updatedByUid: actorUid,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, metricId: id };
}

/**
 * Create a promotion evidence case — never auto-grants privilege packs.
 */
async function createPromotionCase(
  db,
  actorUid,
  { subjectUid, title, evidence }
) {
  await requireSuperAdmin(db, actorUid);
  const subject = String(subjectUid || "").trim();
  if (!subject) throw new HttpsError("invalid-argument", "subjectUid required");
  const ref = db.collection("promotionCases").doc();
  await ref.set({
    id: ref.id,
    subjectUid: subject,
    title: String(title || "Promotion case").trim().slice(0, 200),
    evidence: String(evidence || "").slice(0, 8000),
    status: "open",
    createdByUid: actorUid,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    // Why: ladder must stay independent of Admin privilege packs.
    grantsPrivileges: false,
  });
  return { ok: true, caseId: ref.id };
}

module.exports = {
  seedOrgCatalog,
  writeStaffEmployment,
  moveStaffOrgPlacement,
  upsertOrgMeeting,
  upsertOrgMetric,
  createPromotionCase,
};
