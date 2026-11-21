const test = require("node:test");
const assert = require("node:assert/strict");
const { RIGHTS_TYPES, DEFAULT_RECIPIENTS } = require("../lib/accountRights");

test("rights types cover Art 15–22 style minimum set", () => {
  for (const t of [
    "access",
    "portability",
    "rectification",
    "erasure",
    "restriction",
    "objection",
    "automated_review",
    "complaint",
  ]) {
    assert.equal(RIGHTS_TYPES.has(t), true, t);
  }
});

test("Art 19 default recipients include Firebase and Vertex", () => {
  const ids = DEFAULT_RECIPIENTS.map((r) => r.id);
  assert.ok(ids.includes("google_firebase"));
  assert.ok(ids.includes("google_vertex"));
});
