/**
 * Staff MFA backup recovery codes.
 * Why: Identity Platform TOTP has no built-in backup codes; without them a lost
 * authenticator locks staff out until Console break-glass.
 *
 * Plaintext codes are returned once (and optionally emailed). Only SHA-256
 * hashes (per-code salt) are stored under users/{uid}.mfaBackupCodes.
 */

const crypto = require("crypto");
const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const { HttpsError } = require("firebase-functions/v2/https");
const { getAuth } = require("firebase-admin/auth");

const CODE_COUNT = 8;
const CODE_BYTES = 4; // 8 hex chars → xxxx-xxxx
const THROTTLE_COLLECTION = "mfaBackupRedeemThrottle";
const MAX_REDEEM_PER_HOUR = 8;

function loadRoles(data) {
  return Array.isArray(data?.roles) ? data.roles.map(String) : [];
}

function assertStaffRoles(roles) {
  if (!roles.includes("superAdmin") && !roles.includes("staff")) {
    throw new HttpsError("permission-denied", "Staff only");
  }
}

function normalizeCode(raw) {
  return String(raw || "")
    .toUpperCase()
    .replace(/[^A-Z0-9]/g, "");
}

function formatCode(compact) {
  const c = normalizeCode(compact);
  if (c.length !== 8) return c;
  return `${c.slice(0, 4)}-${c.slice(4)}`;
}

function hashCode(uid, salt, code) {
  return crypto
    .createHash("sha256")
    .update(`${uid}:${salt}:${normalizeCode(code)}`)
    .digest("hex");
}

function mintPlainCodes() {
  const codes = [];
  for (let i = 0; i < CODE_COUNT; i += 1) {
    const compact = crypto.randomBytes(CODE_BYTES).toString("hex").toUpperCase();
    codes.push(formatCode(compact));
  }
  return codes;
}

function backupSummary(doc) {
  const codes = Array.isArray(doc?.codes) ? doc.codes : [];
  const remaining = codes.filter((c) => !c.usedAt).length;
  return {
    remaining,
    total: codes.length,
    issuedAt: doc?.issuedAt || null,
    lastRedeemedAt: doc?.lastRedeemedAt || null,
  };
}

async function requireEnrolledMfa(uid) {
  const authUser = await getAuth().getUser(uid);
  const factors = authUser.multiFactor?.enrolledFactors || [];
  if (factors.length === 0) {
    throw new HttpsError(
      "failed-precondition",
      "Enroll authenticator (TOTP) before creating backup codes"
    );
  }
  return authUser;
}

/**
 * Issue a fresh set of backup codes (invalidates any previous unused codes).
 * @returns {{ codes: string[], emailed: boolean, remaining: number }}
 */
async function issueBackupCodes(db, uid, { sendMailFn } = {}) {
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  const user = snap.data() || {};
  assertStaffRoles(loadRoles(user));
  const authUser = await requireEnrolledMfa(uid);

  const plain = mintPlainCodes();
  const stored = plain.map((code) => {
    const salt = crypto.randomBytes(16).toString("hex");
    return {
      salt,
      hash: hashCode(uid, salt, code),
      usedAt: null,
    };
  });

  await userRef.set(
    {
      mfaBackupCodes: {
        codes: stored,
        issuedAt: FieldValue.serverTimestamp(),
        lastRedeemedAt: null,
        version: 1,
      },
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  let emailed = false;
  const email = String(authUser.email || user.email || "")
    .trim()
    .toLowerCase();
  if (typeof sendMailFn === "function" && email) {
    try {
      emailed = Boolean(await sendMailFn({ email, codes: plain }));
    } catch (e) {
      console.warn("mfa_backup_codes_email_failed", {
        uid,
        message: e?.message || String(e),
      });
    }
  }

  return {
    codes: plain,
    emailed,
    remaining: plain.length,
  };
}

async function throttleRedeem(db, key) {
  const id = crypto.createHash("sha256").update(String(key)).digest("hex").slice(0, 32);
  const ref = db.collection(THROTTLE_COLLECTION).doc(id);
  const now = Date.now();
  const windowMs = 60 * 60 * 1000;
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    const data = snap.data() || {};
    const start = Number(data.windowStartMs || 0);
    const count = Number(data.count || 0);
    const inWindow = start > 0 && now - start < windowMs;
    const nextCount = inWindow ? count + 1 : 1;
    const nextStart = inWindow ? start : now;
    if (nextCount > MAX_REDEEM_PER_HOUR) {
      throw new HttpsError(
        "resource-exhausted",
        "Too many backup-code attempts — try again later"
      );
    }
    tx.set(
      ref,
      {
        count: nextCount,
        windowStartMs: nextStart,
        expireAt: Timestamp.fromMillis(nextStart + 2 * windowMs),
      },
      { merge: true }
    );
  });
}

/**
 * Redeem one backup code when authenticator is unavailable.
 * Verifies password via Identity Toolkit (MFA_REQUIRED proves password OK),
 * consumes the code, returns a custom token (custom tokens skip MFA challenge).
 */
async function redeemBackupCode(
  db,
  {
    email,
    password,
    code,
    apiKey,
    clientKey,
  }
) {
  const normalizedEmail = String(email || "")
    .trim()
    .toLowerCase();
  const pass = String(password || "");
  const compact = normalizeCode(code);
  if (!normalizedEmail || pass.length < 6 || compact.length !== 8) {
    throw new HttpsError("invalid-argument", "Email, password, and backup code required");
  }
  if (!apiKey) {
    throw new HttpsError("failed-precondition", "Auth API key not configured");
  }

  await throttleRedeem(db, `email:${normalizedEmail}`);
  if (clientKey) await throttleRedeem(db, `ip:${clientKey}`);

  // Why: signInWithPassword returning MFA_PENDING / MFA_REQUIRED means the
  // password is correct even though Auth will not issue an ID token yet.
  const signIn = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=${encodeURIComponent(apiKey)}`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        email: normalizedEmail,
        password: pass,
        returnSecureToken: true,
      }),
    }
  );
  const signBody = await signIn.json().catch(() => ({}));
  // Why: mirror emailLoginOtpSignIn — MFA-enrolled password OK often returns
  // mfaPendingCredential without an MFA_REQUIRED error string.
  const errMsg = String(signBody?.error?.message || "");
  const detailsBlob = Array.isArray(signBody?.error?.details)
    ? JSON.stringify(signBody.error.details)
    : "";
  const passwordOk =
    Boolean(signBody.idToken) ||
    Boolean(signBody.mfaPendingCredential) ||
    /MFA_REQUIRED|SECOND_FACTOR|mfaPending|mfa/i.test(errMsg) ||
    /mfaPendingCredential|MFA_REQUIRED|TotpMultiFactor/i.test(detailsBlob);
  if (!passwordOk) {
    console.warn("mfa_backup_assert_password_failed", {
      status: signIn.status,
      hasIdToken: Boolean(signBody.idToken),
      hasMfaPending: Boolean(signBody.mfaPendingCredential),
      errMsg: errMsg.slice(0, 80),
    });
    throw new HttpsError("permission-denied", "Invalid email or password");
  }

  let authUser;
  try {
    authUser = await getAuth().getUserByEmail(normalizedEmail);
  } catch (_) {
    throw new HttpsError("permission-denied", "Invalid email or password");
  }
  const uid = authUser.uid;
  const userRef = db.collection("users").doc(uid);
  const userSnap = await userRef.get();
  const user = userSnap.data() || {};
  assertStaffRoles(loadRoles(user));

  const pack = user.mfaBackupCodes || {};
  const codes = Array.isArray(pack.codes) ? pack.codes : [];
  if (codes.length === 0) {
    throw new HttpsError(
      "failed-precondition",
      "No backup codes on this account — generate them in Staff settings → Security"
    );
  }

  let matchIndex = -1;
  for (let i = 0; i < codes.length; i += 1) {
    const row = codes[i];
    if (!row || row.usedAt) continue;
    if (row.hash === hashCode(uid, row.salt, compact)) {
      matchIndex = i;
      break;
    }
  }
  if (matchIndex < 0) {
    throw new HttpsError("permission-denied", "Invalid or already-used backup code");
  }

  const next = codes.map((row, i) =>
    i === matchIndex
      ? { ...row, usedAt: new Date().toISOString() }
      : row
  );
  await userRef.set(
    {
      mfaBackupCodes: {
        ...pack,
        codes: next,
        lastRedeemedAt: FieldValue.serverTimestamp(),
      },
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  const customToken = await getAuth().createCustomToken(uid, {
    mfaBackupRedeem: true,
  });
  const remaining = next.filter((c) => !c.usedAt).length;
  return {
    ok: true,
    customToken,
    remaining,
  };
}

module.exports = {
  CODE_COUNT,
  normalizeCode,
  formatCode,
  hashCode,
  mintPlainCodes,
  backupSummary,
  issueBackupCodes,
  redeemBackupCode,
};
