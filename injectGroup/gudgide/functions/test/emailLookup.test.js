const test = require("node:test");
const assert = require("node:assert/strict");
const {
  LOOKUP_LIMITS,
  lookupEmailRegistered,
} = require("../lib/emailLookup");

const NOW = Date.parse("2026-11-20T10:00:00Z");

/** Minimal Firestore stand-in: collections of docs plus transactions. */
function fakeDb() {
  const docs = new Map();
  return {
    collection: (name) => ({
      doc: (id) => ({ path: `${name}/${id}` }),
    }),
    runTransaction: async (fn) =>
      fn({
        get: async (ref) => ({
          exists: docs.has(ref.path),
          data: () => docs.get(ref.path),
        }),
        set: (ref, value) => docs.set(ref.path, value),
      }),
  };
}

function authKnowing(...emails) {
  return {
    getUserByEmail: async (email) => {
      if (emails.includes(email)) return { uid: "u1" };
      const err = new Error("no user");
      err.code = "auth/user-not-found";
      throw err;
    },
  };
}

function deps(overrides = {}) {
  return {
    db: fakeDb(),
    auth: authKnowing("ada@example.com"),
    email: "ada@example.com",
    ip: "203.0.113.7",
    nowMs: NOW,
    ...overrides,
  };
}

test("reports a known address as registered", async () => {
  assert.equal(await lookupEmailRegistered(deps()), "registered");
});

test("reports an unknown address as not registered", async () => {
  assert.equal(
    await lookupEmailRegistered(deps({ email: "new@example.com" })),
    "not_registered"
  );
});

test("lookup failures other than user-not-found propagate", async () => {
  const auth = {
    getUserByEmail: async () => {
      const err = new Error("backend down");
      err.code = "auth/internal-error";
      throw err;
    },
  };
  await assert.rejects(lookupEmailRegistered(deps({ auth })), /backend down/);
});

test("a flood from one IP is throttled and never reaches Auth", async () => {
  const shared = deps();
  let authCalls = 0;
  shared.auth = {
    getUserByEmail: async (email) => {
      authCalls += 1;
      return authKnowing("ada@example.com").getUserByEmail(email);
    },
  };
  for (let i = 0; i < LOOKUP_LIMITS.ipPerHour; i += 1) {
    assert.equal(await lookupEmailRegistered(shared), "registered");
  }
  assert.equal(await lookupEmailRegistered(shared), "ip_throttled");
  assert.equal(authCalls, LOOKUP_LIMITS.ipPerHour);
});

test("the throttle is per IP and resets after the window", async () => {
  const shared = deps();
  for (let i = 0; i < LOOKUP_LIMITS.ipPerHour; i += 1) {
    await lookupEmailRegistered(shared);
  }
  assert.equal(
    await lookupEmailRegistered({ ...shared, ip: "198.51.100.9" }),
    "registered"
  );
  assert.equal(
    await lookupEmailRegistered({
      ...shared,
      nowMs: NOW + LOOKUP_LIMITS.windowMs + 1,
    }),
    "registered"
  );
});
