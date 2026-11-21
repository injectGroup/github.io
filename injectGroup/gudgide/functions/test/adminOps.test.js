const assert = require("node:assert/strict");
const test = require("node:test");
const { matchText, clusterIdFor } = require("../lib/keywordLayerA");
const { planStrike } = require("../lib/strikes");

test("keyword Layer A matches immigration problem phrases", () => {
  const hits = matchText("My biometric appointment keeps slipping");
  assert.ok(hits.some((h) => h.subCategoryId === "problem.immigration"));
});

test("keyword Layer A cluster id is stable", () => {
  assert.equal(
    clusterIdFor("problem.banking", "proof of address"),
    "problem.banking:proof-of-address"
  );
});

test("planStrike still increments toward ban", () => {
  const plan = planStrike({ banStrikes: 2 }, Date.now(), "contact_exfiltration");
  assert.equal(plan.counted, true);
  assert.equal(plan.strikeCount, 3);
  assert.equal(plan.banned, true);
});

const { ASSIGNABLE_ADMIN_PRIVILEGES } = require("../lib/adminOps");

test("assignable admin privileges include customers and split PII", () => {
  assert.ok(ASSIGNABLE_ADMIN_PRIVILEGES.includes("customers"));
  assert.ok(ASSIGNABLE_ADMIN_PRIVILEGES.includes("customerContactPii"));
  assert.ok(ASSIGNABLE_ADMIN_PRIVILEGES.includes("customerIdentityPii"));
  assert.equal(ASSIGNABLE_ADMIN_PRIVILEGES.includes("customerPii"), false);
  assert.ok(ASSIGNABLE_ADMIN_PRIVILEGES.includes("safety"));
  assert.equal(ASSIGNABLE_ADMIN_PRIVILEGES.includes("ops"), false);
});
