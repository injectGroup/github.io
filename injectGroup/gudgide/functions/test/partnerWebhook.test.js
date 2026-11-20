const test = require("node:test");
const assert = require("node:assert/strict");
const { signPayload, handlePartnerWebhook } = require("../lib/partnerWebhook");
const { createFakeDb } = require("./support/fakeFirestore");

const now = new Date("2026-11-20T12:00:00Z");
const nowSeconds = Math.floor(now.getTime() / 1000);
const SECRET = "whsec_test";

const livePartner = (extra = {}) => ({
  status: "active",
  integration: { mode: "webhook", secretRef: "partner-gateway-hook" },
  aiAccess: { mayPushRules: true },
  ...extra,
});

function setup(partnerDoc = livePartner()) {
  const db = createFakeDb(partnerDoc ? { "partners/p": partnerDoc } : {});
  const calls = [];
  const deps = {
    now,
    readSecret: async () => SECRET,
    upsertRule: async (_db, opts) => {
      calls.push(opts);
      return { ok: true, documentId: "partner_p_fee", status: "active" };
    },
  };
  return { db, calls, deps };
}

function signed(body, { timestamp = String(nowSeconds), secret = SECRET, partnerId = "p" } = {}) {
  const rawBody = JSON.stringify(body);
  return { partnerId, timestamp, rawBody, signature: signPayload(secret, timestamp, rawBody) };
}

const rule = { ruleKey: "fee", value: 120, summary: "Fee is 120", sourceUrl: "https://gateway.example/fees" };

test("a correctly signed request upserts the rule as that partner", async () => {
  const { db, calls, deps } = setup();
  const res = await handlePartnerWebhook(db, signed(rule), deps);
  assert.equal(res.status, 200);
  assert.deepEqual(res.body, { ok: true, documentId: "partner_p_fee", status: "active" });
  assert.equal(calls[0].partnerId, "p");
  assert.equal(calls[0].ruleKey, "fee");
  assert.equal(calls[0].changedBy, "webhook:p");
});

test("a wrong signature, secret or tampered body is 401 and writes nothing", async () => {
  const { db, calls, deps } = setup();
  const good = signed(rule);
  for (const req of [
    { ...good, signature: "sha256=deadbeef" },
    { ...good, signature: "" },
    signed(rule, { secret: "other" }),
    { ...good, rawBody: JSON.stringify({ ...rule, value: 1 }) },
  ]) {
    assert.equal((await handlePartnerWebhook(db, req, deps)).status, 401);
  }
  assert.equal(calls.length, 0);
});

test("stale or future timestamps are rejected", async () => {
  const { db, calls, deps } = setup();
  for (const timestamp of [String(nowSeconds - 301), String(nowSeconds + 301), "abc", ""]) {
    const res = await handlePartnerWebhook(db, signed(rule, { timestamp }), deps);
    assert.equal(res.status, 401, timestamp);
  }
  const edge = await handlePartnerWebhook(db, signed(rule, { timestamp: String(nowSeconds - 299) }), deps);
  assert.equal(edge.status, 200);
  assert.equal(calls.length, 1);
});

test("partners that are not live, opted in, or in webhook mode all get the same 401", async () => {
  for (const doc of [
    null,
    livePartner({ status: "negotiating" }),
    livePartner({ status: "paused" }),
    livePartner({ aiAccess: { mayPushRules: false } }),
    livePartner({ integration: { mode: "api", secretRef: "partner-gateway-hook" } }),
    livePartner({ integration: { mode: "webhook" } }),
  ]) {
    const { db, calls, deps } = setup(doc);
    const res = await handlePartnerWebhook(db, signed(rule), deps);
    assert.deepEqual(res, { status: 401, body: { error: "unauthorized" } });
    assert.equal(calls.length, 0);
  }
});

test("an unreadable secret is 401, not a leak", async () => {
  const { db, deps } = setup();
  const res = await handlePartnerWebhook(db, signed(rule), {
    ...deps,
    readSecret: async () => {
      throw new Error("denied");
    },
  });
  assert.equal(res.status, 401);
});

test("oversized or id-less requests are 400 before any lookup", async () => {
  const { db, deps } = setup();
  assert.equal((await handlePartnerWebhook(db, { ...signed(rule), partnerId: "" }, deps)).status, 400);
  const big = signed({ ...rule, summary: "x".repeat(25_000) });
  assert.equal((await handlePartnerWebhook(db, big, deps)).status, 400);
});

test("signed but invalid JSON or invalid rule data is 400", async () => {
  const { db, deps } = setup();
  const rawBody = "{not json";
  const timestamp = String(nowSeconds);
  const bad = { partnerId: "p", timestamp, rawBody, signature: signPayload(SECRET, timestamp, rawBody) };
  assert.equal((await handlePartnerWebhook(db, bad, deps)).status, 400);

  const res = await handlePartnerWebhook(db, signed(rule), {
    ...deps,
    upsertRule: async () => {
      const err = new Error("ruleKey required");
      err.code = "invalid-argument";
      throw err;
    },
  });
  assert.deepEqual(res, { status: 400, body: { error: "ruleKey required" } });
});
