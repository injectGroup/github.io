const test = require("node:test");
const assert = require("node:assert/strict");
const {
  COOLDOWN_DAYS,
  EDITABLE_FIELDS,
  buildSetupStatus,
  missingIdentityItems,
  nationalNumber,
  planProfileEdit,
  validateNin,
  validatePhone,
} = require("../lib/profileEdit");

const NOW = new Date("2026-11-20T12:00:00Z");
const DAY = 24 * 60 * 60 * 1000;

function confirmed(daysAgo, changeCount = 1) {
  return { confirmedAt: new Date(NOW.getTime() - daysAgo * DAY), changeCount };
}

test("only setup-safe fields are editable", () => {
  for (const banned of [
    "email",
    "planTier",
    "roles",
    "banned",
    "banStrikes",
    "ukIdImageUrl",
    "profilePhotoUrl",
    "accountStatus",
  ]) {
    assert.ok(!EDITABLE_FIELDS.includes(banned), banned);
    const plan = planProfileEdit({}, { field: banned, value: "x" }, { now: NOW });
    assert.equal(plan.ok, false);
    assert.equal(plan.error, "field_not_allowed");
  }
});

test("phone numbers are normalised to E.164 and validated", () => {
  assert.equal(nationalNumber("0801 234 5678", "nigeria"), "8012345678");
  assert.deepEqual(validatePhone("+234 801 234 5678", "nigeria"), {
    ok: true,
    value: "+2348012345678",
  });
  assert.equal(validatePhone("07700 900123", "uk").value, "+447700900123");
  assert.equal(validatePhone("8012345", "nigeria").ok, false);
  assert.equal(validatePhone("8012345678", "uk").ok, false);
});

test("NIN must be 11 digits", () => {
  assert.equal(validateNin("12345678901").ok, true);
  assert.equal(validateNin("1234567890").ok, false);
  assert.equal(validateNin("1234567890a").ok, false);
});

test("phone needs read-back confirmation and mirrors legacy phone for the primary country", () => {
  const user = { corridor: "nigeria" };
  const first = planProfileEdit(user, { field: "phoneNg", value: "08012345678" }, { now: NOW });
  assert.equal(first.ok, false);
  assert.equal(first.error, "needs_confirmation");

  const done = planProfileEdit(
    user,
    { field: "phoneNg", value: "08012345678", userConfirmedValue: true },
    { now: NOW }
  );
  assert.equal(done.ok, true);
  assert.deepEqual(done.set, { phoneNg: "+2348012345678", phone: "+2348012345678" });
  assert.equal(done.stampKey, "phoneNg");
});

test("secondary-country phone does not overwrite the legacy primary phone", () => {
  const plan = planProfileEdit(
    { corridor: "uk" },
    { field: "phoneNg", value: "08012345678", userConfirmedValue: true },
    { now: NOW }
  );
  assert.deepEqual(plan.set, { phoneNg: "+2348012345678" });
});

test("a confirmed phone is on a 30-day cooldown, then editable again", () => {
  const user = {
    phoneNg: "+2348000000000",
    fieldMeta: { phoneNg: confirmed(5) },
  };
  const args = { field: "phoneNg", value: "08012345678", userConfirmedValue: true };
  const blocked = planProfileEdit(user, args, { now: NOW });
  assert.equal(blocked.ok, false);
  assert.equal(blocked.error, "field_locked");
  assert.equal(blocked.needsSupport, false);
  assert.ok(blocked.unlockAt);

  const later = planProfileEdit(
    { ...user, fieldMeta: { phoneNg: confirmed(COOLDOWN_DAYS + 1) } },
    args,
    { now: NOW }
  );
  assert.equal(later.ok, true);
});

test("a confirmed NIN is locked and needs support", () => {
  const user = { nin: "11111111111", fieldMeta: { nin: confirmed(400) } };
  const plan = planProfileEdit(
    user,
    { field: "nin", value: "22222222222", userConfirmedValue: true },
    { now: NOW }
  );
  assert.equal(plan.ok, false);
  assert.equal(plan.error, "field_locked");
  assert.equal(plan.needsSupport, true);
});

test("an unconfirmed existing NIN may be set once, with confirmation", () => {
  const user = { nin: "11111111111" };
  const noConfirm = planProfileEdit(user, { field: "nin", value: "22222222222" }, { now: NOW });
  assert.equal(noConfirm.error, "needs_confirmation");
  assert.equal(noConfirm.willLock, true);
  const ok = planProfileEdit(
    user,
    { field: "nin", value: "22222222222", userConfirmedValue: true },
    { now: NOW }
  );
  assert.equal(ok.ok, true);
  assert.equal(ok.stampKey, "nin");
});

test("legal name can be corrected only once", () => {
  const args = { field: "fullLegalName", value: "Chioma Okeke", userConfirmedValue: true };
  const first = planProfileEdit(
    { fullLegalName: "Chioma Okek", fieldMeta: { fullLegalName: confirmed(1, 0) } },
    args,
    { now: NOW }
  );
  assert.equal(first.ok, true);
  const second = planProfileEdit(
    { fullLegalName: "Chioma Okek", fieldMeta: { fullLegalName: confirmed(1, 1) } },
    args,
    { now: NOW }
  );
  assert.equal(second.ok, false);
  assert.equal(second.needsSupport, true);
  assert.equal(
    planProfileEdit({}, { field: "fullLegalName", value: "Chioma", userConfirmedValue: true }, { now: NOW }).ok,
    false
  );
});

test("UK ID number validates against the stored or supplied type", () => {
  const noType = planProfileEdit(
    {},
    { field: "ukIdNumber", value: "123456789", userConfirmedValue: true },
    { now: NOW }
  );
  assert.equal(noType.error, "ukid_type_required");

  const ok = planProfileEdit(
    {},
    { field: "ukIdNumber", value: "123456789", ukIdType: "passport", userConfirmedValue: true },
    { now: NOW }
  );
  assert.equal(ok.ok, true);
  assert.deepEqual(ok.set, { ukIdNumber: "123456789", ukIdType: "passport" });

  const wrong = planProfileEdit(
    { ukIdType: "drivingLicence" },
    { field: "ukIdNumber", value: "123456789", userConfirmedValue: true },
    { now: NOW }
  );
  assert.equal(wrong.ok, false);
});

test("addresses are validated per country and composed like the app", () => {
  const uk = planProfileEdit(
    { corridor: "uk" },
    {
      field: "addressUk",
      houseNumber: "10",
      street: "Downing Street",
      city: "London",
      postalCode: "SW1A 2AA",
      userConfirmedValue: true,
    },
    { now: NOW }
  );
  assert.equal(uk.ok, true);
  assert.equal(uk.set.ukFullAddress, "10 Downing Street, London, SW1A 2AA");
  assert.equal(uk.set.fullAddress, "10 Downing Street, London, SW1A 2AA");
  assert.equal(uk.stampKey, "ukFullAddress");

  const ngNoState = planProfileEdit(
    {},
    { field: "addressNg", street: "Moleye Street", city: "Lagos", userConfirmedValue: true },
    { now: NOW }
  );
  assert.equal(ngNoState.ok, false);

  const ng = planProfileEdit(
    { corridor: "uk" },
    {
      field: "addressNg",
      street: "Moleye Street",
      city: "Lagos",
      region: "Lagos",
      userConfirmedValue: true,
    },
    { now: NOW }
  );
  assert.equal(ng.ok, true);
  assert.equal(ng.set.fullAddress, undefined);
  assert.equal(ng.set.addressCountry, "nigeria");
});

test("free settings apply without read-back or a stamp", () => {
  const corridor = planProfileEdit({ corridor: "nigeria" }, { field: "corridor", value: "uk" }, { now: NOW });
  assert.equal(corridor.ok, true);
  assert.deepEqual(corridor.set, { corridor: "uk" });
  assert.equal(corridor.stampKey, null);

  assert.equal(planProfileEdit({}, { field: "pathway", value: "nonsense" }, { now: NOW }).ok, false);
  assert.equal(planProfileEdit({}, { field: "notificationsEnabled", value: "off" }, { now: NOW }).set.notificationsEnabled, false);
  assert.equal(
    planProfileEdit({ corridor: "uk" }, { field: "corridor", value: "uk" }, { now: NOW }).noChange,
    true
  );
});

test("missing items mirror the app, including the other-country case", () => {
  const user = {
    corridor: "uk",
    fullLegalName: "Chioma Okeke",
    phoneNg: "+2348012345678",
    ngFullAddress: "24 Moleye Street, Lagos",
    nin: "12345678901",
    ninImageUrl: "https://example.com/nin.jpg",
  };
  assert.deepEqual(missingIdentityItems(user, true), [
    "UK phone",
    "UK address",
    "UK ID type, number and photo",
  ]);
  assert.deepEqual(missingIdentityItems({ ...user, corridor: "nigeria" }, true), []);
  assert.deepEqual(missingIdentityItems({ ...user, corridor: "nigeria" }, false), [
    "email verification",
  ]);
});

test("setup status never exposes stored values", () => {
  const status = buildSetupStatus(
    {
      corridor: "nigeria",
      fullLegalName: "Chioma Okeke",
      phoneNg: "+2348012345678",
      nin: "12345678901",
      fieldMeta: { nin: confirmed(2) },
    },
    { emailVerified: true, now: NOW }
  );
  const json = JSON.stringify(status);
  assert.ok(!json.includes("2348012345678"));
  assert.ok(!json.includes("12345678901"));
  assert.equal(status.fields.nin.editable, false);
  assert.equal(status.fields.phoneNg.set, true);
  assert.equal(status.fields.phoneNg.editable, true);
  assert.deepEqual(status.missing, [
    "Nigeria address",
    "Nigeria NIN or passport number with its photo",
  ]);
});
