const test = require("node:test");
const assert = require("node:assert/strict");
const {
  PartnerError,
  upsertPartner,
  addPartnerNote,
  setPartnerStatus,
  invitePartnerUser,
  authorizePartnerRulePush,
} = require("../lib/partnerCrm");
const { createFakeDb } = require("./support/fakeFirestore");

const staff = { uid: "staff1", isSuperAdmin: false };
const boss = { uid: "boss1", isSuperAdmin: true };

const rejects = (promise, code) =>
  assert.rejects(promise, (e) => e instanceof PartnerError && e.code === code);

const newPartner = {
  name: "Gateway Immigration Services",
  category: "immigration_adviser",
  relationship: "partner",
};

/** A partner that passes every activation check. */
function readyPartner(extra = {}) {
  return {
    name: "Gateway Immigration Services",
    category: "immigration_adviser",
    relationship: "partner",
    corridor: "NG",
    status: "integrating",
    dataVerified: true,
    contacts: [{ name: "Ada", email: "ada@gateway.example" }],
    agreement: { type: "mou", signedAt: "2026-10-01T00:00:00.000Z" },
    compliance: {
      regulator: "OISC",
      regulatorNumber: "F200000000",
      verifiedAt: new Date("2026-11-01"),
    },
    publicProfile: { enabled: true, blurb: "Visa guidance in Lagos." },
    aiAccess: { citeDomains: ["gateway.example"], mayPushRules: true },
    ...extra,
  };
}

test("creating a partner stores a prospect with safe defaults and logs it", async () => {
  const db = createFakeDb();
  const out = await upsertPartner(db, staff, { fields: newPartner });
  assert.equal(out.partnerId, "gateway-immigration-services");
  const doc = db.read("partners/gateway-immigration-services");
  assert.equal(doc.status, "prospect");
  assert.equal(doc.dataVerified, false);
  assert.equal(doc.publicProfile.enabled, false);
  assert.equal(doc.aiAccess.mayPushRules, false);
  assert.equal(doc.createdBy, "staff1");
  assert.equal(db.activity(out.partnerId)[0].type, "created");
});

test("the stored activation checklist follows the data", async () => {
  const db = createFakeDb();
  const { partnerId } = await upsertPartner(db, staff, { fields: newPartner });
  const missing = (d) => d.activationChecklist.filter((i) => !i.ok).map((i) => i.key);
  const first = missing(db.read(`partners/${partnerId}`));
  assert.ok(first.includes("dataVerified"));
  assert.ok(first.includes("contact"));
  assert.ok(first.includes("regulator"));

  await upsertPartner(db, staff, {
    partnerId,
    fields: { contacts: [{ name: "Ada", email: "ada@gateway.example" }] },
    markDataVerified: true,
  });
  const after = missing(db.read(`partners/${partnerId}`));
  assert.equal(after.includes("dataVerified"), false);
  assert.equal(after.includes("contact"), false);
});

test("a duplicate name is refused instead of overwriting", async () => {
  const db = createFakeDb();
  await upsertPartner(db, staff, { fields: newPartner });
  await rejects(upsertPartner(db, staff, { fields: newPartner }), "already-exists");
});

test("bad input is reported as invalid-argument", async () => {
  const db = createFakeDb();
  await rejects(upsertPartner(db, staff, { fields: { name: "X" } }), "invalid-argument");
});

test("a client-supplied status is ignored, never stored", async () => {
  const db = createFakeDb();
  const out = await upsertPartner(db, staff, {
    fields: { ...newPartner, status: "active", dataVerified: true },
  });
  const doc = db.read(`partners/${out.partnerId}`);
  assert.equal(doc.status, "prospect");
  assert.equal(doc.dataVerified, false);
});

test("editing merges sections and never blanks server-owned fields", async () => {
  const db = createFakeDb({
    "partners/p": readyPartner({
      status: "negotiating",
      integration: { mode: "api", apiStatus: "ok", apiHosts: ["api.gateway.example"] },
    }),
  });
  await upsertPartner(db, staff, {
    partnerId: "p",
    fields: { integration: { mode: "webhook" }, nextAction: "Send MoU draft" },
  });
  const doc = db.read("partners/p");
  assert.equal(doc.integration.mode, "webhook");
  assert.equal(doc.integration.apiStatus, "ok");
  assert.deepEqual(doc.integration.apiHosts, ["api.gateway.example"]);
  assert.equal(doc.nextAction, "Send MoU draft");
  assert.equal(db.activity("p")[0].type, "edited");
});

test("editing an unknown partner is not-found", async () => {
  await rejects(upsertPartner(createFakeDb(), staff, { partnerId: "nope", fields: {} }), "not-found");
});

test("changing the name or category invalidates the data check", async () => {
  const db = createFakeDb({ "partners/p": readyPartner({ status: "negotiating" }) });
  await upsertPartner(db, staff, { partnerId: "p", fields: { name: "Gateway Ltd" } });
  assert.equal(db.read("partners/p").dataVerified, false);
});

test("changing the registration number clears the regulator check", async () => {
  const db = createFakeDb({ "partners/p": readyPartner({ status: "negotiating" }) });
  await upsertPartner(db, staff, {
    partnerId: "p",
    fields: { compliance: { regulatorNumber: "F999999999" } },
  });
  const c = db.read("partners/p").compliance;
  assert.equal(c.regulatorNumber, "F999999999");
  assert.equal(c.verifiedAt, null);
});

test("marking compliance checked needs a regulator and number", async () => {
  const db = createFakeDb({
    "partners/p": readyPartner({ status: "negotiating", compliance: {} }),
  });
  await rejects(
    upsertPartner(db, staff, { partnerId: "p", fields: {}, markComplianceVerified: true }),
    "failed-precondition"
  );
  await upsertPartner(db, staff, {
    partnerId: "p",
    fields: { compliance: { regulator: "OISC", regulatorNumber: "F1" } },
    markComplianceVerified: true,
  });
  const c = db.read("partners/p").compliance;
  assert.equal(c.verifiedBy, "staff1");
  assert.ok(c.verifiedAt);
});

test("staff cannot change the public face of an active partner; a super admin can", async () => {
  const db = createFakeDb({ "partners/p": readyPartner({ status: "active" }) });
  const edit = { publicProfile: { blurb: "New blurb for the listing." } };
  await rejects(upsertPartner(db, staff, { partnerId: "p", fields: edit }), "permission-denied");
  await upsertPartner(db, boss, { partnerId: "p", fields: edit });
  assert.equal(db.read("directoryListings/partner_p").blurb, "New blurb for the listing.");
});

test("resending unchanged public sections is not a public-face edit", async () => {
  const db = createFakeDb({ "partners/p": readyPartner({ status: "active" }) });
  await upsertPartner(db, staff, {
    partnerId: "p",
    fields: {
      nextAction: "Review in January",
      publicProfile: { enabled: true, blurb: "Visa guidance in Lagos.", area: "" },
      aiAccess: { citeDomains: ["gateway.example"], mayPushRules: true },
    },
  });
  assert.equal(db.read("partners/p").nextAction, "Review in January");
});

test("notes are trimmed, limited and logged", async () => {
  const db = createFakeDb({ "partners/p": readyPartner() });
  await rejects(addPartnerNote(db, staff, { partnerId: "p", text: "  " }), "invalid-argument");
  await rejects(
    addPartnerNote(db, staff, { partnerId: "p", text: "x".repeat(2001) }),
    "invalid-argument"
  );
  await addPartnerNote(db, staff, { partnerId: "p", text: " Called Ada " });
  const row = db.activity("p")[0];
  assert.equal(row.type, "note");
  assert.equal(row.text, "Called Ada");
  assert.equal(row.by, "staff1");
});

test("staff can negotiate; the move is logged with from and to", async () => {
  const db = createFakeDb({ "partners/p": readyPartner({ status: "prospect" }) });
  await setPartnerStatus(db, staff, { partnerId: "p", status: "contacted", note: "Emailed" });
  const doc = db.read("partners/p");
  assert.equal(doc.status, "contacted");
  assert.ok(doc.lastContactedAt);
  const row = db.activity("p")[0];
  assert.deepEqual([row.type, row.from, row.to, row.text], ["status_change", "prospect", "contacted", "Emailed"]);
});

test("skipping a pipeline step is refused", async () => {
  const db = createFakeDb({ "partners/p": readyPartner({ status: "prospect" }) });
  await rejects(setPartnerStatus(db, staff, { partnerId: "p", status: "agreed" }), "failed-precondition");
  assert.equal(db.read("partners/p").status, "prospect");
});

test("staff cannot activate, pause or end a partner", async () => {
  for (const [from, to] of [["integrating", "active"], ["active", "paused"], ["active", "ended"]]) {
    const db = createFakeDb({ "partners/p": readyPartner({ status: from }) });
    await rejects(setPartnerStatus(db, staff, { partnerId: "p", status: to }), "permission-denied");
    assert.equal(db.read("partners/p").status, from);
  }
});

test("activation is blocked until the checklist passes and changes nothing", async () => {
  const db = createFakeDb({
    "partners/p": readyPartner({ dataVerified: false }),
  });
  await rejects(setPartnerStatus(db, boss, { partnerId: "p", status: "active" }), "failed-precondition");
  assert.equal(db.read("partners/p").status, "integrating");
  assert.equal(db.read("directoryListings/partner_p"), undefined);
});

test("a super admin activates: listing, allowlist and status all update", async () => {
  const db = createFakeDb({ "partners/p": readyPartner() });
  const out = await setPartnerStatus(db, boss, { partnerId: "p", status: "active" });
  assert.equal(out.status, "active");
  assert.equal(db.read("partners/p").status, "active");
  assert.equal(db.read("partners/p").statusChangedBy, "boss1");
  assert.ok(db.read("directoryListings/partner_p"));
  const domains = db.read("config/aiAllowlist").domains;
  assert.ok(domains.includes("gateway.example"));
  assert.ok(domains.includes("gov.uk"));
});

test("pausing withdraws the listing and the partner's rules", async () => {
  const db = createFakeDb({
    "partners/p": readyPartner({ status: "active" }),
    "directoryListings/partner_p": { name: "Gateway" },
    "verifiedRules/r1": { partnerId: "p", status: "active" },
  });
  await setPartnerStatus(db, boss, { partnerId: "p", status: "paused" });
  assert.equal(db.read("partners/p").status, "paused");
  assert.equal(db.read("directoryListings/partner_p"), undefined);
  assert.equal(db.read("verifiedRules/r1").status, "suspended");
});

test("only a super admin can invite partner users, and only once agreed", async () => {
  const db = createFakeDb({
    "partners/p": readyPartner({ status: "agreed" }),
    "partners/early": readyPartner({ status: "negotiating" }),
  });
  await rejects(
    invitePartnerUser(db, staff, { partnerId: "p", email: "ada@gateway.example" }),
    "permission-denied"
  );
  await rejects(
    invitePartnerUser(db, boss, { partnerId: "early", email: "ada@gateway.example" }),
    "failed-precondition"
  );
  await rejects(invitePartnerUser(db, boss, { partnerId: "p", email: "not-an-email" }), "invalid-argument");
  await invitePartnerUser(db, boss, { partnerId: "p", email: " Ada@Gateway.example " });
  const invite = db.read("adminInvites/ada@gateway.example");
  assert.deepEqual([invite.role, invite.partnerId, invite.invitedByUid], ["partner", "p", "boss1"]);
});

test("a partner invite cannot overwrite a staff invite or another partner's", async () => {
  const db = createFakeDb({
    "partners/p": readyPartner({ status: "agreed" }),
    "adminInvites/staff@x.example": { role: "staff" },
    "adminInvites/other@x.example": { role: "partner", partnerId: "q" },
  });
  await rejects(invitePartnerUser(db, boss, { partnerId: "p", email: "staff@x.example" }), "already-exists");
  await rejects(invitePartnerUser(db, boss, { partnerId: "p", email: "other@x.example" }), "already-exists");
});

test("a partner user pushes rules only for the partner on their invite", async () => {
  const db = createFakeDb({
    "partners/p": readyPartner(),
    "adminInvites/ada@gateway.example": { role: "partner", partnerId: "p" },
  });
  const who = { isStaff: false, roles: ["partner"], email: "ada@gateway.example", emailVerified: true };
  assert.equal(await authorizePartnerRulePush(db, who), "p");
  assert.equal(await authorizePartnerRulePush(db, { ...who, requestedPartnerId: "p" }), "p");
  await rejects(authorizePartnerRulePush(db, { ...who, requestedPartnerId: "q" }), "permission-denied");
  await rejects(authorizePartnerRulePush(db, { ...who, emailVerified: false }), "permission-denied");
  await rejects(authorizePartnerRulePush(db, { ...who, roles: ["member"] }), "permission-denied");
  await rejects(
    authorizePartnerRulePush(db, { ...who, email: "stranger@x.example" }),
    "permission-denied"
  );
});

test("rule pushes need a live partner that opted in", async () => {
  const who = { isStaff: false, roles: ["partner"], email: "ada@gateway.example", emailVerified: true };
  const invite = { "adminInvites/ada@gateway.example": { role: "partner", partnerId: "p" } };
  for (const extra of [
    { status: "negotiating" },
    { status: "paused" },
    { aiAccess: { mayPushRules: false } },
  ]) {
    const db = createFakeDb({ ...invite, "partners/p": readyPartner(extra) });
    await rejects(authorizePartnerRulePush(db, who), "failed-precondition");
  }
});

test("staff must name the partner when pushing a rule", async () => {
  const db = createFakeDb({ "partners/p": readyPartner() });
  const who = { isStaff: true, roles: ["staff"], email: "s@x.example", emailVerified: true };
  await rejects(authorizePartnerRulePush(db, who), "invalid-argument");
  assert.equal(await authorizePartnerRulePush(db, { ...who, requestedPartnerId: "p" }), "p");
});
