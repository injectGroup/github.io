/**
 * Profile edits made by the setup assistant (docs/design/profile-data-policy.md).
 *
 * Why: Cloud Functions use the Admin SDK, which bypasses firestore.rules, so the
 * lock / once-only / 30-day cooldown table is re-implemented here. Keep it in
 * step with lib/core/profile_change_policy.dart, lib/core/input_validators.dart
 * and the protectedProfileFieldsOk() rules. The pure planners below decide;
 * applyProfileEdit() is the only part that touches Firestore.
 */
const { FieldValue } = require("firebase-admin/firestore");

const COOLDOWN_DAYS = 30;
const COOLDOWN_MS = COOLDOWN_DAYS * 24 * 60 * 60 * 1000;

const PATHWAYS = Object.freeze([
  "students",
  "workers",
  "asylum",
  "family",
  "visitors",
  "temporaryReligious",
  "innovator",
  "ancestryYms",
  "britishCitizen",
  "other",
]);

const PERSON_NAME = /^\p{L}[\p{L}\p{M}'’.\- ]*$/u;
const UK_POSTCODE = /^[A-Z]{1,2}\d[A-Z\d]?\s?\d[A-Z]{2}$/i;
const NG_POSTAL = /^\d{6}$/;
const NG_PASSPORT = /^[A-Z]\d{8}$/;
const UK_PASSPORT = /^\d{9}$/;
const UK_LICENCE = /^[A-Z9]{5}\d{6}[A-Z9]{2}\d[A-Z]{2}$/;
const HOUSE_NUMBER = /^[A-Za-z0-9][A-Za-z0-9\-/ ]{0,9}$/;
const ADDRESS_TEXT = /^[\p{L}\p{N}][\p{L}\p{M}\p{N}'’.,\-/& ]*$/u;
const PLACE_NAME = /^\p{L}[\p{L}\p{M}'’.\- ]*$/u;

const DIAL = Object.freeze({
  uk: { code: "+44", trunk: "0044" },
  nigeria: { code: "+234", trunk: "00234" },
});

/** change rules: how a confirmed value may change afterwards. */
const RULE = Object.freeze({
  locked: "lockedAfterConfirm",
  onceOnly: "onceOnly",
  cooldown: "cooldown",
  free: "free",
});

/**
 * Fields the setup assistant may change. `meta` is the fieldMeta key (equals
 * the Firestore field it guards). Everything not listed here is refused.
 */
const FIELD_SPECS = Object.freeze({
  fullLegalName: { rule: RULE.onceOnly, meta: "fullLegalName", stored: "fullLegalName" },
  phoneUk: { rule: RULE.cooldown, meta: "phoneUk", stored: "phoneUk" },
  phoneNg: { rule: RULE.cooldown, meta: "phoneNg", stored: "phoneNg" },
  addressUk: { rule: RULE.cooldown, meta: "ukFullAddress", stored: "ukFullAddress" },
  addressNg: { rule: RULE.cooldown, meta: "ngFullAddress", stored: "ngFullAddress" },
  ukIdType: { rule: RULE.locked, meta: "ukIdNumber", stored: "ukIdType", typeOnly: true },
  ukIdNumber: { rule: RULE.locked, meta: "ukIdNumber", stored: "ukIdNumber" },
  nin: { rule: RULE.locked, meta: "nin", stored: "nin" },
  passportNumber: { rule: RULE.locked, meta: "passportNumber", stored: "passportNumber" },
  secondaryResidenceRequired: { rule: RULE.free, stored: "secondaryResidenceRequired" },
  notificationsEnabled: { rule: RULE.free, stored: "notificationsEnabled" },
  preferredCompanion: { rule: RULE.free, stored: "preferredCompanion" },
  corridor: { rule: RULE.free, stored: "corridor" },
  pathway: { rule: RULE.free, stored: "pathway" },
});

const EDITABLE_FIELDS = Object.freeze(Object.keys(FIELD_SPECS));

function str(value) {
  return String(value ?? "").trim();
}

function toDate(value) {
  if (!value) return null;
  if (value instanceof Date) return value;
  if (typeof value.toDate === "function") return value.toDate();
  return null;
}

/** National digits only: strips +CC / 00CC, spaces and one leading trunk 0. */
function nationalNumber(raw, dialKey) {
  let value = str(raw).replace(/[\s\-().]/g, "");
  if (!value) return "";
  const dial = DIAL[dialKey];
  if (value.startsWith(dial.code)) {
    value = value.slice(dial.code.length);
  } else if (value.startsWith(dial.trunk)) {
    value = value.slice(dial.trunk.length);
  } else if (value.startsWith("+")) {
    const match = /^\+\d{1,3}/.exec(value);
    if (match) value = value.slice(match[0].length);
  }
  if (value.startsWith("0")) value = value.slice(1);
  return value.replace(/\D/g, "");
}

function detectDial(raw) {
  const digits = str(raw).replace(/[^\d+]/g, "");
  if (digits.startsWith("+44") || digits.startsWith("0044")) return "uk";
  if (digits.startsWith("+234") || digits.startsWith("00234")) return "nigeria";
  return null;
}

function bad(error, reason) {
  return { ok: false, error, reason };
}

function validatePhone(raw, dialKey) {
  const national = nationalNumber(raw, dialKey);
  if (!national) return bad("invalid_value", "Enter the phone number.");
  if (national.length !== 10) {
    return bad(
      "invalid_value",
      `Phone numbers need 10 digits after the country code (got ${national.length}).`
    );
  }
  const prefixOk =
    dialKey === "uk" ? national.startsWith("7") : /^[789]/.test(national);
  if (!prefixOk) {
    return bad(
      "invalid_value",
      dialKey === "uk"
        ? "UK mobile numbers start with 7."
        : "Nigerian mobile numbers start with 7, 8 or 9."
    );
  }
  return { ok: true, value: `${DIAL[dialKey].code}${national}` };
}

function validateFullLegalName(raw) {
  const value = str(raw).replace(/\s+/g, " ");
  if (!value) return bad("invalid_value", "Enter your full legal name.");
  if (value.length > 80) return bad("invalid_value", "That name is too long.");
  if (!PERSON_NAME.test(value)) {
    return bad("invalid_value", "Use letters only (hyphens and apostrophes are fine).");
  }
  if (!value.includes(" ")) {
    return bad("invalid_value", "Enter both first and last name.");
  }
  return { ok: true, value };
}

function validateNin(raw) {
  const value = str(raw).replace(/\s/g, "");
  if (!/^\d+$/.test(value)) return bad("invalid_value", "A NIN only contains digits.");
  if (value.length !== 11) {
    return bad("invalid_value", `A NIN is 11 digits (got ${value.length}).`);
  }
  return { ok: true, value };
}

function validateNgPassport(raw) {
  const value = str(raw).replace(/\s/g, "").toUpperCase();
  if (!NG_PASSPORT.test(value)) {
    return bad(
      "invalid_value",
      "Nigerian passport numbers are one letter followed by 8 digits."
    );
  }
  return { ok: true, value };
}

function validateUkIdType(raw) {
  const value = str(raw);
  if (value !== "passport" && value !== "drivingLicence") {
    return bad("invalid_value", "UK ID type must be passport or drivingLicence.");
  }
  return { ok: true, value };
}

function validateUkIdNumber(raw, type) {
  const value = str(raw).replace(/\s/g, "").toUpperCase();
  if (type !== "passport" && type !== "drivingLicence") {
    return bad("ukid_type_required", "Choose the UK ID type (passport or driving licence) first.");
  }
  const ok = type === "passport" ? UK_PASSPORT.test(value) : UK_LICENCE.test(value);
  if (!ok) {
    return bad(
      "invalid_value",
      type === "passport"
        ? "UK passport numbers are 9 digits."
        : "That does not match the UK driving licence format (16 characters)."
    );
  }
  return { ok: true, value };
}

/** Same composition as UserProfile.composeFullAddress. */
function composeFullAddress({ houseNumber, street, line2, city, region, postalCode }) {
  const line1 = [str(houseNumber), str(street)].filter(Boolean).join(" ");
  return [line1, str(line2), str(city), str(region), str(postalCode)]
    .filter(Boolean)
    .join(", ");
}

function validateAddress(args, countryKey) {
  const parts = {
    houseNumber: str(args.houseNumber),
    street: str(args.street),
    line2: str(args.line2),
    city: str(args.city),
    region: str(args.region),
    postalCode: str(args.postalCode),
  };
  if (parts.houseNumber && !HOUSE_NUMBER.test(parts.houseNumber)) {
    return bad("invalid_value", "House number: use letters, digits, - or / (max 10).");
  }
  if (!parts.street || parts.street.length > 80 || !ADDRESS_TEXT.test(parts.street)) {
    return bad("invalid_value", "Enter a valid street (max 80 characters).");
  }
  if (parts.line2 && (parts.line2.length > 80 || !ADDRESS_TEXT.test(parts.line2))) {
    return bad("invalid_value", "Address line 2 has unsupported symbols.");
  }
  if (!parts.city || parts.city.length > 60 || !PLACE_NAME.test(parts.city)) {
    return bad("invalid_value", "Enter a valid town or city (letters only).");
  }
  if (countryKey === "nigeria" && !parts.region) {
    return bad("invalid_value", "Enter the state for a Nigerian address.");
  }
  if (parts.region && (parts.region.length > 60 || !PLACE_NAME.test(parts.region))) {
    return bad("invalid_value", "Enter a valid state or county (letters only).");
  }
  if (countryKey === "uk") {
    if (!UK_POSTCODE.test(parts.postalCode)) {
      return bad("invalid_value", "Enter a valid UK postcode, like SW1A 1AA.");
    }
  } else if (parts.postalCode && !NG_POSTAL.test(parts.postalCode)) {
    return bad("invalid_value", "Nigerian postal codes are 6 digits.");
  }
  return { ok: true, value: composeFullAddress(parts), parts };
}

function parseBool(raw) {
  if (raw === true || raw === false) return raw;
  const v = str(raw).toLowerCase();
  if (v === "true" || v === "yes" || v === "on") return true;
  if (v === "false" || v === "no" || v === "off") return false;
  return null;
}

function formatDate(date) {
  const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
  return `${date.getUTCDate()} ${months[date.getUTCMonth()]} ${date.getUTCFullYear()}`;
}

function metaFor(userData, key) {
  const raw = (userData.fieldMeta || {})[key] || {};
  return {
    confirmedAt: toDate(raw.confirmedAt),
    changeCount: Number(raw.changeCount) || 0,
  };
}

/**
 * May this protected field change now? Mirrors ProfileChangePolicy.evaluate and
 * the rules' "no previous value" allowance. `hadValue` is whether a value is
 * already stored.
 */
function decideFieldChange({ rule, meta, hadValue, now }) {
  if (rule === RULE.free || !hadValue) return { allowed: true };
  if (rule === RULE.locked) {
    if (!meta.confirmedAt) return { allowed: true };
    return {
      allowed: false,
      needsSupport: true,
      reason:
        "That value is locked after confirmation to protect the member's identity. Support can correct it.",
    };
  }
  if (rule === RULE.onceOnly) {
    if (meta.changeCount < 1) return { allowed: true };
    return {
      allowed: false,
      needsSupport: true,
      reason: "The legal name can only be corrected once. Support can change it again.",
    };
  }
  if (!meta.confirmedAt) return { allowed: true };
  const unlockAt = new Date(meta.confirmedAt.getTime() + COOLDOWN_MS);
  if (now.getTime() >= unlockAt.getTime()) return { allowed: true };
  return {
    allowed: false,
    needsSupport: false,
    unlockAt,
    reason: `Recently confirmed. It can be changed again on ${formatDate(unlockAt)}.`,
  };
}

function storedValueFor(userData, field) {
  switch (field) {
    case "phoneUk":
      return str(userData.phoneUk);
    case "phoneNg":
      return str(userData.phoneNg);
    case "addressUk":
      return str(userData.ukFullAddress);
    case "addressNg":
      return str(userData.ngFullAddress);
    default:
      return str(userData[FIELD_SPECS[field].stored]);
  }
}

/**
 * Pure planner: validates `args` against the member's stored document and
 * returns either a refusal or the exact write (`set`), and the fieldMeta key
 * to stamp. `userConfirmedValue` is required for every field that locks or
 * starts a cooldown, so the member's value is read back before it sticks.
 */
function planProfileEdit(userData, args, { now = new Date() } = {}) {
  const field = str(args?.field);
  const spec = FIELD_SPECS[field];
  if (!spec) {
    return bad(
      "field_not_allowed",
      "That setting cannot be changed from chat. Point the member to the right screen."
    );
  }
  const data = userData || {};
  const hadValue = storedValueFor(data, field) !== "";
  const meta = spec.meta ? metaFor(data, spec.meta) : { confirmedAt: null, changeCount: 0 };
  const primary = str(data.corridor) === "uk" ? "uk" : "nigeria";
  const value = args?.value;

  let set;
  let summary;

  switch (field) {
    case "fullLegalName": {
      const r = validateFullLegalName(value);
      if (!r.ok) return r;
      set = { fullLegalName: r.value };
      summary = "legal name";
      break;
    }
    case "phoneUk":
    case "phoneNg": {
      const dialKey = field === "phoneUk" ? "uk" : "nigeria";
      const r = validatePhone(value, dialKey);
      if (!r.ok) return r;
      set = { [field]: r.value };
      // Why: legacy `phone` mirrors the primary country's number for older gates.
      if (dialKey === primary) set.phone = r.value;
      summary = dialKey === "uk" ? "UK phone" : "Nigeria phone";
      break;
    }
    case "addressUk":
    case "addressNg": {
      const countryKey = field === "addressUk" ? "uk" : "nigeria";
      const r = validateAddress(args || {}, countryKey);
      if (!r.ok) return r;
      set = {
        [field === "addressUk" ? "ukFullAddress" : "ngFullAddress"]: r.value,
        addressHouseNumber: r.parts.houseNumber,
        addressStreet: r.parts.street,
        addressLine2: r.parts.line2,
        addressCity: r.parts.city,
        addressRegion: r.parts.region,
        addressPostalCode: r.parts.postalCode,
        addressCountry: countryKey,
      };
      if (countryKey === primary) set.fullAddress = r.value;
      summary = countryKey === "uk" ? "UK address" : "Nigeria address";
      break;
    }
    case "ukIdType": {
      const r = validateUkIdType(value);
      if (!r.ok) return r;
      // Why: the type decides the number format, so it locks with the number
      // (its `meta` is the ukIdNumber stamp).
      set = { ukIdType: r.value };
      summary = "UK ID type";
      break;
    }
    case "ukIdNumber": {
      const type = str(args?.ukIdType) || str(data.ukIdType);
      const r = validateUkIdNumber(value, type);
      if (!r.ok) return r;
      set = { ukIdNumber: r.value };
      if (str(args?.ukIdType) && str(args.ukIdType) !== str(data.ukIdType)) {
        const t = validateUkIdType(args.ukIdType);
        if (!t.ok) return t;
        set.ukIdType = t.value;
      } else if (!str(data.ukIdType)) {
        set.ukIdType = type;
      }
      summary = "UK ID number";
      break;
    }
    case "nin": {
      const r = validateNin(value);
      if (!r.ok) return r;
      set = { nin: r.value };
      summary = "NIN";
      break;
    }
    case "passportNumber": {
      const r = validateNgPassport(value);
      if (!r.ok) return r;
      set = { passportNumber: r.value };
      summary = "Nigeria passport number";
      break;
    }
    case "secondaryResidenceRequired":
    case "notificationsEnabled": {
      const b = parseBool(value);
      if (b === null) return bad("invalid_value", "Value must be true or false.");
      set = { [field]: b };
      summary = field === "notificationsEnabled" ? "notifications" : "secondary country setting";
      break;
    }
    case "preferredCompanion": {
      const v = str(value);
      if (v !== "general" && v !== "agency") {
        return bad("invalid_value", "Companion must be general or agency.");
      }
      set = { preferredCompanion: v };
      summary = "preferred guide";
      break;
    }
    case "corridor": {
      const v = str(value).toLowerCase();
      if (v !== "uk" && v !== "nigeria") return bad("invalid_value", "Primary country must be uk or nigeria.");
      set = { corridor: v };
      summary = "primary country";
      break;
    }
    case "pathway": {
      const v = str(value);
      if (!PATHWAYS.includes(v)) {
        return bad("invalid_value", `Pathway must be one of: ${PATHWAYS.join(", ")}.`);
      }
      set = { pathway: v };
      summary = "pathway";
      break;
    }
    default:
      return bad("field_not_allowed", "That setting cannot be changed from chat.");
  }

  const unchanged = Object.entries(set).every(([k, v]) => data[k] === v);
  if (unchanged) {
    return { ok: true, noChange: true, field, summary, set: {}, stampKey: null };
  }

  const decision = decideFieldChange({ rule: spec.rule, meta, hadValue, now });
  if (!decision.allowed) {
    return {
      ok: false,
      error: "field_locked",
      reason: decision.reason,
      needsSupport: Boolean(decision.needsSupport),
      unlockAt: decision.unlockAt ? decision.unlockAt.toISOString() : null,
    };
  }

  // Why: locked / once-only / cooldown fields stick after saving. The member
  // must have heard the value read back and said it is right.
  const sticks = spec.rule !== RULE.free && !spec.typeOnly;
  if (sticks && args?.userConfirmedValue !== true) {
    return {
      ok: false,
      error: "needs_confirmation",
      reason:
        "Read the value back to the member in plain words and ask if it is right. " +
        "Call again with userConfirmedValue=true only after they say yes.",
      willLock: spec.rule === RULE.locked || spec.rule === RULE.onceOnly,
      cooldownDays: spec.rule === RULE.cooldown ? COOLDOWN_DAYS : 0,
    };
  }

  return {
    ok: true,
    field,
    summary,
    set,
    stampKey: sticks ? spec.meta : null,
  };
}

/** Applies a planned edit and records a values-free audit row. */
async function applyProfileEdit(db, uid, args, { now = new Date() } = {}) {
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  const userData = snap.exists ? snap.data() : {};
  const plan = planProfileEdit(userData, args, { now });
  if (!plan.ok || plan.noChange) return plan;

  const write = { ...plan.set, updatedAt: FieldValue.serverTimestamp() };
  // Why: Discover Near Me anchors on profile coordinates from the UK postcode.
  if (plan.field === "addressUk" && write.addressPostalCode) {
    try {
      const { geocodeUkPostcode } = require("./places");
      const geo = await geocodeUkPostcode(write.addressPostalCode);
      if (geo.ok) {
        write.addressLat = geo.lat;
        write.addressLng = geo.lng;
      }
    } catch (err) {
      console.warn("profile_address_geocode_failed", err?.message || String(err));
    }
  }
  if (plan.stampKey) {
    write.fieldMeta = {
      [plan.stampKey]: {
        confirmedAt: FieldValue.serverTimestamp(),
        changeCount: FieldValue.increment(1),
      },
    };
  }
  await userRef.set(write, { merge: true });
  // Why: support needs to see that the assistant changed something, but the
  // value itself (phone, address, ID) must not be copied into a second place.
  await userRef.collection("profileEdits").add({
    field: plan.field,
    source: "ai_setup",
    at: FieldValue.serverTimestamp(),
  });
  // Why: identityLevel is Functions-owned — recompute after setup field changes.
  try {
    const { syncIdentityLevelForUid } = require("./identityLevel");
    await syncIdentityLevelForUid(db, uid);
  } catch (err) {
    console.warn(
      "profile_edit_identity_sync_failed",
      err?.message || String(err),
    );
  }
  return { ok: true, applied: true, field: plan.field, summary: plan.summary };
}

/**
 * Port of UserProfile.fromFirestore's legacy phone / address split plus the
 * resolved* helpers, so missing-item checks match the app exactly.
 */
function resolveContact(data) {
  const legacyPhone = str(data.phone);
  let phoneUk = str(data.phoneUk);
  let phoneNg = str(data.phoneNg);
  if (!phoneUk && !phoneNg && legacyPhone) {
    const dial = detectDial(legacyPhone);
    if (dial === "uk") phoneUk = legacyPhone;
    else if (dial === "nigeria") phoneNg = legacyPhone;
  }
  const legacyAddress = str(data.fullAddress);
  let ukAddress = str(data.ukFullAddress);
  let ngAddress = str(data.ngFullAddress);
  if (!ukAddress && !ngAddress && legacyAddress) {
    if (str(data.addressCountry) === "nigeria") ngAddress = legacyAddress;
    else ukAddress = legacyAddress;
  }
  return { phoneUk, phoneNg, ukAddress, ngAddress };
}

function ukDocsDone(d) {
  return Boolean(str(d.ukIdType) && str(d.ukIdNumber) && str(d.ukIdImageUrl));
}

function ngDocsDone(d) {
  return (
    Boolean(str(d.nin) && str(d.ninImageUrl)) ||
    Boolean(str(d.passportNumber) && str(d.passportImageUrl))
  );
}

/** Mirrors UserProfile.missingIdentityItems (lib/core/user_profile.dart). */
function missingIdentityItems(userData, emailVerified) {
  const d = userData || {};
  const primary = str(d.corridor) === "uk" ? "uk" : "nigeria";
  const contact = resolveContact(d);
  const missing = [];
  if (!str(d.fullLegalName)) missing.push("your full legal name");
  if (!emailVerified) missing.push("email verification");
  const isUk = primary === "uk";
  const label = isUk ? "UK" : "Nigeria";
  if (!(isUk ? contact.phoneUk : contact.phoneNg)) missing.push(`${label} phone`);
  if (!(isUk ? contact.ukAddress : contact.ngAddress)) missing.push(`${label} address`);
  if (!(isUk ? ukDocsDone(d) : ngDocsDone(d))) {
    missing.push(
      isUk ? "UK ID type, number and photo" : "Nigeria NIN or passport number with its photo"
    );
  }
  if (d.secondaryResidenceRequired === true && missing.length === 0) {
    if (isUk ? !ngDocsDone(d) : !ukDocsDone(d)) {
      missing.push(
        isUk
          ? "Nigeria NIN or passport number with its photo (secondary country)"
          : "UK ID type, number and photo (secondary country)"
      );
    }
  }
  return missing;
}

/**
 * Setup snapshot injected into the assistant's prompt each turn. Never includes
 * the actual phone, address or ID values — only whether each is set and whether
 * it can still be changed.
 */
function buildSetupStatus(userData, { emailVerified = false, now = new Date() } = {}) {
  const d = userData || {};
  const primary = str(d.corridor) === "uk" ? "uk" : "nigeria";
  const contact = resolveContact(d);
  const present = {
    fullLegalName: Boolean(str(d.fullLegalName)),
    phoneUk: Boolean(contact.phoneUk),
    phoneNg: Boolean(contact.phoneNg),
    addressUk: Boolean(contact.ukAddress),
    addressNg: Boolean(contact.ngAddress),
    ukIdType: Boolean(str(d.ukIdType)),
    ukIdNumber: Boolean(str(d.ukIdNumber)),
    nin: Boolean(str(d.nin)),
    passportNumber: Boolean(str(d.passportNumber)),
  };
  const fields = {};
  for (const [field, hasValue] of Object.entries(present)) {
    const spec = FIELD_SPECS[field];
    const decision = decideFieldChange({
      rule: spec.rule,
      meta: metaFor(d, spec.meta),
      hadValue: hasValue,
      now,
    });
    fields[field] = {
      set: hasValue,
      editable: decision.allowed,
      ...(decision.allowed ? {} : { why: decision.reason }),
    };
  }
  return {
    primaryCountry: primary,
    pathway: str(d.pathway) || null,
    emailVerified,
    secondaryResidenceRequired: d.secondaryResidenceRequired === true,
    photosUploaded: {
      ukId: Boolean(str(d.ukIdImageUrl)),
      nin: Boolean(str(d.ninImageUrl)),
      passport: Boolean(str(d.passportImageUrl)),
    },
    missing: missingIdentityItems(d, emailVerified),
    fields,
  };
}

module.exports = {
  COOLDOWN_DAYS,
  EDITABLE_FIELDS,
  FIELD_SPECS,
  PATHWAYS,
  applyProfileEdit,
  buildSetupStatus,
  composeFullAddress,
  decideFieldChange,
  missingIdentityItems,
  nationalNumber,
  planProfileEdit,
  validateAddress,
  validateFullLegalName,
  validateNin,
  validatePhone,
  validateUkIdNumber,
};
