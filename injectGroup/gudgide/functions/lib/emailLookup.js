/**
 * Throttled "does this email already have an account?" check for onboarding.
 *
 * Why this exists: onboarding must send a registered email down the login path
 * instead of a sign-up read-back. Firebase Auth's own client lookup is not
 * reliable once email enumeration protection is on, so the Admin SDK answers.
 *
 * Trade-off (see task W1): this reveals account existence to anyone who can
 * call it. It is therefore a plain callable, never an LLM tool, it returns a
 * single boolean, and it is throttled per IP so it cannot be used to sweep
 * address lists.
 */
const { consumeWindow } = require("./accountSecurityMail");

const HOUR_MS = 60 * 60 * 1000;

/** A real user retypes a handful of addresses; a sweep needs far more. */
const LOOKUP_LIMITS = {
  ipPerHour: 30,
  windowMs: HOUR_MS,
};

/**
 * @param {{
 *   db: import("firebase-admin/firestore").Firestore,
 *   auth: { getUserByEmail: (email: string) => Promise<unknown> },
 *   email: string,
 *   ip: string,
 *   nowMs?: number,
 * }} deps
 * @returns {Promise<"registered" | "not_registered" | "ip_throttled">}
 * Errors other than "user not found" propagate so the caller can report the
 * check as unavailable instead of guessing.
 */
async function lookupEmailRegistered({
  db,
  auth,
  email,
  ip,
  nowMs = Date.now(),
}) {
  const ipWindow = await consumeWindow(db, `lookup-ip:${ip}`, {
    limit: LOOKUP_LIMITS.ipPerHour,
    windowMs: LOOKUP_LIMITS.windowMs,
    nowMs,
  });
  if (!ipWindow.allowed) return "ip_throttled";

  try {
    await auth.getUserByEmail(email);
    return "registered";
  } catch (err) {
    if (err?.code === "auth/user-not-found") return "not_registered";
    throw err;
  }
}

module.exports = { LOOKUP_LIMITS, lookupEmailRegistered };
