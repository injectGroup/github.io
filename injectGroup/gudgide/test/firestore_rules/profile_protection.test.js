// Emulator tests for the protected-field rules on users/{uid}.
// Run: `npm install && npm test` in this folder (needs the Firestore emulator).
// Policy: docs/design/profile-data-policy.md — keep in step with
// lib/core/profile_change_policy.dart.
const { test, before, after, beforeEach } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {
  initializeTestEnvironment,
  assertFails,
  assertSucceeds,
} = require("@firebase/rules-unit-testing");
const {
  doc,
  getDoc,
  setDoc,
  updateDoc,
  serverTimestamp,
  increment,
  Timestamp,
} = require("firebase/firestore");

const DAY_MS = 24 * 60 * 60 * 1000;
let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-gudgide-rules",
    firestore: {
      rules: fs.readFileSync(
        path.join(__dirname, "..", "..", "firestore.rules"),
        "utf8",
      ),
    },
  });
});

after(async () => {
  await env.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
});

/** Seeds users/u1 bypassing rules. */
async function seed(data) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), "users/u1"), data);
  });
}

const owner = () => env.authenticatedContext("u1", { email: "u1@example.com" });
const userDoc = () => doc(owner().firestore(), "users/u1");
const stamp = () => ({
  confirmedAt: serverTimestamp(),
  changeCount: increment(1),
});
const daysAgo = (n) => Timestamp.fromMillis(Date.now() - n * DAY_MS);

test("unprotected profile fields stay freely editable", async () => {
  await seed({ fullLegalName: "Ada Lovelace", notificationsEnabled: true });
  await assertSucceeds(updateDoc(userDoc(), { notificationsEnabled: false }));
});

test("rewriting an unchanged protected value is not a change", async () => {
  await seed({ nin: "12345678901", fullLegalName: "Ada Lovelace" });
  await assertSucceeds(
    updateDoc(userDoc(), { nin: "12345678901", fullLegalName: "Ada Lovelace" }),
  );
});

test("first NIN entry with a stamp is accepted, then it locks", async () => {
  await seed({ fullLegalName: "Ada Lovelace" });
  await assertSucceeds(
    updateDoc(userDoc(), { nin: "12345678901", "fieldMeta.nin": stamp() }),
  );
  await assertFails(
    updateDoc(userDoc(), { nin: "10987654321", "fieldMeta.nin": stamp() }),
  );
});

// Regression: the emulator logs "maximum of 1000 expressions" on *denied*
// writes (diagnostic only). A legitimate write that touches many protected
// fields must still evaluate every term and succeed, so keep this passing
// whenever protectedProfileFieldsOk() grows.
test("a write that sets many protected fields at once is allowed", async () => {
  await seed({ notificationsEnabled: true, emailVerified: true });
  await assertSucceeds(
    updateDoc(userDoc(), {
      nin: "12345678901",
      ninImageUrl: "https://example.com/nin.jpg",
      passportNumber: "A12345678",
      phoneNg: "8012345678",
      ngFullAddress: "1 Marina, Lagos",
      "fieldMeta.nin": stamp(),
      "fieldMeta.ninImageUrl": stamp(),
      "fieldMeta.passportNumber": stamp(),
      "fieldMeta.phoneNg": stamp(),
      "fieldMeta.ngFullAddress": stamp(),
    }),
  );
});

test("changing a legacy NIN without a stamp is rejected", async () => {
  await seed({ nin: "12345678901" });
  await assertFails(updateDoc(userDoc(), { nin: "10987654321" }));
});

test("document image locks after upload", async () => {
  await seed({
    ninImageUrl: "https://example.com/a.jpg",
    fieldMeta: { ninImageUrl: { confirmedAt: daysAgo(1), changeCount: 1 } },
  });
  await assertFails(
    updateDoc(userDoc(), {
      ninImageUrl: "https://example.com/b.jpg",
      "fieldMeta.ninImageUrl": stamp(),
    }),
  );
});

test("phone changes need a server stamp", async () => {
  await seed({ phoneUk: "+447700900123" });
  await assertFails(updateDoc(userDoc(), { phoneUk: "+447700900999" }));
  await assertFails(
    updateDoc(userDoc(), {
      phoneUk: "+447700900999",
      "fieldMeta.phoneUk": {
        confirmedAt: Timestamp.fromMillis(Date.now() - 40 * DAY_MS),
        changeCount: 2,
      },
    }),
  );
  await assertSucceeds(
    updateDoc(userDoc(), {
      phoneUk: "+447700900999",
      "fieldMeta.phoneUk": stamp(),
    }),
  );
});

test("phone is on a 30 day cooldown after confirm", async () => {
  await seed({
    phoneUk: "+447700900123",
    fieldMeta: { phoneUk: { confirmedAt: daysAgo(10), changeCount: 1 } },
  });
  await assertFails(
    updateDoc(userDoc(), {
      phoneUk: "+447700900999",
      "fieldMeta.phoneUk": stamp(),
    }),
  );
  // Other country is independent.
  await assertSucceeds(
    updateDoc(userDoc(), {
      phoneNg: "+2348031234567",
      "fieldMeta.phoneNg": stamp(),
    }),
  );
});

test("phone may change again once the cooldown has passed", async () => {
  await seed({
    phoneUk: "+447700900123",
    fieldMeta: { phoneUk: { confirmedAt: daysAgo(31), changeCount: 1 } },
  });
  await assertSucceeds(
    updateDoc(userDoc(), {
      phoneUk: "+447700900999",
      "fieldMeta.phoneUk": stamp(),
    }),
  );
});

test("address follows the same cooldown", async () => {
  await seed({
    ukFullAddress: "1 Test Street, London",
    fieldMeta: { ukFullAddress: { confirmedAt: daysAgo(5), changeCount: 1 } },
  });
  await assertFails(
    updateDoc(userDoc(), {
      ukFullAddress: "2 Test Street, London",
      "fieldMeta.ukFullAddress": stamp(),
    }),
  );
});

test("legal name can be corrected exactly once", async () => {
  await seed({ fullLegalName: "Ada Lovelase", emailVerified: true });
  await assertFails(updateDoc(userDoc(), { fullLegalName: "Ada Lovelace" }));
  await assertSucceeds(
    updateDoc(userDoc(), {
      fullLegalName: "Ada Lovelace",
      "fieldMeta.fullLegalName": stamp(),
    }),
  );
  await assertFails(
    updateDoc(userDoc(), {
      fullLegalName: "Ada King",
      "fieldMeta.fullLegalName": stamp(),
    }),
  );
});

test("email change needs a stamp and respects the cooldown", async () => {
  await seed({ email: "old@example.com", emailVerified: true });
  await assertFails(updateDoc(userDoc(), { email: "new@example.com" }));
  await assertSucceeds(
    updateDoc(userDoc(), {
      email: "new@example.com",
      "fieldMeta.email": stamp(),
    }),
  );
  await assertFails(
    updateDoc(userDoc(), {
      email: "newer@example.com",
      "fieldMeta.email": stamp(),
    }),
  );
});

test("an unverified account can be scrubbed before deletion", async () => {
  await seed({
    email: "typo@example.com",
    fullLegalName: "Ada Lovelace",
    emailVerified: false,
  });
  await assertSucceeds(
    updateDoc(userDoc(), { email: "", fullLegalName: "", emailVerified: false }),
  );
});

test("a verified account cannot be scrubbed to dodge the name rule", async () => {
  await seed({ fullLegalName: "Ada Lovelace", emailVerified: true });
  await assertFails(updateDoc(userDoc(), { fullLegalName: "" }));
});

test("support (superAdmin) can override a locked field", async () => {
  await seed({
    roles: ["superAdmin"],
    nin: "12345678901",
    fieldMeta: { nin: { confirmedAt: daysAgo(1), changeCount: 1 } },
  });
  await assertSucceeds(updateDoc(userDoc(), { nin: "10987654321" }));
});

test("UK ID type locks together with the confirmed number", async () => {
  await seed({
    ukIdType: "passport",
    ukIdNumber: "123456789",
    fieldMeta: { ukIdNumber: { confirmedAt: daysAgo(2), changeCount: 1 } },
  });
  await assertFails(updateDoc(userDoc(), { ukIdType: "drivingLicence" }));
});

test("members cannot grant themselves Plus", async () => {
  await seed({ fullLegalName: "Ada Lovelace" });
  await assertFails(updateDoc(userDoc(), { planTier: "plus" }));
  await assertFails(
    updateDoc(userDoc(), {
      planTier: "plus",
      planExpiresAt: Timestamp.fromMillis(Date.now() + 30 * DAY_MS),
    }),
  );
});

test("rewriting the current planTier is not a change", async () => {
  await seed({ planTier: "plus", fullLegalName: "Ada Lovelace" });
  await assertSucceeds(updateDoc(userDoc(), { planTier: "plus" }));
});

test("a new profile may only start on Free", async () => {
  const fresh = (data) => setDoc(doc(owner().firestore(), "users/u1"), data);
  await assertFails(fresh({ planTier: "plus" }));
  await assertFails(
    fresh({
      planTier: "free",
      planExpiresAt: Timestamp.fromMillis(Date.now() + DAY_MS),
    }),
  );
  await assertSucceeds(fresh({ planTier: "free" }));
});

test("members can read but never write their AI usage balance", async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), "users/u1/usage/ai"), {
      starterCreditsRemaining: 7,
    });
  });
  const usage = doc(owner().firestore(), "users/u1/usage/ai");
  await assertSucceeds(getDoc(usage));
  await assertFails(setDoc(usage, { starterCreditsRemaining: 10 }));
  const other = doc(
    env.authenticatedContext("u2").firestore(),
    "users/u1/usage/ai",
  );
  await assertFails(getDoc(other));
});

// Why: hello.haldu wipe wrote nationalities: [] over a filled list.
test("owner cannot empty a filled nationalities list", async () => {
  await seed({
    fullLegalName: "Ada Lovelace",
    nationalities: ["NG", "GB"],
    travelPassportNationalities: ["NG"],
  });
  await assertFails(updateDoc(userDoc(), { nationalities: [] }));
  await assertFails(updateDoc(userDoc(), { travelPassportNationalities: [] }));
});

test("owner may replace nationalities with another non-empty list", async () => {
  await seed({
    fullLegalName: "Ada Lovelace",
    nationalities: ["NG"],
    travelPassportNationalities: ["NG"],
  });
  await assertSucceeds(
    updateDoc(userDoc(), {
      nationalities: ["NG", "GB"],
      travelPassportNationalities: ["GB"],
    }),
  );
});

// Why: identityLevel is Functions-owned — forged 100 must not unlock Lounge.
test("owner cannot forge identityLevel to 100", async () => {
  await seed({ fullLegalName: "Ada Lovelace", identityLevel: 60 });
  await assertFails(updateDoc(userDoc(), { identityLevel: 100 }));
});

test("new profile may only seed identityLevel 0", async () => {
  const fresh = (data) => setDoc(doc(owner().firestore(), "users/u1"), data);
  await assertFails(fresh({ identityLevel: 100 }));
  await assertSucceeds(fresh({ identityLevel: 0, planTier: "free" }));
});
