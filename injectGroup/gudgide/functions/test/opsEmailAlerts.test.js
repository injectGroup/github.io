const test = require("node:test");
const assert = require("node:assert/strict");
const {
  CATEGORIES,
  resolveOpsEmailCategory,
  shouldSendOpsEmail,
} = require("../lib/opsEmailAlerts");

function fakeDb(prefs) {
  return {
    collection(name) {
      assert.equal(name, "config");
      return {
        doc(id) {
          assert.equal(id, "opsEmailAlerts");
          return {
            get: async () => ({
              exists: prefs != null,
              data: () => (prefs == null ? undefined : { ...prefs }),
            }),
          };
        },
      };
    },
  };
}

test("category catalog covers the Staff profile switches", () => {
  assert.deepEqual(
    [...CATEGORIES].sort(),
    [
      "deletion",
      "escalation",
      "feedback",
      "knowledge",
      "moderation",
      "payment",
      "reports",
      "signup",
    ].sort()
  );
});

test("resolveOpsEmailCategory maps kinds and corpus reasons", () => {
  assert.equal(resolveOpsEmailCategory({ kind: "escalation" }), "escalation");
  assert.equal(
    resolveOpsEmailCategory({
      kind: "escalation",
      reason: "corpus_change_tier1",
    }),
    "knowledge"
  );
  assert.equal(resolveOpsEmailCategory({ kind: "moderation" }), "moderation");
  assert.equal(resolveOpsEmailCategory({ kind: "ai_reply_report" }), "reports");
  assert.equal(resolveOpsEmailCategory({ kind: "member_report" }), "reports");
  assert.equal(resolveOpsEmailCategory({ kind: "feedback" }), "feedback");
  assert.equal(resolveOpsEmailCategory({ kind: "email_operators" }), "feedback");
  assert.equal(resolveOpsEmailCategory("payment"), "payment");
  assert.equal(resolveOpsEmailCategory("signup"), "signup");
  assert.equal(resolveOpsEmailCategory("deletion"), "deletion");
});

test("shouldSendOpsEmail defaults ON when config is missing", async () => {
  assert.equal(await shouldSendOpsEmail(fakeDb(null), "escalation"), true);
});

test("shouldSendOpsEmail defaults ON when a key is missing", async () => {
  assert.equal(
    await shouldSendOpsEmail(fakeDb({ moderation: false }), "escalation"),
    true
  );
});

test("shouldSendOpsEmail respects explicit false", async () => {
  assert.equal(
    await shouldSendOpsEmail(fakeDb({ reports: false }), {
      kind: "ai_reply_report",
    }),
    false
  );
  assert.equal(
    await shouldSendOpsEmail(fakeDb({ reports: true }), {
      kind: "member_report",
    }),
    true
  );
});
