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
