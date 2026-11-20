/**
 * Branded account-security mail: password reset + sign-in email change.
 * Why: Firebase Auth's default templates cannot use our gold shell or the
 * guardian hero, so Functions mint the action link with the Admin SDK and send
 * it through our own SMTP path instead.
 */
const crypto = require("crypto");
const { Timestamp } = require("firebase-admin/firestore");
const {
  APP_URL,
  buildPasswordResetEmail,
  buildEmailChangeEmail,
} = require("./brandedEmail");

const EMAIL_PATTERN = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
const HOUR_MS = 60 * 60 * 1000;

/** Firebase Auth action links are valid for one hour and cannot be shortened. */
const ACTION_LINK_MINUTES = 60;

const RESET_LIMITS = {
  emailPerHour: 3,
  ipPerHour: 10,
  windowMs: HOUR_MS,
};

/** Re-auth must be this fresh before we mail an email-change link. */
const RECENT_LOGIN_SECONDS = 10 * 60;

const THROTTLE_COLLECTION = "passwordResetThrottle";

const ACTION_CODE_SETTINGS = { url: APP_URL, handleCodeInApp: false };

/** @returns {string | null} lowercase email, or null when malformed. */
function normalizeEmail(raw) {
  const value = String(raw || "").trim().toLowerCase();
  return value.length <= 254 && EMAIL_PATTERN.test(value) ? value : null;
}

function hashKey(value) {
  return crypto.createHash("sha256").update(String(value)).digest("hex");
}

/**
 * Fixed-window counter decision (pure).
 * @returns {{ allowed: boolean, count: number, windowStartMs: number }}
 */
function decideWindow({ count, windowStartMs, limit, windowMs, nowMs }) {
  const windowExpired =
    !Number.isFinite(windowStartMs) || nowMs - windowStartMs >= windowMs;
  if (windowExpired) {
    return { allowed: true, count: 1, windowStartMs: nowMs };
  }
  if (count >= limit) {
    return { allowed: false, count, windowStartMs };
  }
  return { allowed: true, count: count + 1, windowStartMs };
}

/** True when the ID token's last sign-in is recent enough for a sensitive change. */
function isRecentLogin(authTimeSeconds, nowMs) {
  const authTime = Number(authTimeSeconds);
  if (!Number.isFinite(authTime) || authTime <= 0) return false;
  return nowMs / 1000 - authTime <= RECENT_LOGIN_SECONDS;
}

/** Stores only a hash of the key; `expireAt` is for a Firestore TTL policy. */
async function consumeWindow(db, key, { limit, windowMs, nowMs }) {
  const ref = db.collection(THROTTLE_COLLECTION).doc(hashKey(key));
  return db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const data = snap.exists ? snap.data() : {};
    const decision = decideWindow({
      count: Number(data.count) || 0,
      windowStartMs: Number(data.windowStartMs),
      limit,
      windowMs,
      nowMs,
    });
    if (decision.allowed) {
      tx.set(ref, {
        count: decision.count,
        windowStartMs: decision.windowStartMs,
        expireAt: Timestamp.fromMillis(decision.windowStartMs + 2 * windowMs),
      });
    }
    return decision;
  });
}

function isUserNotFound(err) {
  return err?.code === "auth/user-not-found";
}

/**
 * Sends a branded reset link. The caller replies identically for every outcome
 * except `ip_throttled`, so the response never reveals whether an account exists.
 *
 * @param {{
 *   db: import("firebase-admin/firestore").Firestore,
 *   auth: { generatePasswordResetLink: (email: string, settings: object) => Promise<string> },
 *   deliver: (mail: { to: string, subject: string, text: string, html: string, attachments: object[] }) => Promise<unknown>,
 *   email: string,
 *   ip: string,
 *   nowMs?: number,
 * }} deps
 * @returns {Promise<"sent" | "unknown_account" | "email_throttled" | "ip_throttled" | "delivery_failed">}
 */
async function sendBrandedPasswordReset({
  db,
  auth,
  deliver,
  email,
  ip,
  nowMs = Date.now(),
}) {
  const ipWindow = await consumeWindow(db, `ip:${ip}`, {
    limit: RESET_LIMITS.ipPerHour,
    windowMs: RESET_LIMITS.windowMs,
    nowMs,
  });
  if (!ipWindow.allowed) return "ip_throttled";

  const emailWindow = await consumeWindow(db, `email:${email}`, {
    limit: RESET_LIMITS.emailPerHour,
    windowMs: RESET_LIMITS.windowMs,
    nowMs,
  });
  if (!emailWindow.allowed) return "email_throttled";

  let resetUrl;
  try {
    resetUrl = await auth.generatePasswordResetLink(email, ACTION_CODE_SETTINGS);
  } catch (err) {
    if (isUserNotFound(err)) return "unknown_account";
    throw err;
  }

  const mail = buildPasswordResetEmail({
    email,
    resetUrl,
    expiresMinutes: ACTION_LINK_MINUTES,
  });
  try {
    await deliver({
      to: email,
      subject: mail.subject,
      text: mail.text,
      html: mail.html,
      attachments: mail.attachments,
    });
  } catch (err) {
    console.error("password_reset_mail_failed", {
      emailHash: hashKey(email).slice(0, 12),
      error: err?.message || String(err),
    });
    return "delivery_failed";
  }
  return "sent";
}

/**
 * Sends the verify-and-change link to the NEW address.
 * Throws `already-exists` / `email_unchanged` style errors the callable maps to
 * HttpsError; delivery errors propagate so the signed-in user can retry.
 */
async function sendBrandedEmailChange({
  auth,
  deliver,
  currentEmail,
  newEmail,
}) {
  if (newEmail === currentEmail) {
    const err = new Error("email_unchanged");
    err.code = "email_unchanged";
    throw err;
  }
  let taken = true;
  try {
    await auth.getUserByEmail(newEmail);
  } catch (err) {
    if (isUserNotFound(err)) taken = false;
    else throw err;
  }
  if (taken) {
    const err = new Error("email_in_use");
    err.code = "email_in_use";
    throw err;
  }

  const verifyUrl = await auth.generateVerifyAndChangeEmailLink(
    currentEmail,
    newEmail,
    ACTION_CODE_SETTINGS
  );
  const mail = buildEmailChangeEmail({ currentEmail, newEmail, verifyUrl });
  await deliver({
    to: newEmail,
    subject: mail.subject,
    text: mail.text,
    html: mail.html,
    attachments: mail.attachments,
  });
}

module.exports = {
  ACTION_LINK_MINUTES,
  RECENT_LOGIN_SECONDS,
  RESET_LIMITS,
  THROTTLE_COLLECTION,
  consumeWindow,
  decideWindow,
  hashKey,
  isRecentLogin,
  normalizeEmail,
  sendBrandedEmailChange,
  sendBrandedPasswordReset,
};
