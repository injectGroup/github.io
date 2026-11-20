// Emulator tests for publicProfiles/{uid}: readable one-by-one by verified
// members, never listable, never client-writable. Run with `npm test` here.
// Policy: docs/design/public-profile.md
const { test, before, after, beforeEach } = require("node:test");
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
  getDocs,
  collection,
  setDoc,
  updateDoc,
  deleteDoc,
} = require("firebase/firestore");

let env;

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-gudgide-public-profiles",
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
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "users/verified"), { identityLevel: 100 });
    await setDoc(doc(db, "users/unverified"), { identityLevel: 40 });
    await setDoc(doc(db, "users/staff"), { identityLevel: 100, roles: ["staff"] });
    await setDoc(doc(db, "users/ada"), { identityLevel: 100 });
    await setDoc(doc(db, "publicProfiles/ada"), {
      displayName: "Ada Okafor",
      tier: "silver",
    });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();

test("a verified member can read another member's public profile", async () => {
  await assertSucceeds(getDoc(doc(as("verified"), "publicProfiles/ada")));
});

test("a member can read their own public profile", async () => {
  await assertSucceeds(getDoc(doc(as("ada"), "publicProfiles/ada")));
});

test("staff can read a public profile", async () => {
  await assertSucceeds(getDoc(doc(as("staff"), "publicProfiles/ada")));
});

test("an unverified member cannot read public profiles", async () => {
  await assertFails(getDoc(doc(as("unverified"), "publicProfiles/ada")));
});

test("signed-out visitors cannot read public profiles", async () => {
  await assertFails(
    getDoc(doc(env.unauthenticatedContext().firestore(), "publicProfiles/ada")),
  );
});

test("nobody can list public profiles", async () => {
  await assertFails(getDocs(collection(as("verified"), "publicProfiles")));
  await assertFails(getDocs(collection(as("staff"), "publicProfiles")));
});

test("clients cannot write public profiles, even their own", async () => {
  const db = as("ada");
  await assertFails(
    setDoc(doc(db, "publicProfiles/ada"), { displayName: "Ada", tier: "sovereign" }),
  );
  await assertFails(updateDoc(doc(db, "publicProfiles/ada"), { tier: "sovereign" }));
  await assertFails(deleteDoc(doc(db, "publicProfiles/ada")));
  await assertFails(setDoc(doc(as("staff"), "publicProfiles/ada"), { tier: "gold" }));
});
