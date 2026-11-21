/**
 * UK GDPR / NDPA rights desk — intake, deadlines, export, Art 19, legal hold.
 * Why: Privacy Policy promises access/portability/etc beyond "email support".
 */
const { createHash, randomUUID } = require("crypto");
const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const { getStorage } = require("firebase-admin/storage");
const { HttpsError } = require("firebase-functions/v2/https");
const { BigQuery } = require("@google-cloud/bigquery");
const customerSafe = require("./customerSafe");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const DATASET = process.env.KNOWLEDGE_BQ_DATASET || "gudgide_iso";
const AUDIT_TABLE =
  process.env.ACCOUNT_RIGHTS_BQ_TABLE || "account_rights_events";
const STORAGE_BUCKET =
  process.env.FIREBASE_STORAGE_BUCKET || "gudgide.firebasestorage.app";

const RIGHTS_TYPES = new Set([
  "access",
  "portability",
  "rectification",
  "erasure",
  "restriction",
  "objection",
  "automated_review",
  "complaint",
]);

const MONTH_MS = 30 * 24 * 60 * 60 * 1000;

/** Default Art 19 recipient register (processors). */
const DEFAULT_RECIPIENTS = [
  { id: "google_firebase", label: "Google Firebase / GCP" },
  { id: "google_vertex", label: "Google Vertex AI" },
  { id: "email_provider", label: "Transactional email provider" },
];

function bigquery() {
  return new BigQuery({ projectId: PROJECT });
}

async function ensureRightsAuditTable() {
  const bq = bigquery();
  const [datasets] = await bq.getDatasets();
  if (!datasets.some((d) => d.id === DATASET)) {
    await bq.createDataset(DATASET, { location: "EU" });
  }
  const dataset = bq.dataset(DATASET);
  const table = dataset.table(AUDIT_TABLE);
  const [exists] = await table.exists();
  if (!exists) {
    await dataset.createTable(AUDIT_TABLE, {
      schema: {
        fields: [
          { name: "requestId", type: "STRING" },
          { name: "type", type: "STRING" },
          { name: "status", type: "STRING" },
          { name: "at", type: "TIMESTAMP" },
          { name: "ingestedAt", type: "TIMESTAMP" },
        ],
      },
      timePartitioning: { type: "DAY", field: "at" },
    });
  }
  return table;
}

async function writeRightsAudit(db, { requestId, type, status }) {
  const at = new Date();
  const eventId = randomUUID();
  await db.collection("accountRightsEvents").doc(eventId).set({
    requestId: String(requestId),
    type: String(type || ""),
    status: String(status),
    at: Timestamp.fromDate(at),
    createdAt: FieldValue.serverTimestamp(),
  });
  try {
    const table = await ensureRightsAuditTable();
    await table.insert(
      [
        {
          requestId: String(requestId),
          type: String(type || ""),
          status: String(status),
          at: BigQuery.timestamp(at),
          ingestedAt: BigQuery.timestamp(new Date()),
        },
      ],
      { skipInvalidRows: false, ignoreUnknownValues: true }
    );
  } catch (err) {
    console.error("account_rights_bq_insert_failed", err?.message || String(err));
  }
  return eventId;
}

async function loadRoles(db, uid) {
  const snap = await db.collection("users").doc(uid).get();
  return snap.data()?.roles || [];
}

async function requireRightsStaff(db, actorUid) {
  const roles = await loadRoles(db, actorUid);
  const isSuper = roles.includes("superAdmin");
  if (!isSuper && !roles.includes("staff")) {
    throw new HttpsError("permission-denied", "Staff only");
  }
  const snap = await db.collection("users").doc(actorUid).get();
  const privileges = customerSafe.effectivePrivileges(roles, snap.data() || {});
  if (
    !isSuper &&
    !customerSafe.hasPriv(privileges, "deletions") &&
    !customerSafe.hasPriv(privileges, "safety")
  ) {
    throw new HttpsError(
      "permission-denied",
      "deletions or safety privilege required"
    );
  }
  return { roles, privileges, isSuper };
}

/**
 * True when any open rights case for this uid has legalHold.
 */
async function hasLegalHold(db, uid) {
  const snap = await db
    .collection("accountRightsRequests")
    .where("uid", "==", uid)
    .where("legalHold", "==", true)
    .limit(1)
    .get();
  return !snap.empty;
}

function dueAtFrom(now = new Date()) {
  return new Date(now.getTime() + MONTH_MS);
}

/**
 * Member creates a rights request (logged-in = primary identity verify).
 */
async function createRightsRequest(db, { uid, email, type, detail, secondaryConfirm }) {
  const t = String(type || "").trim();
  if (!RIGHTS_TYPES.has(t)) {
    throw new HttpsError(
      "invalid-argument",
      `type must be one of ${[...RIGHTS_TYPES].join(", ")}`
    );
  }
  const requestId = randomUUID().replace(/-/g, "").slice(0, 12).toUpperCase();
  const now = new Date();
  const due = dueAtFrom(now);
  const note = String(detail || "").trim().slice(0, 2000);

  await db.collection("accountRightsRequests").doc(requestId).set({
    uid,
    email: String(email || "").trim().toLowerCase() || null,
    type: t,
    status: "open",
    detail: note || null,
    identityVerified: true,
    identityMethod: "logged_in_account",
    secondaryConfirm: secondaryConfirm === true,
    dueAt: Timestamp.fromDate(due),
    clockStoppedUntil: null,
    extensionMonths: 0,
    legalHold: false,
    art19Tasks: DEFAULT_RECIPIENTS.map((r) => ({
      ...r,
      status: "pending",
      note: null,
    })),
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });

  await writeRightsAudit(db, {
    requestId,
    type: t,
    status: "opened",
  });

  try {
    const { createAdminNotification } = require("./adminNotifications");
    await createAdminNotification(db, {
      type: "account_rights",
      title: `Rights request · ${t}`,
      body: `${String(email || uid).slice(0, 60)} · due ${due.toISOString().slice(0, 10)}`,
      deepLink: "admin.safety.rights",
      sourceId: `rights_${requestId}`,
    });
  } catch (err) {
    console.warn("admin_notif_rights_failed", err?.message || String(err));
  }

  // Side effects that can apply immediately without staff.
  if (t === "objection") {
    const { AI_CONSENT_VERSION } = require("./aiConsent");
    await db.collection("users").doc(uid).set(
      {
        emailNotificationsEnabled: false,
        aiConsent: {
          granted: false,
          version: AI_CONSENT_VERSION,
          decidedAt: FieldValue.serverTimestamp(),
          source: "rights_objection",
        },
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }
  if (t === "restriction") {
    await db.collection("users").doc(uid).set(
      {
        restrictProcessing: true,
        mentorshipListingActive: false,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }

  return {
    requestId,
    type: t,
    dueAt: due.toISOString(),
    status: "open",
  };
}

/**
 * Gather a redacted export package (access / portability).
 */
async function buildExportPackage(db, uid) {
  const userSnap = await db.collection("users").doc(uid).get();
  const user = userSnap.data() || {};
  const safeUser = { ...user };
  // Why: never put raw ID images into a portable JSON left in Storage longer than needed.
  delete safeUser.ukIdImageUrl;
  delete safeUser.ninImageUrl;
  delete safeUser.passportImageUrl;
  delete safeUser.profilePhotoUrl;

  const journeySnap = await db.collection("journeys").doc(uid).get();
  const feedback = await db
    .collection("feedback")
    .where("userId", "==", uid)
    .limit(50)
    .get();
  const rights = await db
    .collection("accountRightsRequests")
    .where("uid", "==", uid)
    .limit(50)
    .get();

  // Authored messages — sample rooms; redact other authors by omission.
  const roomsSnap = await db.collection("chatRooms").limit(40).get();
  const myMessages = [];
  for (const room of roomsSnap.docs) {
    const msgSnap = await room.ref
      .collection("messages")
      .where("authorId", "==", uid)
      .limit(40)
      .get();
    for (const m of msgSnap.docs) {
      const d = m.data() || {};
      myMessages.push({
        roomId: room.id,
        messageId: m.id,
        text: String(d.text || "").slice(0, 4000),
        createdAt: d.createdAt || null,
      });
      if (myMessages.length >= 200) break;
    }
    if (myMessages.length >= 200) break;
  }

  return {
    exportedAt: new Date().toISOString(),
    subjectUidHash: createHash("sha256")
      .update(`gudgide-export:${uid}`)
      .digest("hex")
      .slice(0, 16),
    profile: safeUser,
    journey: journeySnap.exists ? journeySnap.data() : null,
    feedback: feedback.docs.map((d) => {
      const x = d.data() || {};
      return {
        id: d.id,
        kind: x.kind || null,
        message: x.message || x.text || null,
        createdAt: x.createdAt || null,
      };
    }),
    rightsRequests: rights.docs.map((d) => {
      const x = d.data() || {};
      return {
        id: d.id,
        type: x.type,
        status: x.status,
        createdAt: x.createdAt || null,
        dueAt: x.dueAt || null,
      };
    }),
    chatMessagesAuthored: myMessages,
    notes: [
      "Third-party member PII, reporter identities, staff notes, and ban hashes are omitted.",
      "Identity document image URLs are omitted; ask support for secure delivery of images if needed.",
    ],
  };
}

async function fulfilAccessExport(db, actorUid, { requestId }) {
  await requireRightsStaff(db, actorUid);
  const id = String(requestId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "requestId required");
  const ref = db.collection("accountRightsRequests").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Rights request not found");
  const data = snap.data() || {};
  const uid = String(data.uid || "").trim();
  if (!uid) throw new HttpsError("failed-precondition", "Request has no uid");
  if (!["access", "portability"].includes(data.type)) {
    throw new HttpsError(
      "failed-precondition",
      "Export only for access or portability"
    );
  }

  const pack = await buildExportPackage(db, uid);
  const path = `rightsExports/${uid}/${id}.json`;
  const bucket = getStorage().bucket(STORAGE_BUCKET);
  const file = bucket.file(path);
  await file.save(JSON.stringify(pack, null, 2), {
    contentType: "application/json",
    metadata: { cacheControl: "private, max-age=0" },
  });
  const [downloadUrl] = await file.getSignedUrl({
    action: "read",
    expires: Date.now() + 7 * 24 * 60 * 60 * 1000,
  });

  await ref.set(
    {
      status: "fulfilled",
      fulfilledAt: FieldValue.serverTimestamp(),
      fulfilledByUid: actorUid,
      exportPath: path,
      exportExpiresHint: "7d_signed_url",
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  await writeRightsAudit(db, {
    requestId: id,
    type: data.type,
    status: "fulfilled_export",
  });
  return { ok: true, requestId: id, downloadUrl };
}

async function updateRightsRequest(
  db,
  actorUid,
  {
    requestId,
    status,
    staffNote,
    legalHold,
    extendMonths,
    clockStopDays,
    refuseReason,
    art19RecipientId,
    art19Status,
    art19Note,
  }
) {
  await requireRightsStaff(db, actorUid);
  const id = String(requestId || "").trim();
  if (!id) throw new HttpsError("invalid-argument", "requestId required");
  const ref = db.collection("accountRightsRequests").doc(id);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Rights request not found");
  const data = snap.data() || {};
  const patch = { updatedAt: FieldValue.serverTimestamp() };

  if (typeof legalHold === "boolean") {
    patch.legalHold = legalHold;
    patch.legalHoldSetByUid = actorUid;
    patch.legalHoldSetAt = FieldValue.serverTimestamp();
  }

  if (extendMonths === 2 || extendMonths === 1) {
    const base = data.dueAt?.toDate?.() || dueAtFrom();
    const next = new Date(base.getTime() + extendMonths * MONTH_MS);
    patch.dueAt = Timestamp.fromDate(next);
    patch.extensionMonths = (Number(data.extensionMonths) || 0) + extendMonths;
    patch.extensionNotifiedAt = FieldValue.serverTimestamp();
  }

  if (clockStopDays && Number(clockStopDays) > 0) {
    const until = new Date(
      Date.now() + Number(clockStopDays) * 24 * 60 * 60 * 1000
    );
    patch.clockStoppedUntil = Timestamp.fromDate(until);
  }

  if (status) {
    const s = String(status).trim();
    if (!["open", "fulfilled", "refused", "closed"].includes(s)) {
      throw new HttpsError("invalid-argument", "invalid status");
    }
    patch.status = s;
    if (s === "refused") {
      patch.refuseReason = String(refuseReason || "").trim().slice(0, 2000);
      patch.refuseIcoNotice =
        "You can complain to the ICO (ico.org.uk) or seek a judicial remedy.";
    }
    if (s === "fulfilled" || s === "closed" || s === "refused") {
      patch.closedAt = FieldValue.serverTimestamp();
      patch.closedByUid = actorUid;
    }
  }

  const note = String(staffNote || "").trim().slice(0, 2000);
  if (note) patch.staffNote = note;

  if (art19RecipientId) {
    const tasks = Array.isArray(data.art19Tasks) ? [...data.art19Tasks] : [];
    const idx = tasks.findIndex((t) => t.id === art19RecipientId);
    if (idx >= 0) {
      tasks[idx] = {
        ...tasks[idx],
        status: String(art19Status || "notified").slice(0, 40),
        note: String(art19Note || "").trim().slice(0, 500) || null,
        at: new Date().toISOString(),
        byUid: actorUid,
      };
      patch.art19Tasks = tasks;
    }
  }

  await ref.set(patch, { merge: true });
  await writeRightsAudit(db, {
    requestId: id,
    type: data.type,
    status: patch.status || (legalHold != null ? "legal_hold" : "updated"),
  });
  return { ok: true, requestId: id };
}

module.exports = {
  RIGHTS_TYPES,
  DEFAULT_RECIPIENTS,
  hasLegalHold,
  createRightsRequest,
  fulfilAccessExport,
  updateRightsRequest,
  buildExportPackage,
  writeRightsAudit,
};
