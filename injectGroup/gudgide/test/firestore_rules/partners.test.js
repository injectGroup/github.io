// Emulator tests for the private partner CRM: staff can read it, nobody can
// write it from a client, members and partner-role users cannot see it, and
// directoryListings are no longer client-writable. Run with `npm test` here.
// Design: docs/design/partners.md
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
    projectId: "demo-gudgide-partners",
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, "..", "..", "firestore.rules"), "utf8"),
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
    await setDoc(doc(db, "users/member"), { identityLevel: 100 });
    await setDoc(doc(db, "users/staff"), { identityLevel: 100, roles: ["staff"] });
    await setDoc(doc(db, "users/boss"), { identityLevel: 100, roles: ["superAdmin"] });
    await setDoc(doc(db, "users/partnerUser"), { roles: ["partner"], partnerId: "acme" });
    await setDoc(doc(db, "users/invitee"), { identityLevel: 100 });
    await setDoc(doc(db, "adminInvites/invitee@example.org"), { roles: ["partner"] });
    await setDoc(doc(db, "partners/acme"), { name: "Acme", status: "negotiating" });
    await setDoc(doc(db, "partners/acme/activity/a1"), { type: "note", text: "Called" });
    await setDoc(doc(db, "directoryListings/partner_acme"), { name: "Acme" });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();

test("staff and super admin can read partners and their activity", async () => {
  for (const uid of ["staff", "boss"]) {
    await assertSucceeds(getDoc(doc(as(uid), "partners/acme")));
    await assertSucceeds(getDocs(collection(as(uid), "partners")));
    await assertSucceeds(getDocs(collection(as(uid), "partners/acme/activity")));
  }
});

test("members, partner-role users and signed-out visitors cannot read partners", async () => {
  await assertFails(getDoc(doc(as("member"), "partners/acme")));
  await assertFails(getDoc(doc(as("partnerUser"), "partners/acme")));
  await assertFails(getDocs(collection(as("member"), "partners")));
  await assertFails(getDoc(doc(as("member"), "partners/acme/activity/a1")));
  await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), "partners/acme")));
});

test("nobody can write partners or activity from a client, staff included", async () => {
  for (const uid of ["staff", "boss", "partnerUser"]) {
    const db = as(uid);
    await assertFails(setDoc(doc(db, "partners/acme"), { status: "active" }));
    await assertFails(setDoc(doc(db, "partners/new"), { name: "New" }));
    await assertFails(deleteDoc(doc(db, "partners/acme")));
    await assertFails(setDoc(doc(db, "partners/acme/activity/a2"), { type: "note" }));
  }
});

test("directory listings stay readable to members but are not client-writable", async () => {
  await assertSucceeds(getDoc(doc(as("member"), "directoryListings/partner_acme")));
  for (const uid of ["staff", "boss", "partnerUser", "member"]) {
    await assertFails(setDoc(doc(as(uid), "directoryListings/partner_acme"), { name: "Hijack" }));
    await assertFails(deleteDoc(doc(as(uid), "directoryListings/partner_acme")));
  }
});

// partnerId decides whose Tier 2 rules a user may write, so it must be
// Functions-owned: a member who could set it would become a partner.
test("a member cannot set partnerId on their own profile", async () => {
  await assertFails(updateDoc(doc(as("member"), "users/member"), { partnerId: "acme" }));
  await assertFails(
    setDoc(doc(as("newcomer"), "users/newcomer"), { identityLevel: 0, partnerId: "acme" }),
  );
});

test("a partner cannot re-point their own partnerId", async () => {
  await assertFails(updateDoc(doc(as("partnerUser"), "users/partnerUser"), { partnerId: "other" }));
});

test("an invited partner cannot set partnerId in the same write as the role", async () => {
  const invitee = env.authenticatedContext("invitee", { email: "invitee@example.org" }).firestore();
  await assertFails(
    updateDoc(doc(invitee, "users/invitee"), { roles: ["partner"], partnerId: "acme" }),
  );
});

test("a super admin can still assign partnerId", async () => {
  await assertSucceeds(updateDoc(doc(as("boss"), "users/partnerUser"), { partnerId: "acme" }));
});

test("only staff can read the AI allowlist, and nobody writes it from a client", async () => {
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), "config/aiAllowlist"), { domains: ["gov.uk"] });
  });
  await assertSucceeds(getDoc(doc(as("staff"), "config/aiAllowlist")));
  await assertFails(getDoc(doc(as("member"), "config/aiAllowlist")));
  await assertFails(setDoc(doc(as("boss"), "config/aiAllowlist"), { domains: ["evil.example"] }));
});
