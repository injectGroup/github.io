const test = require("node:test");
const assert = require("node:assert/strict");
const { PartnerError } = require("../lib/partnerCrm");
const { isPrivateAddress, resolveTarget, classify, testConnection } = require("../lib/partnerConnection");
const { createFakeDb } = require("./support/fakeFirestore");

const rejects = (promise, code) =>
  assert.rejects(promise, (e) => e instanceof PartnerError && e.code === code);

const partner = (integration = {}) => ({
  name: "Gateway",
  integration: {
    mode: "api",
    healthUrl: "https://api.gateway.example/health",
    apiHosts: ["api.gateway.example"],
    secretRef: "partner-gateway-key",
    apiStatus: "not_started",
    ...integration,
  },
});

test("private, loopback, link-local and metadata addresses are blocked", () => {
  for (const ip of [
    "127.0.0.1",
    "10.1.2.3",
    "172.16.0.1",
    "172.31.255.255",
    "192.168.1.1",
    "169.254.169.254",
    "100.64.0.1",
    "0.0.0.0",
    "224.0.0.1",
    "::1",
    "fe80::1",
    "fd00::1",
    "::ffff:10.0.0.1",
    "not-an-ip",
  ]) {
    assert.equal(isPrivateAddress(ip), true, ip);
  }
});

test("public addresses are allowed", () => {
  for (const ip of ["8.8.8.8", "172.32.0.1", "100.63.0.1", "2606:4700:4700::1111"]) {
    assert.equal(isPrivateAddress(ip), false, ip);
  }
});

test("the target must be https, on the listed host, on the default port", () => {
  assert.equal(resolveTarget(partner()).url.hostname, "api.gateway.example");
  const bad = [
    { mode: "webhook" },
    { healthUrl: "" },
    { secretRef: "" },
    { healthUrl: "http://api.gateway.example/health" },
    { healthUrl: "https://other.example/health" },
    { healthUrl: "https://api.gateway.example:8443/health" },
    { healthUrl: "https://user:pw@api.gateway.example/health" },
    { healthUrl: "https://169.254.169.254/latest", apiHosts: ["api.gateway.example"] },
  ];
  for (const override of bad) {
    assert.throws(() => resolveTarget(partner(override)), PartnerError, JSON.stringify(override));
  }
});

test("status codes map to simple states", () => {
  assert.equal(classify(204).apiStatus, "ok");
  assert.equal(classify(401).apiStatus, "auth_failed");
  assert.equal(classify(403).apiStatus, "auth_failed");
  assert.equal(classify(302).apiStatus, "error");
  assert.equal(classify(500).apiStatus, "error");
});

test("a good check sends the secret as a bearer token and records only the outcome", async () => {
  const db = createFakeDb({ "partners/p": partner() });
  let seen;
  const out = await testConnection(
    db,
    { uid: "staff1" },
    { partnerId: "p" },
    {
      readSecret: async (name) => {
        assert.equal(name, "partner-gateway-key");
        return "s3cret";
      },
      request: async (req) => {
        seen = req;
        return { statusCode: 200 };
      },
      now: new Date("2026-11-20T12:00:00Z"),
    }
  );
  assert.equal(out.apiStatus, "ok");
  assert.equal(seen.url.hostname, "api.gateway.example");
  assert.equal(seen.headers.Authorization, "Bearer s3cret");
  const doc = db.read("partners/p");
  assert.equal(doc.integration.apiStatus, "ok");
  assert.equal(doc.integration.secretRef, "partner-gateway-key");
  assert.equal(JSON.stringify(doc).includes("s3cret"), false);
  assert.equal(JSON.stringify(db.activity("p")).includes("s3cret"), false);
});

test("a rejected key is recorded as auth_failed", async () => {
  const db = createFakeDb({ "partners/p": partner() });
  const out = await testConnection(db, { uid: "s" }, { partnerId: "p" }, {
    readSecret: async () => "k",
    request: async () => ({ statusCode: 401 }),
  });
  assert.equal(out.apiStatus, "auth_failed");
  assert.equal(db.read("partners/p").integration.apiStatus, "auth_failed");
});

test("network failures and blocked addresses become an error state, not a crash", async () => {
  for (const [message, expected] of [
    ["blocked_address", /non-public/],
    ["timeout", /Timed out/],
    ["ECONNREFUSED", /Could not connect/],
  ]) {
    const db = createFakeDb({ "partners/p": partner() });
    const out = await testConnection(db, { uid: "s" }, { partnerId: "p" }, {
      readSecret: async () => "k",
      request: async () => {
        throw new Error(message);
      },
    });
    assert.equal(out.apiStatus, "error");
    assert.match(out.detail, expected);
  }
});

test("a missing secret gives an actionable message and makes no request", async () => {
  const db = createFakeDb({ "partners/p": partner() });
  let called = false;
  await rejects(
    testConnection(db, { uid: "s" }, { partnerId: "p" }, {
      readSecret: async () => {
        throw new Error("NOT_FOUND");
      },
      request: async () => {
        called = true;
        return { statusCode: 200 };
      },
    }),
    "failed-precondition"
  );
  assert.equal(called, false);
});

test("unknown partner and missing id are reported", async () => {
  const deps = { readSecret: async () => "k", request: async () => ({ statusCode: 200 }) };
  await rejects(testConnection(createFakeDb(), { uid: "s" }, { partnerId: "nope" }, deps), "not-found");
  await rejects(testConnection(createFakeDb(), { uid: "s" }, {}, deps), "invalid-argument");
});
