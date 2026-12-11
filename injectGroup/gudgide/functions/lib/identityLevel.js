/**
 * Server-owned identity readiness (0–100).
 *
 * Why: clients used to write `users/{uid}.identityLevel` directly, so a
 * modified app could forge 100 and unlock Community Lounge. Keep this formula
 * in step with `UserProfile.computeIdentityLevel` in
 * `lib/core/user_profile.dart`.
 */
const { FieldValue } = require("firebase-admin/firestore");

const ACCOUNT_READY = 80;
const COMMUNITY_READY = 100;

function str(value) {
  return String(value ?? "").trim();
}

/** Mirrors PhoneDialCode.detect — UK (+44 / 0044) vs Nigeria (+234 / 00234). */
function detectDial(raw) {
  const digits = String(raw || "").replace(/[^\d+]/g, "");
  if (digits.startsWith("+44") || digits.startsWith("0044")) return "uk";
  if (digits.startsWith("+234") || digits.startsWith("00234")) return "nigeria";
  return null;
}

function resolvedPhoneUk(data) {
  const phoneUk = str(data.phoneUk);
  if (phoneUk) return phoneUk;
  const legacy = str(data.phone);
  if (detectDial(legacy) === "uk") return legacy;
  return "";
}

function resolvedPhoneNg(data) {
  const phoneNg = str(data.phoneNg);
  if (phoneNg) return phoneNg;
  const legacy = str(data.phone);
  if (detectDial(legacy) === "nigeria") return legacy;
  return "";
}

function resolvedUkAddress(data) {
  const uk = str(data.ukFullAddress);
  if (uk) return uk;
  return str(data.addressCountry) === "uk" ? str(data.fullAddress) : "";
}

function resolvedNgAddress(data) {
  const ng = str(data.ngFullAddress);
  if (ng) return ng;
  return str(data.addressCountry) === "nigeria" ? str(data.fullAddress) : "";
}

function ukIdentityDocsOnly(data) {
  return Boolean(
    str(data.ukIdType) && str(data.ukIdNumber) && str(data.ukIdImageUrl),
  );
}

function ngIdentityDocsOnly(data) {
  const hasNin = Boolean(str(data.nin) && str(data.ninImageUrl));
  const hasPassport = Boolean(
    str(data.passportNumber) && str(data.passportImageUrl),
  );
  return hasNin || hasPassport;
}

function ukIdentityComplete(data) {
  return (
    ukIdentityDocsOnly(data) &&
    Boolean(resolvedPhoneUk(data)) &&
    Boolean(resolvedUkAddress(data))
  );
}

function ngIdentityComplete(data) {
  return (
    ngIdentityDocsOnly(data) &&
    Boolean(resolvedPhoneNg(data)) &&
    Boolean(resolvedNgAddress(data))
  );
}

function primaryCorridor(data) {
  return str(data.corridor) === "uk" ? "uk" : "nigeria";
}

function contactCompleteFor(data, corridor) {
  // Why: Dart uses raw country fields here (not resolved*), matching
  // phoneForCorridor / addressForCorridor.
  if (corridor === "uk") {
    return Boolean(str(data.phoneUk) && str(data.ukFullAddress));
  }
  return Boolean(str(data.phoneNg) && str(data.ngFullAddress));
}

function hasContact(data) {
  return Boolean(str(data.phone) && str(data.fullAddress));
}

function primaryIdentityComplete(data, corridor) {
  return corridor === "uk"
    ? ukIdentityComplete(data)
    : ngIdentityComplete(data);
}

function secondaryIdentityComplete(data, primary) {
  return primary === "uk"
    ? ngIdentityDocsOnly(data)
    : ukIdentityDocsOnly(data);
}

/**
 * @param {Record<string, unknown>} data users/{uid} fields
 * @param {{ uid?: string|null, emailVerified?: boolean|null }} [opts]
 * @returns {number} 0–100
 */
function computeIdentityLevel(data, opts = {}) {
  const d = data || {};
  const uid = opts.uid != null ? opts.uid : d.uid;
  const emailVerified =
    opts.emailVerified != null
      ? opts.emailVerified === true
      : d.emailVerified === true;
  const corridor = primaryCorridor(d);

  let level = 0;
  if (str(d.fullLegalName)) level = 20;
  if (str(d.email) && uid) level = 40;
  if (emailVerified) level = 60;
  if (contactCompleteFor(d, corridor) || hasContact(d)) level = 80;
  if (!primaryIdentityComplete(d, corridor)) return level;
  if (d.secondaryResidenceRequired === true && !secondaryIdentityComplete(d, corridor)) {
    return 90;
  }
  return 100;
}

/**
 * Writes the recomputed level when it differs. Admin SDK only.
 * @returns {Promise<{ identityLevel: number, previous: number, wrote: boolean }>}
 */
async function syncIdentityLevelForUid(db, uid, { authEmailVerified } = {}) {
  const ref = db.collection("users").doc(uid);
  const snap = await ref.get();
  const data = snap.exists ? snap.data() || {} : {};
  const previous = Number(data.identityLevel);
  const prev = Number.isFinite(previous) ? previous : 0;
  const identityLevel = computeIdentityLevel(data, {
    uid,
    emailVerified:
      authEmailVerified != null ? authEmailVerified : data.emailVerified,
  });
  if (identityLevel === prev) {
    return { identityLevel, previous: prev, wrote: false };
  }
  await ref.set(
    {
      identityLevel,
      identityLevelSource: "server",
      identityLevelSyncedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );
  return { identityLevel, previous: prev, wrote: true };
}

module.exports = {
  ACCOUNT_READY,
  COMMUNITY_READY,
  computeIdentityLevel,
  syncIdentityLevelForUid,
  // Exported for tests
  detectDial,
  ukIdentityDocsOnly,
  ngIdentityDocsOnly,
};
