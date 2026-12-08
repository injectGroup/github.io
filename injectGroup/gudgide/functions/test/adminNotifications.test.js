const test = require("node:test");
const assert = require("node:assert/strict");
const { createAdminNotification } = require("../lib/adminNotifications");

function fakeDb() {
  const docs = new Map();
  return {
    docs,
    collection(name) {
      assert.equal(name, "adminNotifications");
      return {
        doc: (id) => {
          const docId = id || `auto_${docs.size + 1}`;
          return {
            id: docId,
            get: async () => ({
              exists: docs.has(docId),
              data: () => docs.get(docId),
            }),
            set: async (row) => {
              docs.set(docId, row);
            },
          };
        },
      };
    },
  };
}

test("createAdminNotification writes a staff alert with deepLink", async () => {
  const db = fakeDb();
  const result = await createAdminNotification(db, {
    type: "ai_reply_report",
    title: "AI reply reported",
    body: "offensive · sample",
    deepLink: "admin.safety.reports",
    sourceId: "report_ai_u1_abc",
  });
  assert.equal(result.ok, true);
  assert.equal(db.docs.size, 1);
  const row = [...db.docs.values()][0];
  assert.equal(row.type, "ai_reply_report");
  assert.equal(row.category, "reports");
  assert.equal(row.deepLink, "admin.safety.reports");
  assert.equal(row.audience, "staff");
});

test("createAdminNotification is idempotent on type+sourceId", async () => {
  const db = fakeDb();
  const opts = {
    type: "moderation_flag",
    title: "Keyword safety flag",
    body: "Safety · phrase",
    deepLink: "admin.safety.flags",
    sourceId: "flag_abc",
  };
  const first = await createAdminNotification(db, opts);
  const second = await createAdminNotification(db, opts);
  assert.equal(first.ok, true);
  assert.equal(second.skipped, "duplicate");
  assert.equal(db.docs.size, 1);
});

test("createAdminNotification stores documentId for Knowledge reviews", async () => {
  const db = fakeDb();
  const result = await createAdminNotification(db, {
    type: "knowledge_review",
    title: "Knowledge change needs review",
    body: "Skilled Worker · Tier 1 material change",
    deepLink: "admin.knowledge.reviews",
    sourceId: "esc_abc",
    documentId: "govuk-skilled-worker",
  });
  assert.equal(result.ok, true);
  const row = [...db.docs.values()][0];
  assert.equal(row.documentId, "govuk-skilled-worker");
  assert.equal(row.deepLink, "admin.knowledge.reviews");
});
