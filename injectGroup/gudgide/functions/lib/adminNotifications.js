/**
 * Broadcast Admin activity notices for the staff console inbox.
 * Why: one collection for all staff — deepLink routes into Admin tab/module.
 * Clients filter by opsEmailAlerts; super admin with no saved prefs sees all.
 */

const { FieldValue } = require("firebase-admin/firestore");
const { createHash } = require("crypto");
const { resolveOpsEmailCategory } = require("./opsEmailAlerts");

function stableId(type, sourceId) {
  const raw = `${type}__${sourceId || ""}`;
  if (raw.length <= 80 && /^[a-zA-Z0-9_-]+$/.test(raw)) return raw;
  const hash = createHash("sha256").update(raw).digest("hex").slice(0, 24);
  return `${type}_${hash}`.slice(0, 80);
}

/**
 * @param {FirebaseFirestore.Firestore} db
 * @param {{ type: string, title: string, body: string, deepLink: string,
 *           sourceId?: string, documentId?: string, audience?: string,
 *           priority?: "high" | "normal" | "low",
 *           createdAt?: FirebaseFirestore.Timestamp | Date }} opts
 */
async function createAdminNotification(db, opts) {
  const type = String(opts?.type || "").trim();
  const title = String(opts?.title || "").trim().slice(0, 200);
  const body = String(opts?.body || "").trim().slice(0, 1000);
  const deepLink = String(opts?.deepLink || "admin.dashboard").trim().slice(0, 120);
  const sourceId = opts?.sourceId
    ? String(opts.sourceId).trim().slice(0, 160)
    : null;
  const documentId = opts?.documentId
    ? String(opts.documentId).trim().slice(0, 160)
    : null;
  const audience = opts?.audience === "superAdmin" ? "superAdmin" : "staff";
  const priorityRaw = String(opts?.priority || "").trim().toLowerCase();
  const priority =
    priorityRaw === "high" || priorityRaw === "normal" || priorityRaw === "low"
      ? priorityRaw
      : null;
  const category = resolveOpsEmailCategory({ kind: type });

  if (!type || !title) return { ok: false, skipped: "invalid_args" };

  const ref = sourceId
    ? db.collection("adminNotifications").doc(stableId(type, sourceId))
    : db.collection("adminNotifications").doc();

  if (sourceId) {
    const existing = await ref.get();
    if (existing.exists) return { ok: true, skipped: "duplicate", id: ref.id };
  }

  await ref.set({
    type,
    category,
    title,
    body,
    deepLink,
    sourceId,
    ...(documentId ? { documentId } : {}),
    audience,
    ...(priority ? { priority } : {}),
    createdAt: opts?.createdAt || FieldValue.serverTimestamp(),
    schemaVersion: 1,
  });
  return { ok: true, id: ref.id };
}

module.exports = { createAdminNotification };
