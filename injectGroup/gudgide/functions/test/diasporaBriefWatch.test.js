const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  DEFAULT_CHANNELS,
  buildWatchPrompt,
  normalizeWatchItem,
  normalizeNewChannel,
  verifyCitations,
} = require("../lib/diasporaBriefWatch");
const { proposeNextCadenceSlot } = require("../lib/diasporaBriefs");

describe("diasporaBriefWatch seeds", () => {
  it("ships official, news, and social seed channels", () => {
    const kinds = new Set(DEFAULT_CHANNELS.map((c) => c.kind));
    assert.ok(kinds.has("official"));
    assert.ok(kinds.has("news"));
    assert.ok(kinds.has("social"));
    assert.ok(DEFAULT_CHANNELS.length >= 4);
  });
});

describe("diasporaBriefWatch normalize", () => {
  it("normalizeWatchItem requires title, body, and citation URL", () => {
    const slot = proposeNextCadenceSlot(new Date("2026-11-24T12:00:00Z"));
    assert.equal(
      normalizeWatchItem({ title: "T", body: "" }, { channelId: "x", proposedScheduledFor: slot }),
      null
    );
    const ok = normalizeWatchItem(
      {
        title: "Remittance fees rise",
        body: "Several corridors saw higher FX spreads this week.",
        whyItMatters: "Transfers home may cost more.",
        discussionPrompt: "Who compared providers?",
        tags: ["remittance"],
        primaryUrl: "https://example.com/story",
        citations: [{ title: "Example", url: "https://example.com/story" }],
      },
      { channelId: "fx-remittance", proposedScheduledFor: slot }
    );
    assert.ok(ok);
    assert.equal(ok.origin, "ai_watch");
    assert.equal(ok.status, "draft");
    assert.equal(ok.channelId, "fx-remittance");
    assert.equal(ok.sourceFingerprint.length, 32);
    assert.equal(ok.proposedScheduledFor.toISOString(), slot.toISOString());
  });

  it("normalizeNewChannel sanitises id", () => {
    const ch = normalizeNewChannel({
      id: "BBC Africa!!",
      label: "BBC Africa diaspora",
      kind: "news",
      query: "BBC Nigerian diaspora UK",
    });
    assert.equal(ch.id, "bbc-africa");
    assert.equal(ch.origin, "ai_discovered");
  });
});

describe("diasporaBriefWatch prompt + citations", () => {
  it("buildWatchPrompt includes editorial test and seen URLs", () => {
    const prompt = buildWatchPrompt(
      { label: "Test", kind: "news", query: "diaspora news" },
      { seenUrls: ["https://example.com/a"], today: new Date("2026-11-24T00:00:00Z") }
    );
    assert.match(prompt, /editorial test/i);
    assert.match(prompt, /https:\/\/example\.com\/a/);
    assert.match(prompt, /2026-11-24/);
  });

  it("verifyCitations keeps grounded URLs", () => {
    const cites = verifyCitations(
      [{ title: "Invented", url: "https://fake.example/nope" }],
      [{ title: "example.com", url: "https://example.com/real" }]
    );
    assert.ok(cites.some((c) => c.url.includes("example.com/real")));
  });
});
