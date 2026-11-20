const test = require("node:test");
const assert = require("node:assert/strict");
const {
  TOPICS,
  findTopic,
  topicIsoTier,
  reviewCycleDays,
  isTopicDue,
  pickDueTopics,
  buildResearchPrompt,
  verifySources,
  normalizeBrief,
  researchTopic,
  runDueTopicResearch,
} = require("../lib/topicResearch");

const NOW = new Date("2026-11-20T03:00:00Z");
const DAY = 24 * 60 * 60 * 1000;
const ago = (days) => new Date(NOW.getTime() - days * DAY);
const ahead = (days) => new Date(NOW.getTime() + days * DAY);

// Minimal Firestore stand-in: collection().doc().get/set and collection().get().
function fakeDb(initial = {}) {
  const store = new Map(Object.entries(initial));
  const archived = [];
  return {
    store,
    archived,
    collection(name) {
      if (name === "knowledgeVersions") {
        return { doc: (id) => ({ set: async (row) => archived.push({ id, row }) }) };
      }
      return {
        get: async () => ({
          docs: [...store].map(([id, data]) => ({ id, data: () => data })),
        }),
        doc: (id) => ({
          get: async () => ({
            exists: store.has(id),
            data: () => store.get(id),
          }),
          set: async (data) => store.set(id, { ...(store.get(id) || {}), ...data }),
        }),
      };
    },
  };
}

const goodAnswer = JSON.stringify({
  summary: "How the visa route works and who it is for.",
  keyFacts: [{ fact: "Apply online before travel.", asOf: "2026-11" }],
  commonQuestions: ["How long does it take?"],
  pitfalls: ["Fake agents ask for upfront cash."],
  corridorNotes: "Nigerian passport holders need a visa.",
  whatChangesOften: "Fees change most years.",
  whatChangedSinceLast: null,
  sources: [
    { title: "Skilled Worker visa", url: "https://www.gov.uk/skilled-worker-visa" },
    { title: "Invented", url: "https://made-up.example/page" },
  ],
});
const grounded = [{ title: "gov.uk", url: "https://redirect.example/abc" }];

test("topic list covers 63 research topics and skips journey phase tags", () => {
  assert.equal(TOPICS.length, 63);
  assert.equal(findTopic("launchpad"), null);
  assert.ok(findTopic("visa"));
  assert.equal(new Set(TOPICS.map((t) => t.tag)).size, TOPICS.length);
});

test("tier and cadence follow the ISO cycles", () => {
  assert.equal(topicIsoTier(findTopic("visa")), 1);
  assert.equal(reviewCycleDays(1), 7);
  assert.equal(topicIsoTier(findTopic("council-tax")), 1); // override
  assert.equal(topicIsoTier(findTopic("housing")), 2);
  assert.equal(reviewCycleDays(2), 90);
  assert.equal(topicIsoTier(findTopic("investing")), 3);
  assert.equal(reviewCycleDays(3), 180);
});

test("isTopicDue: new topics, due dates and failure backoff", () => {
  assert.equal(isTopicDue(undefined, NOW), true);
  const researched = { brief: { summary: "x" }, researchedAt: ago(8), nextResearchAt: ago(1) };
  assert.equal(isTopicDue(researched, NOW), true);
  assert.equal(isTopicDue({ ...researched, nextResearchAt: ahead(3) }, NOW), false);
  // A failure an hour ago waits; a day-old failure retries.
  const failed = { ...researched, lastError: "model_error", lastAttemptAt: new Date(NOW.getTime() - 3600000) };
  assert.equal(isTopicDue(failed, NOW), false);
  assert.equal(isTopicDue({ ...failed, lastAttemptAt: ago(2) }, NOW), true);
  // Never researched and just failed.
  assert.equal(isTopicDue({ lastError: "x", lastAttemptAt: new Date(NOW.getTime() - 3600000) }, NOW), false);
});

test("pickDueTopics: never researched first (Tier 1 first), then longest overdue", () => {
  const docs = new Map();
  for (const t of TOPICS) {
    docs.set(t.tag, { brief: { summary: "x" }, researchedAt: ago(1), nextResearchAt: ahead(30) });
  }
  docs.set("housing", { brief: { summary: "x" }, researchedAt: ago(100), nextResearchAt: ago(10) });
  docs.set("cv", { brief: { summary: "x" }, researchedAt: ago(100), nextResearchAt: ago(2) });
  docs.delete("investing"); // Tier 3, never researched
  docs.delete("visa"); // Tier 1, never researched
  const tags = pickDueTopics(docs, NOW, 10).map((t) => t.tag);
  assert.deepEqual(tags, ["visa", "investing", "housing", "cv"]);
  assert.equal(pickDueTopics(docs, NOW, 2).length, 2);
});

test("prompt names the topic, stages and the no-guessing rules", () => {
  const prompt = buildResearchPrompt({ topic: findTopic("biometrics"), today: NOW });
  assert.match(prompt, /#biometrics/);
  assert.match(prompt, /Stage 3 \(Application, visa and pre-departure\)/);
  assert.match(prompt, /Nigeria to UK corridor/);
  assert.match(prompt, /unconfirmed, check the source/);
  assert.match(prompt, /2026-11-20/);
  assert.doesNotMatch(prompt, /PREVIOUS BRIEF/);
  const again = buildResearchPrompt({
    topic: findTopic("visa"),
    previous: { summary: "Old summary", keyFacts: [{ fact: "Old fact" }], researchedOn: "2026-11-13" },
    today: NOW,
  });
  assert.match(again, /PREVIOUS BRIEF \(researched 2026-11-13\)/);
  assert.match(again, /Old fact/);
});

test("verifySources drops URLs search never returned", () => {
  const out = verifySources(
    [
      { title: "Skilled Worker visa", url: "https://www.gov.uk/skilled-worker-visa" },
      { title: "Invented", url: "https://made-up.example/page" },
      { title: "Plain http", url: "http://gov.uk/x" },
    ],
    grounded
  );
  assert.deepEqual(out, [
    { title: "Skilled Worker visa", url: "https://www.gov.uk/skilled-worker-visa" },
  ]);
  // A grounded domain the model did not cite is kept as a search result.
  const extra = verifySources([], [{ title: "nhs.uk", url: "https://redirect.example/n" }]);
  assert.deepEqual(extra, [{ title: "nhs.uk", url: "https://redirect.example/n" }]);
});

test("normalizeBrief rejects empty answers and trims lists", () => {
  assert.equal(normalizeBrief(null), null);
  assert.equal(normalizeBrief({ summary: "s", keyFacts: [] }), null);
  const brief = normalizeBrief({
    summary: " s ",
    keyFacts: Array.from({ length: 12 }, (_, i) => ({ fact: `f${i}`, asOf: "" })),
    corridorNotes: "null",
  });
  assert.equal(brief.keyFacts.length, 8);
  assert.equal(brief.keyFacts[0].asOf, "unconfirmed");
  assert.equal(brief.corridorNotes, null);
});

test("researchTopic stores a dated, sourced brief and the next review date", async () => {
  const db = fakeDb();
  const r = await researchTopic(db, findTopic("visa"), {
    now: NOW,
    generate: async () => ({ text: goodAnswer, grounded }),
  });
  assert.equal(r.ok, true);
  const doc = db.store.get("visa");
  assert.equal(doc.researchVersion, 1);
  assert.equal(doc.isoTier, 1);
  assert.equal(doc.researchedAt, NOW);
  assert.equal(doc.nextResearchAt.toISOString(), "2026-11-27T03:00:00.000Z");
  assert.equal(doc.lastError, null);
  assert.deepEqual(doc.sources.map((s) => s.url), ["https://www.gov.uk/skilled-worker-visa"]);
  assert.equal(db.archived.length, 0);
});

test("a refresh archives the prior brief and bumps the version", async () => {
  const db = fakeDb();
  const generate = async () => ({ text: goodAnswer, grounded });
  await researchTopic(db, findTopic("visa"), { now: ago(8), generate });
  await researchTopic(db, findTopic("visa"), { now: NOW, generate });
  assert.equal(db.store.get("visa").researchVersion, 2);
  assert.equal(db.archived.length, 1);
  assert.equal(db.archived[0].row.collection, "topicResearch");
});

test("failures keep the old brief and record why", async () => {
  const db = fakeDb();
  await researchTopic(db, findTopic("visa"), {
    now: ago(8),
    generate: async () => ({ text: goodAnswer, grounded }),
  });
  const before = db.store.get("visa").brief;

  const cases = [
    [async () => { throw new Error("boom"); }, /^model_error: boom/],
    [async () => ({ text: goodAnswer, grounded: [] }), /^no_search_grounding$/],
    [async () => ({ text: "not json at all", grounded }), /^unusable_model_answer$/],
  ];
  for (const [generate, expected] of cases) {
    const r = await researchTopic(db, findTopic("visa"), { now: NOW, generate });
    assert.equal(r.ok, false);
    assert.match(r.error, expected);
    assert.deepEqual(db.store.get("visa").brief, before);
    assert.match(db.store.get("visa").lastError, expected);
  }
  assert.equal(db.store.get("visa").researchVersion, 1);
});

test("runDueTopicResearch honours the limit and counts results", async () => {
  const db = fakeDb();
  let calls = 0;
  const summary = await runDueTopicResearch(db, {
    now: NOW,
    limit: 3,
    generate: async () => {
      calls += 1;
      if (calls === 2) throw new Error("down");
      return { text: goodAnswer, grounded };
    },
  });
  assert.deepEqual(summary, { due: 3, researched: 2, failed: 1, skippedForTime: 0 });
  assert.equal(db.store.size, 3);
});

test("runDueTopicResearch stops when the time budget is spent", async () => {
  const db = fakeDb();
  const summary = await runDueTopicResearch(db, {
    now: NOW,
    limit: 3,
    budgetMs: -1,
    generate: async () => ({ text: goodAnswer, grounded }),
  });
  assert.deepEqual(summary, { due: 3, researched: 0, failed: 0, skippedForTime: 3 });
});
