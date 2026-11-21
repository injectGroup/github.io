const test = require("node:test");
const assert = require("node:assert/strict");
const {
  buildListing,
  computeAllowlist,
  applyActivation,
  applyDeactivation,
} = require("../lib/partnerActivation");
const { DEFAULT_ALLOWLIST_DOMAINS } = require("../lib/corpus");
const { createFakeDb } = require("./support/fakeFirestore");

const partner = (extra = {}) => ({
  name: "Gateway Immigration",
  category: "immigration_adviser",
  corridor: "NG",
  hubs: ["LOS"],
  publicProfile: { enabled: true, blurb: "Visa guidance from a Lagos office.", area: "Lagos" },
  aiAccess: { citeDomains: ["gateway.example"], mayPushRules: false },
  ...extra,
});

test("first allowlist write keeps the defaults so gov.uk is never dropped", () => {
  const next = computeAllowlist(undefined, "gateway", ["gateway.example"]);
  for (const d of DEFAULT_ALLOWLIST_DOMAINS) assert.ok(next.domains.includes(d), d);
  assert.ok(next.domains.includes("gateway.example"));
  assert.deepEqual(next.partnerDomains, { gateway: ["gateway.example"] });
});

test("hand-added domains survive partner changes", () => {
  const existing = { domains: [...DEFAULT_ALLOWLIST_DOMAINS, "manual.example"] };
  const added = computeAllowlist(existing, "gateway", ["gateway.example"]);
  assert.ok(added.domains.includes("manual.example"));
  const removed = computeAllowlist(
    { domains: added.domains, partnerDomains: added.partnerDomains },
    "gateway",
    []
  );
  assert.ok(removed.domains.includes("manual.example"));
  assert.equal(removed.domains.includes("gateway.example"), false);
  assert.deepEqual(removed.partnerDomains, {});
});

test("a domain two partners share stays until both are gone", () => {
  const a = computeAllowlist(undefined, "a", ["shared.example"]);
  const ab = computeAllowlist(a, "b", ["shared.example"]);
  const withoutA = computeAllowlist(ab, "a", []);
  assert.ok(withoutA.domains.includes("shared.example"));
  const withoutBoth = computeAllowlist(withoutA, "b", []);
  assert.equal(withoutBoth.domains.includes("shared.example"), false);
});

test("a partner that cites a default domain cannot remove the default", () => {
  const withGov = computeAllowlist(undefined, "a", ["gov.uk"]);
  const removed = computeAllowlist(withGov, "a", []);
  assert.ok(removed.domains.includes("gov.uk"));
});

test("the listing maps CRM fields to what Discover filters on", () => {
  const listing = buildListing("gateway", partner(), new Date("2026-11-20T00:00:00Z"));
  assert.equal(listing.name, "Gateway Immigration");
  assert.equal(listing.category, "Legal");
  assert.equal(listing.layer, "near_me");
  assert.equal(listing.corridor, "NG");
  assert.equal(listing.hub, "LOS");
  assert.equal(listing.area, "Lagos");
  assert.equal(listing.partnerId, "gateway");
  assert.equal(buildListing("x", partner({ corridor: "BOTH" })).corridor, "UK");
});

test("activation publishes the listing and merges allowed domains", async () => {
  const db = createFakeDb();
  await applyActivation(db, "gateway", partner());
  const listing = db.read("directoryListings/partner_gateway");
  assert.equal(listing.name, "Gateway Immigration");
  const allowlist = db.read("config/aiAllowlist");
  assert.ok(allowlist.domains.includes("gov.uk"));
  assert.ok(allowlist.domains.includes("gateway.example"));
});

test("activation without a public profile leaves no listing", async () => {
  const db = createFakeDb({ "directoryListings/partner_gateway": { name: "Old" } });
  await applyActivation(db, "gateway", partner({ publicProfile: { enabled: false } }));
  assert.equal(db.read("directoryListings/partner_gateway"), undefined);
});

test("pause takes the listing and domains down and suspends only active rules", async () => {
  const db = createFakeDb({
    "directoryListings/partner_gateway": { name: "Gateway" },
    "config/aiAllowlist": computeAllowlist(undefined, "gateway", ["gateway.example"]),
    "verifiedRules/partner_gateway_fee": { partnerId: "gateway", status: "active" },
    "verifiedRules/partner_gateway_old": { partnerId: "gateway", status: "pending_review" },
    "verifiedRules/other_rule": { partnerId: "other", status: "active" },
  });
  await applyDeactivation(db, "gateway");
  assert.equal(db.read("directoryListings/partner_gateway"), undefined);
  assert.equal(db.read("config/aiAllowlist").domains.includes("gateway.example"), false);
  assert.equal(db.read("verifiedRules/partner_gateway_fee").status, "suspended");
  assert.equal(db.read("verifiedRules/partner_gateway_old").status, "pending_review");
  assert.equal(db.read("verifiedRules/other_rule").status, "active");
});

test("reactivation resumes only rules this code suspended", async () => {
  const db = createFakeDb({
    "verifiedRules/paused": {
      partnerId: "gateway",
      status: "suspended",
      suspendedReason: "partner_paused",
    },
    "verifiedRules/held": {
      partnerId: "gateway",
      status: "suspended",
      suspendedReason: "manual_hold",
    },
  });
  await applyActivation(db, "gateway", partner());
  const resumed = db.read("verifiedRules/paused");
  assert.equal(resumed.status, "active");
  assert.equal("suspendedReason" in resumed, false);
  assert.equal(db.read("verifiedRules/held").status, "suspended");
});
