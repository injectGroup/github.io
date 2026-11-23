/**
 * Backfill Admin Alerts for recent signups / feedback / payments that never
 * got `adminNotifications` rows (pre-deploy gap).
 *
 * Usage (from functions/):
 *   node scripts/backfillAdminNotifications.js
 */
const { initializeApp } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { createAdminNotification } = require("../lib/adminNotifications");
const { resolvePathwayCopy } = require("../lib/registrationEmailHtml");

try {
  initializeApp({ projectId: "gudgide" });
} catch (_) {
  /* already init */
}

const db = getFirestore();
const LIMIT = Number(process.env.BACKFILL_LIMIT || 40);

async function backfillSignups() {
  const snap = await db
    .collection("users")
    .where("emailVerified", "==", true)
    .orderBy("createdAt", "desc")
    .limit(LIMIT)
    .get()
    .catch(async () => {
      // Why: some projects lack the composite; fall back to a wider scan.
      const all = await db.collection("users").limit(200).get();
      const rows = all.docs
        .filter((d) => d.data()?.emailVerified === true)
        .sort((a, b) => {
          const ta = a.data()?.createdAt?.toMillis?.() || 0;
          const tb = b.data()?.createdAt?.toMillis?.() || 0;
          return tb - ta;
        })
        .slice(0, LIMIT);
      return { docs: rows };
    });

  let wrote = 0;
  let skipped = 0;
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const roles = Array.isArray(data.roles) ? data.roles : [];
    if (roles.includes("superAdmin") || roles.includes("staff")) {
      skipped += 1;
      continue;
    }
    const email = String(data.email || "").trim().toLowerCase();
    const firstName = String(data.fullLegalName || "")
      .trim()
      .split(/\s+/)[0];
    const pathway = String(data.pathway || "other").trim().toLowerCase() || "other";
    const pathwayLabel = resolvePathwayCopy(pathway).label;
    const corridorLabel = String(data.corridor || "").trim() || "—";
    const result = await createAdminNotification(db, {
      type: "signup",
      title: "New member registered",
      body: `${firstName || email || "Member"} verified email · ${pathwayLabel} · corridor ${corridorLabel}`,
      deepLink: `admin.customer.${doc.id}`,
      sourceId: doc.id,
      priority: "normal",
      createdAt: data.createdAt || undefined,
    });
    if (result.skipped === "duplicate") skipped += 1;
    else if (result.ok) wrote += 1;
  }
  return { wrote, skipped, scanned: snap.docs.length };
}

async function backfillFeedback() {
  const snap = await db
    .collection("feedback")
    .orderBy("createdAt", "desc")
    .limit(LIMIT)
    .get();
  let wrote = 0;
  let skipped = 0;
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const kind = String(data.kind || "feedback");
    const category = String(data.category || "general");
    const categoryLabel = String(data.categoryLabel || category);
    const menu = String(data.menu || "App");
    const note = String(data.note || "");
    const result = await createAdminNotification(db, {
      type: "feedback",
      title:
        kind === "email_operators"
          ? "Email operators"
          : category === "complaint"
            ? "New feedback · Complaint"
            : `New feedback · ${categoryLabel}`,
      body: `${menu} · ${note.slice(0, 140)}`,
      deepLink: "admin.dashboard.feedback",
      sourceId: `feedback_${doc.id}`,
      priority: category === "complaint" ? "high" : "normal",
      createdAt: data.createdAt || undefined,
    });
    if (result.skipped === "duplicate") skipped += 1;
    else if (result.ok) wrote += 1;
  }
  return { wrote, skipped, scanned: snap.docs.length };
}

async function backfillPayments() {
  const snap = await db
    .collection("paymentEvents")
    .orderBy("createdAt", "desc")
    .limit(LIMIT)
    .get();
  let wrote = 0;
  let skipped = 0;
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const email = String(data.email || data.userId || "").trim();
    const product = String(data.product || "payment");
    const status = String(data.status || "recorded");
    const gateway = String(data.gateway || "");
    const currency = String(data.currency || "");
    const amountMinor = Number(data.amountMinor || 0);
    const amountLabel =
      currency && amountMinor
        ? `${currency.toUpperCase()} ${(amountMinor / 100).toFixed(2)}`
        : "amount n/a";
    const result = await createAdminNotification(db, {
      type: "payment",
      title: "Payment recorded",
      body: `${email} · ${product} · ${status}${gateway ? ` · ${gateway}` : ""} · ${amountLabel}`,
      deepLink: data.userId
        ? `admin.customer.${data.userId}`
        : "admin.dashboard",
      sourceId: doc.id,
      priority: "high",
      createdAt: data.createdAt || undefined,
    });
    if (result.skipped === "duplicate") skipped += 1;
    else if (result.ok) wrote += 1;
  }
  return { wrote, skipped, scanned: snap.docs.length };
}

(async () => {
  const signups = await backfillSignups();
  const feedback = await backfillFeedback();
  const payments = await backfillPayments();
  console.log(
    JSON.stringify(
      { ok: true, signups, feedback, payments },
      null,
      2
    )
  );
})().catch((err) => {
  console.error(err);
  process.exit(1);
});
