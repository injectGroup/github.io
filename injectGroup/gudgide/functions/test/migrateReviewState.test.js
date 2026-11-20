const test = require("node:test");
const assert = require("node:assert/strict");
const { reviewStatePatch } = require("../scripts/migrateReviewState");

test("a Tier 1 document stuck on pending_review is moved back to active", () => {
  assert.deepEqual(
    reviewStatePatch({ status: "pending_review", pendingContentHash: "abc" }),
    { status: "active", reviewState: "pending" }
  );
});

test("documents that are already active are left alone", () => {
  assert.equal(reviewStatePatch({ status: "active" }), null);
  assert.equal(reviewStatePatch(null), null);
});

test("partner price-jump holds stay pending_review on purpose", () => {
  assert.equal(
    reviewStatePatch({
      status: "pending_review",
      partnerId: "acme",
      pendingContentHash: "abc",
    }),
    null
  );
});

test("pending_review without a pending change is not migrated blindly", () => {
  assert.equal(reviewStatePatch({ status: "pending_review" }), null);
});
