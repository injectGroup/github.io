/**
 * Pre-auth Email OTP sign-in — works even when Auth MFA factors stay enrolled.
 *
 * Why: Switching Settings to Email OTP keeps authenticator enrollment so users
 * can return without re-scanning a QR. Firebase still challenges MFA on
 * client password sign-in when factors exist; this path verifies password via
 * Identity Toolkit (MFA_PENDING counts as password-ok), emails a login code,
 * then returns a custom token after the code matches.
 */
const { HttpsError } = require("firebase-functions/v2/https");
const { getAuth } = require("firebase-admin/auth");
const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const crypto = require("crypto");

function hashOtp(code) {
  return crypto.createHash("sha256").update(String(code)).digest("hex");
}

function generateOtp() {
  return String(Math.floor(100000 + Math.random() * 900000));
}

function normalizeEmail(email) {
  return String(email || "")
    .trim()
    .toLowerCase();
}

function resolveMethod(userData = {}) {
  const stored = String(userData.signInSecurityMethod || "").trim();
  if (stored === "authenticator") return "authenticator";
  if (stored === "emailOtp") return "emailOtp";
  if (userData.emailLoginOtpEnabled === true) return "emailOtp";
  if (userData.mfaEnrolledAt) return "authenticator";
  // Required extra step — default email OTP when unset.
  return "emailOtp";
}

/**
 * Identity Toolkit accepts the password when it returns an idToken, or when
 * enrolled MFA blocks the token but proves the password (mfaPendingCredential
 * / MFA_REQUIRED). Why: with factors enrolled, REST often returns a 200-style
 * body with `mfaPendingCredential` and no `error.message` — the old MFA_REQUIRED
 * regex alone made Email OTP begin fall through to authenticator UI.
 */
function isPasswordAccepted(signBody = {}) {
  if (signBody.idToken) return true;
  if (signBody.mfaPendingCredential) return true;
  const errMsg = String(signBody?.error?.message || "");
  if (/MFA_REQUIRED|SECOND_FACTOR|mfaPending|mfa/i.test(errMsg)) return true;
  const details = signBody?.error?.details;
  if (Array.isArray(details)) {
    const blob = JSON.stringify(details);
    if (/mfaPendingCredential|MFA_REQUIRED|TotpMultiFactor/i.test(blob)) {
      return true;
    }
  }
  return false;
}

async function assertPasswordOk(apiKey, email, password) {
  if (!apiKey) {
    throw new HttpsError("failed-precondition", "Auth API key not configured");
  }
  const signIn = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${encodeURIComponent(apiKey)}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        email,
        password,
        returnSecureToken: true,
      }),
    }
  );
  const signBody = await signIn.json().catch(() => ({}));
  if (!isPasswordAccepted(signBody)) {
    console.warn("assert_password_failed", {
      status: signIn.status,
      hasIdToken: Boolean(signBody.idToken),
      hasMfaPending: Boolean(signBody.mfaPendingCredential),
      errMsg: String(signBody?.error?.message || "").slice(0, 80),
    });
    throw new HttpsError("permission-denied", "Invalid email or password");
  }
  return signBody;
}

/**
 * Verifies password, ensures Email OTP is the active method, stores + returns
 * send metadata. Caller sends the branded email.
 */
async function beginEmailLoginOtpSignIn(
  db,
  { email, password, apiKey, firstName }
) {
  const normalizedEmail = normalizeEmail(email);
  const pass = String(password || "");
  if (!normalizedEmail || pass.length < 6) {
    throw new HttpsError("invalid-argument", "Email and password required");
  }
  await assertPasswordOk(apiKey, normalizedEmail, pass);

  let authUser;
  try {
    authUser = await getAuth().getUserByEmail(normalizedEmail);
  } catch (_) {
    throw new HttpsError("permission-denied", "Invalid email or password");
  }
  const uid = authUser.uid;
  const userSnap = await db.collection("users").doc(uid).get();
  const userData = userSnap.exists ? userSnap.data() || {} : {};
  const method = resolveMethod(userData);
  if (method !== "emailOtp") {
    throw new HttpsError(
      "failed-precondition",
      "login_otp_not_enabled"
    );
  }

  const code = generateOtp();
  const expiresAt = Date.now() + 15 * 60 * 1000;
  await db.collection("emailOtps").doc(uid).set({
    hash: hashOtp(code),
    email: normalizedEmail,
    purpose: "login",
    expiresAt,
    createdAt: FieldValue.serverTimestamp(),
  });

  return {
    uid,
    email: normalizedEmail,
    code,
    firstName: String(firstName || "")
      .trim()
      .split(/\s+/)[0],
    expiresMinutes: 15,
  };
}

async function completeEmailLoginOtpSignIn(
  db,
  { email, password, code, apiKey }
) {
  const normalizedEmail = normalizeEmail(email);
  const pass = String(password || "");
  const digits = String(code || "").replace(/\D/g, "");
  const matched =
    digits.length === 6 ? digits : (String(code || "").match(/\d{6}/) || [])[0];
  const otp = matched || "";
  if (!normalizedEmail || pass.length < 6 || !/^\d{6}$/.test(otp)) {
    throw new HttpsError(
      "invalid-argument",
      "Email, password, and 6-digit code required"
    );
  }
  await assertPasswordOk(apiKey, normalizedEmail, pass);

  let authUser;
  try {
    authUser = await getAuth().getUserByEmail(normalizedEmail);
  } catch (_) {
    throw new HttpsError("permission-denied", "Invalid email or password");
  }
  const uid = authUser.uid;
  const userSnap = await db.collection("users").doc(uid).get();
  const userData = userSnap.exists ? userSnap.data() || {} : {};
  if (resolveMethod(userData) !== "emailOtp") {
    throw new HttpsError("failed-precondition", "login_otp_not_enabled");
  }

  const snap = await db.collection("emailOtps").doc(uid).get();
  if (!snap.exists) {
    throw new HttpsError("permission-denied", "Invalid or expired code");
  }
  const data = snap.data() || {};
  if (data.purpose !== "login") {
    throw new HttpsError("permission-denied", "Invalid or expired code");
  }
  if (data.expiresAt < Date.now()) {
    throw new HttpsError("permission-denied", "Invalid or expired code");
  }
  if (data.hash !== hashOtp(otp)) {
    throw new HttpsError("permission-denied", "Invalid or expired code");
  }

  // Why: mint the custom token BEFORE deleting the OTP. createCustomToken
  // needs iam.serviceAccounts.signBlob — a failure used to burn a valid code.
  let customToken;
  try {
    customToken = await getAuth().createCustomToken(uid, {
      emailLoginOtp: true,
    });
  } catch (err) {
    console.error(
      "complete_email_login_otp_custom_token_failed",
      err?.message || String(err)
    );
    throw new HttpsError(
      "internal",
      "Could not finish email sign-in. Try again in a moment."
    );
  }

  await db.collection("emailOtps").doc(uid).delete();

  const roles = Array.isArray(userData.roles) ? userData.roles : [];
  const isStaff = roles.includes("staff") || roles.includes("superAdmin");
  if (isStaff) {
    const okUntil = Timestamp.fromMillis(Date.now() + 12 * 60 * 60 * 1000);
    await db.collection("users").doc(uid).set(
      {
        staffSecondStepOkUntil: okUntil,
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  }

  return { ok: true, customToken, uid };
}

module.exports = {
  isPasswordAccepted,
  beginEmailLoginOtpSignIn,
  completeEmailLoginOtpSignIn,
  resolveMethod,
  hashOtp,
  generateOtp,
};
