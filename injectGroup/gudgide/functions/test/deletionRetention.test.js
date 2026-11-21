const assert = require("node:assert/strict");
const test = require("node:test");

/**
 * Lightweight stubs for cancel / dismiss status contracts used by Admin
 * Deletions (no Firestore emulator — pure shape checks against helpers).
 */
const { requestPiiRedaction } = require("../lib/accountDeletion");

test("requestPiiRedaction drops contact identity fields only", () => {
  const patch = requestPiiRedaction();
  assert.ok("email" in patch);
  assert.ok("fullLegalName" in patch);
  assert.ok("phone" in patch);
  assert.ok("reasonDetail" in patch);
  assert.equal("uid" in patch, false);
  assert.equal("reasonCode" in patch, false);
});

test("adminOps exports dismiss and retention cancel", () => {
  const adminOps = require("../lib/adminOps");
  assert.equal(typeof adminOps.dismissDeletionRequest, "function");
  assert.equal(typeof adminOps.cancelDeletionConvincedToStay, "function");
  assert.equal(typeof adminOps.markDeletionContacted, "function");
});
