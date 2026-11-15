/**
 * Smoke tests for partner rule id helper + price-jump wiring (no Firebase).
 */
const assert = require("assert");
const { partnerDocId } = require("../lib/partnerRules");
const { priceJumpRequiresHitl } = require("../lib/documentControl");

assert.strictEqual(
  partnerDocId("Acme Law!", "Consult Fee"),
  "partner_acme-law_consult-fee"
);
assert.strictEqual(priceJumpRequiresHitl(100, 120), true);
assert.strictEqual(priceJumpRequiresHitl(100, 110), false);
console.log("partnerRules tests OK");
