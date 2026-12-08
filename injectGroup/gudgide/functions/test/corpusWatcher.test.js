const test = require("node:test");
const assert = require("node:assert/strict");
const { runCorpusWatcher, stripHtml } = require("../lib/corpusWatcher");
const { contentHash, isGroundable } = require("../lib/documentControl");

// GOV.UK-shaped page: cookie banner + nav sit before <main>, as on the live site.
const PAGE = `<html><body>
  <div id="global-cookie-message">Cookies on GOV.UK We use some essential cookies</div>
  <nav>Menu Services and information Benefits Departments</nav>
  <header>GOV.UK</header>
  <main id="content"><h1>Skilled Worker visa</h1><p>You must have a job offer &amp; a CoS.</p></main>
  <footer>Crown copyright</footer>
</body></html>`;

function fakeDb(rows) {
  const store = new Map(Object.entries(rows));
  const escalations = [];
  const versions = [];
  const adminNotifications = new Map();
  let escSeq = 0;
  const refFor = (id) => ({
    id,
    set: async (patch) => store.set(id, { ...store.get(id), ...patch }),
  });
  return {
    store,
    escalations,
    versions,
    adminNotifications,
    collection(name) {
      if (name === "ragCorpus") {
        return {
          limit: () => ({
            get: async () => ({
              docs: [...store.keys()].map((id) => ({
                id,
                data: () => store.get(id),
                ref: refFor(id),
              })),
            }),
          }),
        };
      }
      if (name === "knowledgeVersions") {
        return { doc: () => ({ set: async (row) => versions.push(row) }) };
      }
      if (name === "escalations") {
        return {
          add: async (row) => {
            escSeq += 1;
            const id = `esc_${escSeq}`;
            escalations.push({ id, ...row });
            return { id };
          },
        };
      }
      if (name === "adminNotifications") {
        return {
          doc: (id) => {
            const docId = id || `auto_${adminNotifications.size + 1}`;
            return {
              id: docId,
              get: async () => ({
                exists: adminNotifications.has(docId),
                data: () => adminNotifications.get(docId),
              }),
              set: async (row) => {
                adminNotifications.set(docId, row);
              },
            };
          },
        };
      }
      throw new Error(`unexpected collection ${name}`);
    },
  };
}

function stubFetch(html) {
  const original = global.fetch;
  global.fetch = async () => ({ ok: true, text: async () => html });
  return () => {
    global.fetch = original;
  };
}

const baseDoc = (extra = {}) => ({
  title: "Skilled Worker visa",
  url: "https://www.gov.uk/skilled-worker-visa",
  summary: "GOV.UK guidance for the Skilled Worker visa route.",
  isoTier: 1,
  status: "active",
  approvedBy: "system",
  contentHash: contentHash("GOV.UK guidance for the Skilled Worker visa route."),
  ...extra,
});

test("stripHtml keeps main content and drops banner, nav and footer", () => {
  const text = stripHtml(PAGE);
  assert.match(text, /Skilled Worker visa/);
  assert.match(text, /job offer & a CoS/);
  assert.doesNotMatch(text, /Cookies on GOV\.UK/);
  assert.doesNotMatch(text, /Departments/);
  assert.doesNotMatch(text, /Crown copyright/);
});

test("stripHtml without <main> still drops nav, header and footer blocks", () => {
  const text = stripHtml(
    "<body><nav>Menu</nav><header>Top</header><p>Real text</p><footer>Foot</footer></body>"
  );
  assert.equal(text, "Real text");
});

test("Tier 1 change keeps the document active and groundable while review is pending", async () => {
  const restore = stubFetch(PAGE);
  try {
    const db = fakeDb({ "govuk-skilled-worker": baseDoc() });
    const result = await runCorpusWatcher(db, { limit: 5 });
    const doc = db.store.get("govuk-skilled-worker");
    assert.equal(result.pendingReview, 1);
    assert.equal(doc.status, "active");
    assert.equal(doc.reviewState, "pending");
    assert.equal(isGroundable(doc), true);
    assert.equal(doc.summary, "GOV.UK guidance for the Skilled Worker visa route.");
    assert.doesNotMatch(doc.pendingSummary, /Cookies on GOV\.UK/);
    assert.equal(db.escalations.length, 1);
    assert.equal(db.versions.length, 1);
    assert.equal(db.adminNotifications.size, 1);
    const alert = [...db.adminNotifications.values()][0];
    assert.equal(alert.type, "knowledge_review");
    assert.equal(alert.deepLink, "admin.knowledge.reviews");
    assert.equal(alert.documentId, "govuk-skilled-worker");
  } finally {
    restore();
  }
});

test("the same pending change is not raised again on the next run", async () => {
  const restore = stubFetch(PAGE);
  try {
    const db = fakeDb({ "govuk-skilled-worker": baseDoc() });
    await runCorpusWatcher(db, { limit: 5 });
    const second = await runCorpusWatcher(db, { limit: 5 });
    assert.equal(second.pendingReview, 0);
    assert.equal(second.skipped, 1);
    assert.equal(db.escalations.length, 1);
    assert.equal(db.versions.length, 1);
  } finally {
    restore();
  }
});

test("a document left on pending_review by the old watcher is healed without a new escalation", async () => {
  const restore = stubFetch(PAGE);
  try {
    const db = fakeDb({
      "govuk-skilled-worker": baseDoc({
        status: "pending_review",
        pendingContentHash: contentHash(stripHtml(PAGE)),
      }),
    });
    await runCorpusWatcher(db, { limit: 5 });
    const doc = db.store.get("govuk-skilled-worker");
    assert.equal(doc.status, "active");
    assert.equal(doc.reviewState, "pending");
    assert.equal(db.escalations.length, 0);
  } finally {
    restore();
  }
});

test("a quarantined document stays quarantined when a change is detected", async () => {
  const restore = stubFetch(PAGE);
  try {
    const db = fakeDb({ "govuk-skilled-worker": baseDoc({ status: "quarantined" }) });
    await runCorpusWatcher(db, { limit: 5 });
    const doc = db.store.get("govuk-skilled-worker");
    assert.equal(doc.status, "quarantined");
    assert.equal(isGroundable(doc), false);
  } finally {
    restore();
  }
});
