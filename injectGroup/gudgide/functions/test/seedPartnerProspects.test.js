const test = require("node:test");
const assert = require("node:assert/strict");
const { PROSPECTS, seedProspects } = require("../scripts/seedPartnerProspects");
const { normalizePartnerInput, partnerSlug } = require("../lib/partners");
const { createFakeDb } = require("./support/fakeFirestore");

test("every researched organisation passes the same validation as the admin form", () => {
  for (const p of PROSPECTS) {
    const result = normalizePartnerInput(p, { create: true });
    assert.equal(result.ok, true, `${p.name}: ${result.errors.join("; ")}`);
  }
});

test("each organisation gets its own record id", () => {
  const ids = PROSPECTS.map((p) => partnerSlug(p.name));
  assert.equal(new Set(ids).size, ids.length);
  assert.ok(ids.every((id) => id.length > 1));
});

test("competitors and policy context are never marked as partners or listed resources", () => {
  const reference = PROSPECTS.filter((p) => ["competitor", "context"].includes(p.relationship));
  assert.ok(reference.length >= 5);
  for (const p of reference) {
    assert.ok(["tech", "government"].includes(p.category), p.name);
  }
});

test("no seeded record carries an email, a status or a verification claim", () => {
  for (const p of PROSPECTS) {
    for (const c of p.contacts || []) assert.equal(c.email, undefined, p.name);
    assert.equal("status" in p, false, p.name);
    assert.equal("dataVerified" in p, false, p.name);
    assert.equal("publicProfile" in p, false, p.name);
  }
});

test("a dry run writes nothing", async () => {
  const db = createFakeDb();
  const out = await seedProspects(db, { apply: false });
  assert.equal(out.created.length, PROSPECTS.length);
  assert.equal(db.docs.size, 0);
});

test("applying creates unverified prospects with a note, and re-running skips them", async () => {
  const db = createFakeDb();
  const first = await seedProspects(db, { apply: true });
  assert.equal(first.created.length, PROSPECTS.length);
  assert.equal(first.failed.length, 0);

  const gateway = db.read("partners/gateway-immigration-services");
  assert.equal(gateway.status, "prospect");
  assert.equal(gateway.dataVerified, false);
  assert.equal(gateway.publicProfile.enabled, false);
  assert.match(gateway.nextAction, /Verify/);
  assert.ok(db.activity("gateway-immigration-services").some((a) => a.type === "note"));
  assert.equal(
    db.docs.has("directoryListings/partner_gateway-immigration-services"),
    false,
    "seeding must never publish a listing"
  );

  const second = await seedProspects(db, { apply: true });
  assert.equal(second.created.length, 0);
  assert.equal(second.skipped.length, PROSPECTS.length);
});

test("an existing record is left exactly as staff changed it", async () => {
  const id = partnerSlug(PROSPECTS[0].name);
  const db = createFakeDb({ [`partners/${id}`]: { name: "Edited by staff", status: "negotiating" } });
  await seedProspects(db, { apply: true });
  assert.equal(db.read(`partners/${id}`).name, "Edited by staff");
  assert.equal(db.read(`partners/${id}`).status, "negotiating");
});
