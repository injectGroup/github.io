/**
 * Prepaid Plus pass expiry (daily sweep).
 *
 * Why: a lapsed pass must drop to Free even if the member never reopens the
 * app, and members get one heads-up before the pass ends. Both queries are
 * single-field range reads on planExpiresAt, so no composite index is needed.
 * Open-ended Plus (no planExpiresAt) is never touched here.
 */

const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const { createUserNotification } = require("./notifications");
const { planExpiringNotificationCopy } = require("./planExpiryCopy");

const REMINDER_LEAD_MS = 3 * 24 * 60 * 60 * 1000;
const SWEEP_BATCH = 200;
const REMINDER_DEEP_LINK = "plan.home";

/** Accepts Firestore Timestamp, Date, or epoch millis; anything else is null. */
function toMillis(value) {
  if (value === null || value === undefined) return null;
  if (typeof value.toMillis === "function") return value.toMillis();
  if (value instanceof Date) return value.getTime();
  if (typeof value === "number" && Number.isFinite(value)) return value;
  return null;
}

/**
 * True when a Plus pass ends within the reminder window and this expiry has
 * not been reminded yet. A new purchase sets a new expiry, which re-arms it.
 */
function reminderDue({ planTier, planExpiresAt, nowMs, lastReminderForMs }) {
  if (planTier !== "plus") return false;
  const expiresMs = toMillis(planExpiresAt);
  if (expiresMs === null) return false;
  const endsInWindow =
    expiresMs > nowMs && expiresMs <= nowMs + REMINDER_LEAD_MS;
  if (!endsInWindow) return false;
  return lastReminderForMs !== expiresMs;
}

/** Stable per-expiry source id so the in-app reminder is created once. */
function reminderSourceId(expiresMs) {
  return `plan_expiring_${expiresMs}`;
}

/**
 * Drops every user whose planExpiresAt has passed back to Free.
 * Returns counts only; per-user failures are logged with a stable code.
 */
async function expireLapsedPasses(db, { now = new Date(), limit = SWEEP_BATCH } = {}) {
  const snap = await db
    .collection("users")
    .where("planExpiresAt", "<=", Timestamp.fromDate(now))
    .limit(limit)
    .get();

  let expired = 0;
  let failed = 0;
  for (const doc of snap.docs) {
    try {
      await doc.ref.update({
        planTier: "free",
        planExpiresAt: FieldValue.delete(),
      });
      expired += 1;
    } catch (err) {
      failed += 1;
      console.error(
        "plan_expiry_failed",
        JSON.stringify({ uid: doc.id, message: err?.message || String(err) })
      );
    }
  }
  return { scanned: snap.size, expired, failed };
}

/**
 * Creates the in-app reminder and sends one email for each pass ending soon.
 * `sendReminder({ email, expiresAt })` must resolve truthy only when the mail
 * was actually sent, so a failed send is retried on the next run.
 */
async function remindExpiringPasses(
  db,
  { now = new Date(), limit = SWEEP_BATCH, sendReminder } = {}
) {
  const nowMs = now.getTime();
  const snap = await db
    .collection("users")
    .where("planExpiresAt", ">", Timestamp.fromMillis(nowMs))
    .where("planExpiresAt", "<=", Timestamp.fromMillis(nowMs + REMINDER_LEAD_MS))
    .limit(limit)
    .get();

  let reminded = 0;
  let emailed = 0;
  let failed = 0;
  for (const doc of snap.docs) {
    const data = doc.data() || {};
    const expiresMs = toMillis(data.planExpiresAt);
    const isDue = reminderDue({
      planTier: data.planTier,
      planExpiresAt: data.planExpiresAt,
      nowMs,
      lastReminderForMs: toMillis(data.planExpiryReminderForMs),
    });
    if (!isDue) continue;

    try {
      const notice = planExpiringNotificationCopy();
      await createUserNotification(db, {
        uid: doc.id,
        type: "plan_expiring",
        title: notice.title,
        body: notice.body,
        deepLink: REMINDER_DEEP_LINK,
        sourceId: reminderSourceId(expiresMs),
      });
      reminded += 1;

      const email = String(data.email || "").trim();
      if (!email || typeof sendReminder !== "function") continue;
      const sent = await sendReminder({
        email,
        expiresAt: new Date(expiresMs),
      });
      if (!sent) continue;
      await doc.ref.update({ planExpiryReminderForMs: expiresMs });
      emailed += 1;
    } catch (err) {
      failed += 1;
      console.error(
        "plan_expiry_reminder_failed",
        JSON.stringify({ uid: doc.id, message: err?.message || String(err) })
      );
    }
  }
  return { scanned: snap.size, reminded, emailed, failed };
}

module.exports = {
  REMINDER_LEAD_MS,
  reminderDue,
  reminderSourceId,
  toMillis,
  expireLapsedPasses,
  remindExpiringPasses,
};
