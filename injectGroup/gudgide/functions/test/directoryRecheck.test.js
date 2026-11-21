const test = require("node:test");
const assert = require("node:assert/strict");
const {
  hostAllowed,
  contentHash,
  recheckDirectoryListings,
} = require("../lib/directoryRecheck");

test("hostAllowed accepts GOV.UK and rejects random hosts", () => {
  assert.equal(hostAllowed("https://www.gov.uk/find-an-immigration-adviser"), true);
  assert.equal(hostAllowed("https://evil.example/phish"), false);
});

test("contentHash is stable for the same body", () => {
  assert.equal(contentHash("abc"), contentHash("abc"));
  assert.notEqual(contentHash("abc"), contentHash("abd"));
});

test("recheckDirectoryListings marks pending when hash changes", async () => {
  const writes = [];
  const docs = [
    {
      id: "uk-ess-oisc",
      data: () => ({
        sourceUrl: "https://www.gov.uk/find-an-immigration-adviser",
        sourceContentHash: "old",
        verificationStatus: "verified",
      }),
      ref: {
        set: async (payload) => {
          writes.push(payload);
        },
      },
    },
  ];
  const db = {
    collection: () => ({
      where: () => ({
        limit: () => ({
          get: async () => ({ docs, size: docs.length }),
        }),
      }),
      limit: () => ({
        get: async () => ({ docs, size: docs.length }),
      }),
    }),
  };
  const summary = await recheckDirectoryListings(db, {
    fetchImpl: async () => "<html>new body</html>",
  });
  assert.equal(summary.pending, 1);
  assert.equal(writes[0].verificationStatus, "pending_review");
});
