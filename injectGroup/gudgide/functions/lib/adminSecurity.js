/**
 * Staff Admin device sessions + nicknamed security factors.
 * Why: Functions-owned so clients cannot forge trusted devices.
 */

const { FieldValue, Timestamp } = require("firebase-admin/firestore");
const { HttpsError } = require("firebase-functions/v2/https");
const { getAuth } = require("firebase-admin/auth");
const crypto = require("crypto");
const { backupSummary } = require("./mfaBackupCodes");

const SUPER_ADMIN_MAX = 1;
const STAFF_MAX = 2;

function loadRoles(data) {
  return Array.isArray(data?.roles) ? data.roles.map(String) : [];
}

function isSuper(roles) {
  return roles.includes("superAdmin");
}

function maxDevices(roles) {
  return isSuper(roles) ? SUPER_ADMIN_MAX : STAFF_MAX;
}

function sanitizeNickname(raw) {
  const n = String(raw || "")
    .trim()
    .replace(/\s+/g, " ")
    .slice(0, 48);
  if (n.length < 2) {
    throw new HttpsError(
      "invalid-argument",
      "Give this a nickname (at least 2 characters)"
    );
  }
  return n;
}

function deviceRef(db, uid, deviceId) {
  return db.collection("users").doc(uid).collection("adminDevices").doc(deviceId);
}

function sessionRef(db, uid, sessionId) {
  return db
    .collection("users")
    .doc(uid)
    .collection("adminSessions")
    .doc(sessionId);
}

function factorMetaRef(db, uid, factorKey) {
  return db
    .collection("users")
    .doc(uid)
    .collection("adminFactorMeta")
    .doc(factorKey);
}

async function listActiveDevices(db, uid) {
  const all = await db
    .collection("users")
    .doc(uid)
    .collection("adminDevices")
    .limit(40)
    .get();
  return all.docs
    .map((d) => ({ id: d.id, ...d.data() }))
    .filter((d) => !d.revokedAt);
}

async function listActiveSessions(db, uid) {
  const all = await db
    .collection("users")
    .doc(uid)
    .collection("adminSessions")
    .limit(40)
    .get();
  return all.docs
    .map((d) => ({ id: d.id, ...d.data() }))
    .filter((s) => !s.revokedAt);
}

async function getAdminSecurityState(db, uid) {
  const userSnap = await db.collection("users").doc(uid).get();
  const user = userSnap.data() || {};
  const roles = loadRoles(user);
  const authUser = await getAuth().getUser(uid);
  const enrolled = authUser.multiFactor?.enrolledFactors || [];

  const metaSnap = await db
    .collection("users")
    .doc(uid)
    .collection("adminFactorMeta")
    .get();
  const metaById = {};
  for (const d of metaSnap.docs) metaById[d.id] = d.data();

  const factors = enrolled.map((f) => {
    const key = String(f.uid || f.factorId || "");
    const meta = metaById[key] || {};
    return {
      uid: key,
      factorId: f.factorId || "totp",
      displayName: f.displayName || meta.nickname || "Authenticator",
      nickname: meta.nickname || f.displayName || null,
      kind: meta.kind || (f.factorId === "phone" ? "phone" : "totp"),
      enrolledAt: f.enrollmentTime || meta.enrolledAt || null,
      deviceLabel: meta.deviceLabel || null,
      lastUsedAt: meta.lastUsedAt || null,
    };
  });

  // Passkey preferences stored on user doc (WebAuthn preference, not Auth MFA).
  const passkeyPref = user.adminPasskeyPreference || null;
  const passkeys = [];
  if (passkeyPref?.credentialId) {
    const pkMeta = metaById[`passkey:${passkeyPref.credentialId}`] || {};
    passkeys.push({
      credentialId: passkeyPref.credentialId,
      nickname: pkMeta.nickname || passkeyPref.nickname || "Passkey",
      platform: passkeyPref.platform || pkMeta.platform || "web",
      enrolledAt: passkeyPref.updatedAt || pkMeta.enrolledAt || null,
      lastUsedAt: pkMeta.lastUsedAt || null,
      deviceLabel: pkMeta.deviceLabel || null,
    });
  }
  // Extra named passkeys from meta
  for (const [id, meta] of Object.entries(metaById)) {
    if (!id.startsWith("passkey:")) continue;
    const cid = id.slice("passkey:".length);
    if (passkeys.some((p) => p.credentialId === cid)) continue;
    passkeys.push({
      credentialId: cid,
      nickname: meta.nickname || "Passkey",
      platform: meta.platform || "web",
      enrolledAt: meta.enrolledAt || null,
      lastUsedAt: meta.lastUsedAt || null,
      deviceLabel: meta.deviceLabel || null,
    });
  }

  const devices = await listActiveDevices(db, uid);
  const sessions = await listActiveSessions(db, uid);
  const pending = await db
    .collection("users")
    .doc(uid)
    .collection("adminSessionApprovals")
    .where("status", "==", "pending")
    .limit(10)
    .get()
    .catch(() => ({ docs: [] }));

  const backup = backupSummary(user.mfaBackupCodes || {});

  return {
    ok: true,
    policy: {
      isSuperAdmin: isSuper(roles),
      maxDevices: maxDevices(roles),
      label: isSuper(roles)
        ? "Super admin: 1 Admin device at a time"
        : "Staff: up to 2 Admin devices",
    },
    mfaFactorCount: enrolled.length,
    backupCodesRemaining: backup.remaining,
    backupCodesTotal: backup.total,
    backupCodesIssuedAt: backup.issuedAt || null,
    factors,
    passkeys,
    devices: devices.map(serializeDevice),
    sessions: sessions.map(serializeSession),
    pendingApprovals: pending.docs.map((d) => ({
      id: d.id,
      ...serializeApproval(d.data()),
    })),
  };
}

function serializeDevice(d) {
  return {
    id: d.id,
    nickname: d.nickname || "Device",
    platform: d.platform || "unknown",
    userAgent: d.userAgent || null,
    trusted: d.trusted !== false,
    createdAt: ts(d.createdAt),
    lastSeenAt: ts(d.lastSeenAt),
    kind: d.kind || "session",
  };
}

function serializeSession(s) {
  return {
    id: s.id,
    deviceId: s.deviceId || null,
    createdAt: ts(s.createdAt),
    lastSeenAt: ts(s.lastSeenAt),
    userAgent: s.userAgent || null,
  };
}

function serializeApproval(a) {
  return {
    status: a.status || "pending",
    deviceId: a.deviceId || null,
    nickname: a.nickname || null,
    platform: a.platform || null,
    createdAt: ts(a.createdAt),
    reason: a.reason || null,
  };
}

function ts(v) {
  if (!v) return null;
  if (typeof v.toDate === "function") return v.toDate().toISOString();
  if (v instanceof Date) return v.toISOString();
  return null;
}

/**
 * Register / touch this device session. Enforces role device caps.
 */
async function touchAdminSession(db, uid, data = {}) {
  const userSnap = await db.collection("users").doc(uid).get();
  const roles = loadRoles(userSnap.data());
  if (!roles.includes("staff") && !roles.includes("superAdmin")) {
    throw new HttpsError("permission-denied", "Staff only");
  }

  const deviceId = String(data.deviceId || "").trim().slice(0, 64);
  if (!/^[a-zA-Z0-9_-]{8,64}$/.test(deviceId)) {
    throw new HttpsError("invalid-argument", "deviceId required");
  }
  const nickname = data.nickname ? sanitizeNickname(data.nickname) : null;
  const platform = String(data.platform || "web").slice(0, 32);
  const userAgent = String(data.userAgent || "").slice(0, 240);
  const sessionId = crypto
    .createHash("sha256")
    .update(`${uid}:${deviceId}`)
    .digest("hex")
    .slice(0, 32);

  const devices = await listActiveDevices(db, uid);
  const existing = devices.find((d) => d.id === deviceId);
  const cap = maxDevices(roles);
  const superMode = isSuper(roles);

  if (!existing) {
    if (devices.length >= cap) {
      if (superMode) {
        // Why: single-device policy — revoke all other trusted devices + sessions.
        for (const d of devices) {
          await deviceRef(db, uid, d.id).set(
            { revokedAt: FieldValue.serverTimestamp(), trusted: false },
            { merge: true }
          );
        }
        const sessions = await listActiveSessions(db, uid);
        for (const s of sessions) {
          await sessionRef(db, uid, s.id).set(
            { revokedAt: FieldValue.serverTimestamp() },
            { merge: true }
          );
        }
      } else {
        // Staff: require approval from a trusted device.
        if (!nickname) {
          throw new HttpsError(
            "failed-precondition",
            "DEVICE_LIMIT: nickname a new device, then approve from a trusted device"
          );
        }
        const approvalId = crypto.randomUUID();
        await db
          .collection("users")
          .doc(uid)
          .collection("adminSessionApprovals")
          .doc(approvalId)
          .set({
            status: "pending",
            deviceId,
            nickname,
            platform,
            userAgent,
            reason: data.reason || "device_limit",
            createdAt: FieldValue.serverTimestamp(),
          });
        return {
          ok: false,
          needsApproval: true,
          approvalId,
          message:
            "This account already has 2 Admin devices. Approve from a trusted device.",
        };
      }
    }
    if (!nickname) {
      throw new HttpsError(
        "invalid-argument",
        "Nickname this device the first time you use Admin here"
      );
    }
    await deviceRef(db, uid, deviceId).set(
      {
        nickname,
        platform,
        userAgent,
        trusted: true,
        kind: "session",
        createdAt: FieldValue.serverTimestamp(),
        lastSeenAt: FieldValue.serverTimestamp(),
        revokedAt: null,
      },
      { merge: true }
    );
  } else {
    await deviceRef(db, uid, deviceId).set(
      {
        lastSeenAt: FieldValue.serverTimestamp(),
        userAgent: userAgent || existing.userAgent || null,
        ...(nickname ? { nickname } : {}),
        revokedAt: null,
        trusted: true,
      },
      { merge: true }
    );
  }

  await sessionRef(db, uid, sessionId).set(
    {
      deviceId,
      userAgent,
      createdAt: FieldValue.serverTimestamp(),
      lastSeenAt: FieldValue.serverTimestamp(),
      revokedAt: null,
    },
    { merge: true }
  );

  return {
    ok: true,
    deviceId,
    sessionId,
    replacedOthers: superMode && !existing && devices.length >= cap,
  };
}

async function renameAdminFactor(db, uid, data = {}) {
  const nickname = sanitizeNickname(data.nickname);
  const factorKey = String(data.factorKey || "").trim().slice(0, 128);
  if (!factorKey) throw new HttpsError("invalid-argument", "factorKey required");
  const kind = String(data.kind || "totp").slice(0, 32);
  const deviceLabel = data.deviceLabel
    ? String(data.deviceLabel).trim().slice(0, 64)
    : null;
  await factorMetaRef(db, uid, factorKey).set(
    {
      nickname,
      kind,
      deviceLabel,
      updatedAt: FieldValue.serverTimestamp(),
      enrolledAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true };
}

async function renameAdminDevice(db, uid, data = {}) {
  const deviceId = String(data.deviceId || "").trim();
  const nickname = sanitizeNickname(data.nickname);
  const ref = deviceRef(db, uid, deviceId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Device not found");
  await ref.set({ nickname, updatedAt: FieldValue.serverTimestamp() }, { merge: true });
  return { ok: true };
}

async function revokeAdminDevice(db, uid, data = {}) {
  const deviceId = String(data.deviceId || "").trim();
  if (!deviceId) throw new HttpsError("invalid-argument", "deviceId required");
  await deviceRef(db, uid, deviceId).set(
    {
      revokedAt: FieldValue.serverTimestamp(),
      trusted: false,
    },
    { merge: true }
  );
  const sessions = await listActiveSessions(db, uid);
  for (const s of sessions.filter((x) => x.deviceId === deviceId)) {
    await sessionRef(db, uid, s.id).set(
      { revokedAt: FieldValue.serverTimestamp() },
      { merge: true }
    );
  }
  return { ok: true };
}

async function approveAdminSession(db, uid, data = {}) {
  const approvalId = String(data.approvalId || "").trim();
  const approve = data.approve !== false;
  const ref = db
    .collection("users")
    .doc(uid)
    .collection("adminSessionApprovals")
    .doc(approvalId);
  const snap = await ref.get();
  if (!snap.exists) throw new HttpsError("not-found", "Approval not found");
  const row = snap.data() || {};
  if (row.status !== "pending") {
    throw new HttpsError("failed-precondition", "Already resolved");
  }
  if (!approve) {
    await ref.set(
      {
        status: "denied",
        resolvedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
    return { ok: true, status: "denied" };
  }

  const devices = await listActiveDevices(db, uid);
  // Free a slot: revoke oldest by lastSeenAt
  if (devices.length >= STAFF_MAX) {
    const sorted = [...devices].sort((a, b) => {
      const am = a.lastSeenAt?.toMillis?.() || 0;
      const bm = b.lastSeenAt?.toMillis?.() || 0;
      return am - bm;
    });
    await revokeAdminDevice(db, uid, { deviceId: sorted[0].id });
  }

  await deviceRef(db, uid, row.deviceId).set(
    {
      nickname: row.nickname || "Approved device",
      platform: row.platform || "web",
      userAgent: row.userAgent || null,
      trusted: true,
      kind: "session",
      createdAt: FieldValue.serverTimestamp(),
      lastSeenAt: FieldValue.serverTimestamp(),
      revokedAt: null,
    },
    { merge: true }
  );
  await ref.set(
    {
      status: "approved",
      resolvedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true, status: "approved", deviceId: row.deviceId };
}

async function recordPasskeyPreference(db, uid, data = {}) {
  const credentialId = String(data.credentialId || "").trim();
  if (!credentialId || credentialId.length > 512) {
    throw new HttpsError("invalid-argument", "credentialId required");
  }
  const nickname = sanitizeNickname(data.nickname || "Passkey");
  const platform = String(data.platform || "web").slice(0, 32);
  const deviceLabel = data.deviceLabel
    ? String(data.deviceLabel).trim().slice(0, 64)
    : null;
  await db
    .collection("users")
    .doc(uid)
    .set(
      {
        adminPasskeyPreference: {
          credentialId,
          platform,
          nickname,
          updatedAt: FieldValue.serverTimestamp(),
        },
        updatedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );
  await factorMetaRef(db, uid, `passkey:${credentialId}`).set(
    {
      nickname,
      kind: "passkey",
      platform,
      deviceLabel,
      enrolledAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );
  return { ok: true };
}

module.exports = {
  getAdminSecurityState,
  touchAdminSession,
  renameAdminFactor,
  renameAdminDevice,
  revokeAdminDevice,
  approveAdminSession,
  recordPasskeyPreference,
  SUPER_ADMIN_MAX,
  STAFF_MAX,
  maxDevices,
};
