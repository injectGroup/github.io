/**
 * Account deletion — soft-delete (30-day grace) + hard anonymization.
 * Why: UK GDPR Right to Erasure without annihilating community/AI statistical data.
 */
const { createHash, randomUUID } = require("crypto");
const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const { getAuth } = require("firebase-admin/auth");
const { getStorage } = require("firebase-admin/storage");
const { BigQuery } = require("@google-cloud/bigquery");
const { maskPii } = require("./workspace");

const PROJECT = process.env.GCLOUD_PROJECT || process.env.GCP_PROJECT || "gudgide";
const DATASET = process.env.KNOWLEDGE_BQ_DATASET || "gudgide_iso";
const AUDIT_TABLE =
  process.env.ACCOUNT_DELETION_BQ_TABLE || "account_deletion_events";
const STORAGE_BUCKET =
  process.env.FIREBASE_STORAGE_BUCKET || "gudgide.firebasestorage.app";
const GRACE_DAYS = 30;
const HARD_DELETE_BATCH = 5;
const MESSAGE_SCRUB_LIMIT = 80;

const FORMER_MEMBER_NAMETAG = {
  displayName: "Former Member",
  photoUrl: "",
  level: 0,
  tier: "member",
  trustScore: 0,
  topBadge: null,
};

/** PII keys wiped from users/{uid} on hard anonymization. */
const USER_PII_KEYS = [
  "fullLegalName",
  "email",
  "profilePhotoUrl",
  "phone",
  "phoneUk",
  "phoneNg",
  "fullAddress",
  "ukFullAddress",
  "ngFullAddress",
  "addressHouseNumber",
  "addressStreet",
  "addressLine2",
  "addressCity",
  "addressRegion",
  "addressPostalCode",
  "addressLat",
  "addressLng",
  "savedListingIds",
  "ukIdNumber",
  "ukIdImageUrl",
  "nin",
  "ninImageUrl",
  "passportNumber",
  "passportImageUrl",
  "mentorshipTitle",
  "mentorshipRateLabel",
  "mentorshipBlurb",
];

/**
 * Identity fields on `accountDeletionRequests/{id}` removed when a request
 * closes. Why: a function (not a constant) because each FieldValue.delete()
 * sentinel is created fresh per write.
 */
function requestPiiRedaction() {
  return {
    email: FieldValue.delete(),
    fullLegalName: FieldValue.delete(),
    phone: FieldValue.delete(),
    reasonDetail: FieldValue.delete(),
  };
}

function anonymizedAuthorId(uid) {
  const hash = createHash("sha256").update(`gudgide-anon:${uid}`).digest("hex");
  return `anon_${hash.slice(0, 24)}`;
}

function dueDateFrom(now = new Date()) {
  const due = new Date(now.getTime());
  due.setUTCDate(due.getUTCDate() + GRACE_DAYS);
  return due;
}

function bigquery() {
  return new BigQuery({ projectId: PROJECT });
}

async function ensureAccountDeletionAuditTable() {
  const bq = bigquery();
  const [datasets] = await bq.getDatasets();
  const exists = datasets.some((d) => d.id === DATASET);
  if (!exists) {
    await bq.createDataset(DATASET, { location: "EU" });
  }
  const dataset = bq.dataset(DATASET);
  const table = dataset.table(AUDIT_TABLE);
  const [tableExists] = await table.exists();
  if (!tableExists) {
    await dataset.createTable(AUDIT_TABLE, {
      schema: {
        fields: [
          { name: "requestId", type: "STRING" },
          { name: "status", type: "STRING" },
          { name: "fulfilledAt", type: "TIMESTAMP" },
          { name: "ingestedAt", type: "TIMESTAMP" },
        ],
      },
      timePartitioning: { type: "DAY", field: "fulfilledAt" },
    });
  }
  return table;
}

/**
 * PII-free ISO audit row (no email / name / uid in the audit payload).
 */
async function writeDeletionAudit(db, { requestId, status }) {
  const fulfilledAt = new Date();
  const eventId = randomUUID();
  await db.collection("accountDeletionEvents").doc(eventId).set({
    requestId: String(requestId),
    status: String(status),
    fulfilledAt: Timestamp.fromDate(fulfilledAt),
    createdAt: FieldValue.serverTimestamp(),
  });
  try {
    const table = await ensureAccountDeletionAuditTable();
    await table.insert(
      [
        {
          requestId: String(requestId),
          status: String(status),
          fulfilledAt: BigQuery.timestamp(fulfilledAt),
          ingestedAt: BigQuery.timestamp(new Date()),
        },
      ],
      { skipInvalidRows: false, ignoreUnknownValues: true }
    );
  } catch (err) {
    console.error(
      "account_deletion_bq_insert_failed",
      err?.message || String(err)
    );
  }
  return { eventId, requestId, status };
}

/**
 * Soft-delete: flag account, hide public signals, create request doc.
 * Auth stays so the user can cancel by logging in.
 */
async function scheduleAccountDeletion(
  db,
  { uid, email, fullLegalName, survey }
) {
  const requestId = randomUUID().replace(/-/g, "").slice(0, 12).toUpperCase();
  const now = new Date();
  const due = dueDateFrom(now);

  await db.collection("users").doc(uid).set(
    {
      accountStatus: "scheduled_for_deletion",
      deletionRequestedAt: Timestamp.fromDate(now),
      deletionDueAt: Timestamp.fromDate(due),
      deletionRequestId: requestId,
      mentorshipListingActive: false,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  // Why: complaint deletions stay red/high; normal exits are orange/normal but
  // still create a priority Admin alert so the grace window is never missed.
  const hasComplaint = survey?.hasComplaint === true;
  const priority = hasComplaint ? "high" : "normal";

  await db.collection("accountDeletionRequests").doc(requestId).set({
    // Why: ops need uid while request is open; hard anonymization redacts this doc.
    uid,
    email: String(email || "").trim().toLowerCase() || null,
    status: "scheduled",
    // Why: the Admin dashboard lists open requests with the follow-up the member
    // asked for; name / phone / free text are redacted once the request closes.
    priority,
    hasComplaint,
    fullLegalName: String(fullLegalName || "").trim() || null,
    reasonCode: survey?.reasonCode || "not_given",
    reasonLabel: survey?.reasonLabel || "Not given",
    reasonDetail: survey?.reasonDetail || null,
    contactPreference: survey?.contactPreference || "email",
    phone: survey?.phone || null,
    requestedAt: Timestamp.fromDate(now),
    dueAt: Timestamp.fromDate(due),
    createdAt: FieldValue.serverTimestamp(),
  });

  try {
    const { createAdminNotification } = require("./adminNotifications");
    await createAdminNotification(db, {
      type: "account_deletion",
      title: hasComplaint
        ? "Priority · Account deletion (complaint)"
        : "Priority · Account deletion",
      body: `${String(fullLegalName || email || uid).slice(0, 80)} · due ${due.toISOString().slice(0, 10)}`,
      deepLink: "admin.dashboard.deletions",
      sourceId: `deletion_${requestId}`,
      priority,
    });
  } catch (err) {
    console.warn("admin_notif_deletion_failed", err?.message || String(err));
  }

  return { requestId, dueAt: due.toISOString(), graceDays: GRACE_DAYS };
}

/**
 * Cancel soft-delete when the user logs back in during the grace period,
 * or when staff mark a retention save (convinced the member to stay).
 *
 * @param {{ uid: string, cancelledBy?: string, cancelledByUid?: string, note?: string }} opts
 */
async function cancelAccountDeletion(db, { uid, cancelledBy, cancelledByUid, note }) {
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  if (!snap.exists) {
    return { cancelled: false, reason: "no_user" };
  }
  const data = snap.data() || {};
  if (data.accountStatus !== "scheduled_for_deletion") {
    return { cancelled: false, reason: "not_scheduled" };
  }
  const requestId = data.deletionRequestId || null;
  await userRef.set(
    {
      accountStatus: FieldValue.delete(),
      deletionRequestedAt: FieldValue.delete(),
      deletionDueAt: FieldValue.delete(),
      deletionRequestId: FieldValue.delete(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  if (requestId) {
    const requestPatch = {
      status: "cancelled",
      cancelledAt: FieldValue.serverTimestamp(),
      // Why: drop contact details once cancelled — request is no longer actionable.
      // reasonCode / contactPreference stay: they hold no identity.
      ...requestPiiRedaction(),
    };
    const by = String(cancelledBy || "").trim().slice(0, 64);
    if (by) requestPatch.cancelledBy = by;
    if (cancelledByUid) {
      requestPatch.cancelledByUid = String(cancelledByUid).trim();
    }
    const retentionNote = String(note || "").trim().slice(0, 2000);
    if (retentionNote) requestPatch.staffRetentionNote = retentionNote;
    await db.collection("accountDeletionRequests").doc(requestId).set(
      requestPatch,
      { merge: true }
    );
  }
  return { cancelled: true, requestId };
}

async function deleteStoragePrefix(prefix) {
  const bucket = getStorage().bucket(STORAGE_BUCKET);
  try {
    await bucket.deleteFiles({ prefix, force: true });
  } catch (err) {
    console.warn(
      "account_deletion_storage_prefix_failed",
      prefix,
      err?.message || String(err)
    );
  }
}

/**
 * Optional Gemini Flash scrub for residual PII in chat text.
 * Always applies deterministic maskPii first.
 */
async function scrubMessageText(text) {
  let out = maskPii(text);
  if (!out || out.length < 8) return out;
  // Why: only spend model tokens when text still looks like it may hold PII.
  const maybePii =
    /@|\b\d{6,}\b|\bpassport\b|\bnin\b|\bphone\b|\+\d/i.test(out);
  if (!maybePii) return out;
  try {
    const { GoogleGenAI } = require("@google/genai");
    const location = process.env.VERTEX_LOCATION || "global";
    const model = process.env.VERTEX_MODEL || "gemini-3.8-flash";
    const ai = new GoogleGenAI({
      vertexai: true,
      project: PROJECT,
      location,
    });
    const prompt =
      "Redact any personal identifiers (names, emails, phones, passport/NIN/" +
      "ID numbers, exact addresses) from this community chat message. " +
      "Replace them with [redacted]. Keep the rest of the wording so the " +
      "conversation still makes sense. Return only the redacted message text.\n\n" +
      out.slice(0, 2000);
    const resp = await ai.models.generateContent({
      model,
      contents: prompt,
      config: { temperature: 0.1, maxOutputTokens: 512 },
    });
    const redacted = String(resp?.text || "").trim();
    if (redacted) out = maskPii(redacted);
  } catch (err) {
    console.warn(
      "account_deletion_gemini_scrub_skip",
      err?.message || String(err)
    );
  }
  return out;
}

async function anonymizeChatMessages(db, uid, anonId) {
  const roomsSnap = await db.collection("chatRooms").limit(50).get();
  let total = 0;
  for (const room of roomsSnap.docs) {
    const messagesRef = room.ref.collection("messages");
    let lastDoc = null;
    let scrubbed = 0;
    // Page until no more authored messages or scrub budget exhausted for this run.
    for (;;) {
      let q = messagesRef.where("authorId", "==", uid).limit(50);
      if (lastDoc) q = q.startAfter(lastDoc);
      const snap = await q.get();
      if (snap.empty) break;
      lastDoc = snap.docs[snap.docs.length - 1];
      let batch = db.batch();
      let ops = 0;
      for (const doc of snap.docs) {
        const data = doc.data() || {};
        let text = String(data.text || "");
        if (scrubbed < MESSAGE_SCRUB_LIMIT) {
          text = await scrubMessageText(text);
          scrubbed += 1;
        } else {
          text = maskPii(text);
        }
        batch.update(doc.ref, {
          authorId: anonId,
          text,
          authorNametag: FORMER_MEMBER_NAMETAG,
          anonymizedAt: FieldValue.serverTimestamp(),
        });
        ops += 1;
        total += 1;
        if (ops >= 400) {
          await batch.commit();
          batch = db.batch();
          ops = 0;
        }
      }
      if (ops > 0) await batch.commit();
      if (snap.size < 50) break;
    }
  }
  return total;
}

async function anonymizeJourneyAndInsights(db, uid, anonId) {
  const journeyRef = db.collection("journeys").doc(uid);
  const journeySnap = await journeyRef.get();
  if (journeySnap.exists) {
    const tasksSnap = await journeyRef.collection("tasks").get();
    let batch = db.batch();
    let ops = 0;
    for (const doc of tasksSnap.docs) {
      const data = doc.data() || {};
      batch.update(doc.ref, {
        submissionText: maskPii(String(data.submissionText || "")),
        attachedFileUrl: FieldValue.delete(),
        anonymizedAt: FieldValue.serverTimestamp(),
      });
      ops += 1;
      if (ops >= 400) {
        await batch.commit();
        batch = db.batch();
        ops = 0;
      }
    }
    if (ops > 0) await batch.commit();

    const shares = await journeyRef.collection("dossierShares").get();
    batch = db.batch();
    ops = 0;
    for (const doc of shares.docs) {
      batch.delete(doc.ref);
      ops += 1;
      if (ops >= 400) {
        await batch.commit();
        batch = db.batch();
        ops = 0;
      }
    }
    if (ops > 0) await batch.commit();

    // Keep journey metrics (stageStatus, badges, pathway) without identity fields.
    await journeyRef.set(
      {
        anonymized: true,
        anonymizedAuthorId: anonId,
        targetRelocationLabel: FieldValue.delete(),
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }

  const insights = await db
    .collection("journeyInsights")
    .where("userId", "==", uid)
    .limit(200)
    .get();
  let batch = db.batch();
  let ops = 0;
  for (const doc of insights.docs) {
    const data = doc.data() || {};
    batch.update(doc.ref, {
      userId: anonId,
      summary: maskPii(String(data.summary || "")).slice(0, 280),
      anonymizedAt: FieldValue.serverTimestamp(),
    });
    ops += 1;
    if (ops >= 400) {
      await batch.commit();
      batch = db.batch();
      ops = 0;
    }
  }
  if (ops > 0) await batch.commit();

  const wisdom = await db
    .collection("communityWisdom")
    .where("userId", "==", uid)
    .limit(200)
    .get();
  batch = db.batch();
  ops = 0;
  for (const doc of wisdom.docs) {
    batch.update(doc.ref, {
      userId: anonId,
      anonymizedAt: FieldValue.serverTimestamp(),
    });
    ops += 1;
    if (ops >= 400) {
      await batch.commit();
      batch = db.batch();
      ops = 0;
    }
  }
  if (ops > 0) await batch.commit();
}

async function deleteSubcollections(db, uid) {
  const userRef = db.collection("users").doc(uid);
  for (const sub of [
    "workspaceCalendar",
    "workspaceNotes",
    "workspaceDocuments",
    "workspacePending",
    "workspaceMeta",
  ]) {
    const snap = await userRef.collection(sub).limit(400).get();
    if (snap.empty) continue;
    let batch = db.batch();
    let ops = 0;
    for (const doc of snap.docs) {
      batch.delete(doc.ref);
      ops += 1;
      if (ops >= 400) {
        await batch.commit();
        batch = db.batch();
        ops = 0;
      }
    }
    if (ops > 0) await batch.commit();
  }
}

async function redactSecondaryCollections(db, uid, anonId, email) {
  await db.collection("identityVerification").doc(uid).delete().catch(() => {});
  await db.collection("emailOtps").doc(uid).delete().catch(() => {});

  if (email) {
    const indexId = `${uid}__${email}`;
    await db.collection("dossierInviteIndex").doc(indexId).delete().catch(() => {});
  }

  const invites = await db
    .collection("dossierInvites")
    .where("ownerUid", "==", uid)
    .limit(100)
    .get();
  let batch = db.batch();
  let ops = 0;
  for (const doc of invites.docs) {
    batch.delete(doc.ref);
    ops += 1;
    if (ops >= 400) {
      await batch.commit();
      batch = db.batch();
      ops = 0;
    }
  }
  if (ops > 0) await batch.commit();

  // Feedback / escalations / moderation: strip nested PII snapshots; keep ids as anon.
  for (const [collection, field] of [
    ["feedback", "userId"],
    ["escalations", "userId"],
    ["moderationFlags", "userId"],
    ["reputationEvents", "uid"],
  ]) {
    const snap = await db
      .collection(collection)
      .where(field, "==", uid)
      .limit(100)
      .get();
    batch = db.batch();
    ops = 0;
    for (const doc of snap.docs) {
      const patch = {
        [field]: anonId,
        anonymizedAt: FieldValue.serverTimestamp(),
      };
      if (collection === "feedback") {
        patch.user = FieldValue.delete();
        patch.email = FieldValue.delete();
        // Why: files live under users/{uid}/ and are deleted below — drop dead links.
        patch.screenshots = FieldValue.delete();
      }
      if (collection === "escalations") {
        patch.transcriptSnippet = maskPii(
          String(doc.data()?.transcriptSnippet || "")
        );
        // Why: member-report cases keep the message text and the reporter's note.
        if (doc.data()?.kind === "member_report") {
          patch.messageText = maskPii(String(doc.data()?.messageText || ""));
          patch.note = maskPii(String(doc.data()?.note || ""));
        }
      }
      if (collection === "moderationFlags") {
        patch.text = maskPii(String(doc.data()?.text || ""));
      }
      batch.update(doc.ref, patch);
      ops += 1;
      if (ops >= 400) {
        await batch.commit();
        batch = db.batch();
        ops = 0;
      }
    }
    if (ops > 0) await batch.commit();
  }

  // paymentEvents retained for HMRC — only detach live identity email if present.
  const payments = await db
    .collection("paymentEvents")
    .where("userId", "==", uid)
    .limit(100)
    .get();
  batch = db.batch();
  ops = 0;
  for (const doc of payments.docs) {
    batch.update(doc.ref, {
      email: FieldValue.delete(),
      accountAnonymized: true,
      anonymizedAt: FieldValue.serverTimestamp(),
    });
    ops += 1;
    if (ops >= 400) {
      await batch.commit();
      batch = db.batch();
      ops = 0;
    }
  }
  if (ops > 0) await batch.commit();
}

/**
 * Hard anonymization for one due account.
 * @param {{ fulfilledBy?: string, adminReason?: string, actorUid?: string }} [opts]
 */
async function hardAnonymizeAccount(db, userDoc, opts = {}) {
  const uid = userDoc.id;
  const data = userDoc.data() || {};
  const { hasLegalHold } = require("./accountRights");
  if (await hasLegalHold(db, uid)) {
    const err = new Error("legal_hold_blocks_erasure");
    err.code = "legal_hold";
    throw err;
  }
  const requestId =
    data.deletionRequestId || randomUUID().replace(/-/g, "").slice(0, 12).toUpperCase();
  const email = String(data.email || "").trim().toLowerCase();
  const anonId = anonymizedAuthorId(uid);

  await anonymizeChatMessages(db, uid, anonId);
  await anonymizeJourneyAndInsights(db, uid, anonId);
  await deleteSubcollections(db, uid);
  await redactSecondaryCollections(db, uid, anonId, email);
  await deleteStoragePrefix(`users/${uid}/`);
  await deleteStoragePrefix(`journeys/${uid}/`);
  // Why: the syncPublicProfile trigger would also remove this once the tombstone
  // below lands, but erasure must not depend on a trigger running.
  await db.collection("publicProfiles").doc(uid).delete();

  const tombstone = {
    accountStatus: "anonymized",
    anonymizedAuthorId: anonId,
    deletionRequestId: requestId,
    deletionFulfilledAt: FieldValue.serverTimestamp(),
    mentorshipListingActive: false,
    emailVerified: false,
    identityLevel: 0,
    onboardingComplete: false,
    roles: [],
    pinnedBadgeIds: [],
    reputationBadgeIds: [],
    updatedAt: FieldValue.serverTimestamp(),
  };
  for (const key of USER_PII_KEYS) {
    tombstone[key] = FieldValue.delete();
  }
  // Why: keep a non-identifying stub doc so foreign keys / rules do not 404 mid-read.
  tombstone.fullLegalName = "Former Member";
  tombstone.email = "";
  await db.collection("users").doc(uid).set(tombstone, { merge: true });

  // Redact open request doc (drop email/uid after fulfillment).
  const requestPatch = {
    status: "fulfilled",
    fulfilledAt: FieldValue.serverTimestamp(),
    uid: FieldValue.delete(),
    ...requestPiiRedaction(),
  };
  if (opts.fulfilledBy) {
    requestPatch.fulfilledBy = String(opts.fulfilledBy).slice(0, 64);
  }
  if (opts.adminReason) {
    requestPatch.adminReason = String(opts.adminReason).trim().slice(0, 1000);
  }
  if (opts.actorUid) {
    requestPatch.fulfilledByUid = opts.actorUid;
  }
  await db.collection("accountDeletionRequests").doc(requestId).set(
    requestPatch,
    { merge: true }
  );

  try {
    await getAuth().deleteUser(uid);
  } catch (err) {
    // Why: Auth may already be gone if a prior run partially succeeded.
    console.warn(
      "account_deletion_auth_delete_skip",
      uid,
      err?.code || err?.message || String(err)
    );
  }

  await writeDeletionAudit(db, { requestId, status: "Success" });
  return { uid, requestId, anonId };
}

/**
 * Daily worker: process due soft-deletes (capped batch).
 */
async function processScheduledAccountDeletions(db, opts = {}) {
  const limit = Math.min(Number(opts.limit) || HARD_DELETE_BATCH, 20);
  const now = Timestamp.now();
  const snap = await db
    .collection("users")
    .where("accountStatus", "==", "scheduled_for_deletion")
    .where("deletionDueAt", "<=", now)
    .limit(limit)
    .get();

  const results = [];
  for (const doc of snap.docs) {
    try {
      const result = await hardAnonymizeAccount(db, doc);
      results.push({ ...result, ok: true });
    } catch (err) {
      console.error(
        "account_deletion_hard_failed",
        doc.id,
        err?.message || String(err)
      );
      results.push({
        uid: doc.id,
        ok: false,
        error: String(err?.message || err).slice(0, 300),
        legalHold: err?.code === "legal_hold",
      });
      const requestId = doc.data()?.deletionRequestId;
      if (requestId && err?.code !== "legal_hold") {
        await writeDeletionAudit(db, {
          requestId,
          status: "Failed",
        }).catch(() => {});
      }
    }
  }
  return { processed: results.length, results };
}

/**
 * Staff: erase immediately (same hardAnonymizeAccount map; skip grace).
 */
async function adminEraseAccountNow(
  db,
  actorUid,
  { uid, reason, confirmPhrase, identityVerified }
) {
  const { HttpsError } = require("firebase-functions/v2/https");
  const customerSafe = require("./customerSafe");
  const roles = (await db.collection("users").doc(actorUid).get()).data()?.roles || [];
  const isSuper = roles.includes("superAdmin");
  if (!isSuper && !roles.includes("staff")) {
    throw new HttpsError("permission-denied", "Staff only");
  }
  const actorSnap = await db.collection("users").doc(actorUid).get();
  const privileges = customerSafe.effectivePrivileges(
    roles,
    actorSnap.data() || {}
  );
  if (!isSuper && !customerSafe.hasPriv(privileges, "deletions")) {
    throw new HttpsError("permission-denied", "deletions privilege required");
  }
  if (identityVerified !== true) {
    throw new HttpsError(
      "failed-precondition",
      "Confirm identityVerified after matching registered email/phone"
    );
  }
  if (String(confirmPhrase || "").trim() !== "ERASE NOW") {
    throw new HttpsError(
      "failed-precondition",
      'Type confirmPhrase exactly: ERASE NOW'
    );
  }
  const targetUid = String(uid || "").trim();
  if (!targetUid) throw new HttpsError("invalid-argument", "uid required");
  if (targetUid === actorUid) {
    throw new HttpsError("failed-precondition", "Cannot erase your own staff account this way");
  }
  const adminReason = String(reason || "").trim();
  if (adminReason.length < 8) {
    throw new HttpsError("invalid-argument", "reason required (min 8 characters)");
  }

  const userRef = db.collection("users").doc(targetUid);
  const userSnap = await userRef.get();
  if (!userSnap.exists) throw new HttpsError("not-found", "User not found");
  const userData = userSnap.data() || {};
  if (userData.accountStatus === "anonymized") {
    throw new HttpsError("failed-precondition", "Account already anonymized");
  }

  // Ensure a deletion request id exists for audit continuity.
  let requestId = userData.deletionRequestId;
  if (!requestId || userData.accountStatus !== "scheduled_for_deletion") {
    const scheduled = await scheduleAccountDeletion(db, {
      uid: targetUid,
      email: userData.email,
      fullLegalName: userData.fullLegalName,
      survey: {
        reasonCode: "admin_erase",
        reasonLabel: "Admin erase-now",
        reasonDetail: adminReason,
        contactPreference: "email",
        phone: null,
      },
    });
    requestId = scheduled.requestId;
  }

  const fresh = await userRef.get();
  const result = await hardAnonymizeAccount(db, fresh, {
    fulfilledBy: "admin_immediate",
    adminReason,
    actorUid,
  });

  // Close any open rights erasure cases for this member.
  try {
    const rightsSnap = await db
      .collection("accountRightsRequests")
      .where("uid", "==", targetUid)
      .where("type", "==", "erasure")
      .where("status", "==", "open")
      .limit(20)
      .get();
    for (const doc of rightsSnap.docs) {
      await doc.ref.set(
        {
          status: "fulfilled",
          fulfilledAt: FieldValue.serverTimestamp(),
          fulfilledByUid: actorUid,
          staffNote: `Fulfilled by admin erase-now (${result.requestId})`,
          updatedAt: FieldValue.serverTimestamp(),
        },
        { merge: true }
      );
    }
  } catch (err) {
    console.warn("admin_erase_rights_close_failed", err?.message || String(err));
  }

  return { ok: true, ...result };
}

module.exports = {
  GRACE_DAYS,
  FORMER_MEMBER_NAMETAG,
  anonymizedAuthorId,
  requestPiiRedaction,
  scheduleAccountDeletion,
  cancelAccountDeletion,
  hardAnonymizeAccount,
  processScheduledAccountDeletions,
  adminEraseAccountNow,
  writeDeletionAudit,
};
