const test = require("node:test");
const assert = require("node:assert/strict");
const {
  STATUSES,
  TRANSITIONS,
  canTransition,
  activationChecklist,
  evaluateTransition,
} = require("../lib/partnerStatus");

const readyPartner = (extra = {}) => ({
  category: "community_hub",
  relationship: "partner",
  dataVerified: true,
  contacts: [{ name: "Ada", email: "ada@example.org" }],
  agreement: { type: "referral", signedAt: "2026-11-01T00:00:00.000Z" },
  publicProfile: { enabled: false },
  ...extra,
});

test("every status has a transition entry and every target is a known status", () => {
  for (const status of STATUSES) assert.ok(status in TRANSITIONS, status);
  for (const targets of Object.values(TRANSITIONS)) {
    for (const t of targets) assert.ok(STATUSES.includes(t), t);
  }
});

test("the pipeline moves forward one stage at a time", () => {
  assert.equal(canTransition("prospect", "contacted"), true);
  assert.equal(canTransition("contacted", "negotiating"), true);
  assert.equal(canTransition("negotiating", "agreed"), true);
  assert.equal(canTransition("prospect", "active"), false);
  assert.equal(canTransition("contacted", "agreed"), false);
});

test("a manual partner can go from agreed straight to active", () => {
  assert.equal(canTransition("agreed", "active"), true);
  assert.equal(canTransition("agreed", "integrating"), true);
});

test("ended is terminal and declined can be reopened", () => {
  assert.deepEqual(TRANSITIONS.ended, []);
  assert.equal(canTransition("declined", "prospect"), true);
});

test("staff can move a partner up to agreed and decline it", () => {
  for (const [from, to] of [
    ["prospect", "contacted"],
    ["contacted", "negotiating"],
    ["negotiating", "agreed"],
    ["negotiating", "declined"],
  ]) {
    assert.deepEqual(evaluateTransition({ from, to, isSuperAdmin: false, partner: {} }), {
      ok: true,
    });
  }
});

test("only a super admin can activate, pause or end", () => {
  for (const [from, to] of [
    ["agreed", "active"],
    ["active", "paused"],
    ["active", "ended"],
  ]) {
    const result = evaluateTransition({
      from,
      to,
      isSuperAdmin: false,
      partner: readyPartner(),
    });
    assert.equal(result.ok, false);
    assert.equal(result.code, "permission-denied");
  }
});

test("a super admin can activate a partner that passes the checklist", () => {
  const result = evaluateTransition({
    from: "agreed",
    to: "active",
    isSuperAdmin: true,
    partner: readyPartner(),
  });
  assert.deepEqual(result, { ok: true });
});

test("activation lists what is missing", () => {
  const result = evaluateTransition({
    from: "agreed",
    to: "active",
    isSuperAdmin: true,
    partner: readyPartner({ dataVerified: false, contacts: [] }),
  });
  assert.equal(result.ok, false);
  assert.equal(result.code, "failed-precondition");
  assert.equal(result.missing.length, 2);
});

test("an adviser needs a regulator, number and check date before going live", () => {
  const adviser = readyPartner({ category: "immigration_adviser" });
  const before = activationChecklist(adviser).find((i) => i.key === "regulator");
  assert.equal(before.ok, false);
  const after = activationChecklist({
    ...adviser,
    compliance: {
      regulator: "OISC",
      regulatorNumber: "F200000000",
      verifiedAt: "2026-11-02T00:00:00.000Z",
    },
  }).find((i) => i.key === "regulator");
  assert.equal(after.ok, true);
});

test("a competitor or policy context entry can never be activated", () => {
  for (const relationship of ["competitor", "context"]) {
    const result = evaluateTransition({
      from: "agreed",
      to: "active",
      isSuperAdmin: true,
      partner: readyPartner({ relationship }),
    });
    assert.equal(result.ok, false);
  }
});

test("a public listing needs a written description", () => {
  const draft = readyPartner({ publicProfile: { enabled: true, blurb: "Too short" } });
  assert.equal(activationChecklist(draft).find((i) => i.key === "publicBlurb").ok, false);
  const written = readyPartner({
    publicProfile: { enabled: true, blurb: "Free first-contact guidance for new arrivals." },
  });
  assert.equal(activationChecklist(written).find((i) => i.key === "publicBlurb").ok, true);
});

test("a listed resource does not need a signed agreement", () => {
  const items = activationChecklist(readyPartner({ relationship: "listed_resource", agreement: {} }));
  assert.equal(items.some((i) => i.key === "agreement"), false);
});

test("unknown statuses are rejected", () => {
  const result = evaluateTransition({
    from: "prospect",
    to: "banana",
    isSuperAdmin: true,
    partner: {},
  });
  assert.equal(result.code, "invalid-argument");
});
