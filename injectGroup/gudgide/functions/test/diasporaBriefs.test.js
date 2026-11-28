const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  assembleBriefBody,
  briefClientId,
  decidePublishDue,
  validateCitationsForTags,
  normalizeDraftInput,
  applyApprove,
  applyDismiss,
  proposeNextCadenceSlot,
  decidePublishStagger,
  proposeSlotAfterStagger,
  isCadenceSlotOccupied,
  sourceFingerprint,
  buildLoungeMessagePayload,
  NOT_LEGAL_ADVICE_LINE,
  MESSAGE_KIND,
  LOUNGE_ROOMS,
  CADENCE_HOURS_UTC,
  PUBLISH_STAGGER_MS,
} = require("../lib/diasporaBriefs");

describe("diasporaBriefs assembleBriefBody", () => {
  it("builds discussion anatomy with disclaimer", () => {
    const text = assembleBriefBody({
      title: "Remittance fees shift",
      body: "Several corridors saw higher FX spreads this week.",
      whyItMatters: "Transfers home may cost more.",
      discussionPrompt: "Has anyone compared providers recently?",
    });
    assert.match(text, /^Diaspora brief/);
    assert.match(text, /Remittance fees shift/);
    assert.match(text, /Why it matters for people abroad/);
    assert.match(text, /compared providers/);
    assert.match(text, new RegExp(NOT_LEGAL_ADVICE_LINE.replace(/[.*+?^${}()|[\]\\]/g, "\\$&")));
  });

  it("can omit not-legal-advice when explicitly false", () => {
    const text = assembleBriefBody({
      title: "Community festival",
      body: "A diaspora arts weekend is planned.",
      notLegalAdvice: false,
    });
    assert.equal(text.includes(NOT_LEGAL_ADVICE_LINE), false);
  });
});

describe("diasporaBriefs citations gate", () => {
  it("requires citation for immigration tags", () => {
    const r = validateCitationsForTags({
      tags: ["immigration"],
      citations: [],
    });
    assert.equal(r.ok, false);
  });

  it("allows culture tags without citation", () => {
    const r = validateCitationsForTags({
      tags: ["culture"],
      citations: [],
    });
    assert.equal(r.ok, true);
  });
});

describe("diasporaBriefs decidePublishDue", () => {
  const past = new Date("2026-01-01T08:00:00Z");
  const future = new Date("2099-01-01T08:00:00Z");

  it("publishes approved due briefs", () => {
    const r = decidePublishDue(
      {
        status: "approved",
        scheduledFor: past,
        title: "T",
        body: "Body text here.",
        tags: ["remittance"],
      },
      new Date("2026-01-02T08:00:00Z")
    );
    assert.equal(r.publish, true);
  });

  it("skips when already dual-written", () => {
    const r = decidePublishDue(
      {
        status: "approved",
        scheduledFor: past,
        title: "T",
        body: "Body",
        roomMessageIds: { uk_general: "a", ng_general: "b" },
      },
      new Date("2026-01-02T08:00:00Z")
    );
    assert.equal(r.publish, false);
    assert.equal(r.reason, "already_published");
  });

  it("skips not due", () => {
    const r = decidePublishDue(
      {
        status: "approved",
        scheduledFor: future,
        title: "T",
        body: "Body",
      },
      new Date("2026-01-02T08:00:00Z")
    );
    assert.equal(r.reason, "not_due");
  });

  it("blocks immigration without citation", () => {
    const r = decidePublishDue(
      {
        status: "approved",
        scheduledFor: past,
        title: "Visa fee",
        body: "Fees changed.",
        tags: ["visa"],
        citations: [],
      },
      new Date("2026-01-02T08:00:00Z")
    );
    assert.equal(r.reason, "citations_required");
  });
});

describe("diasporaBriefs draft approve", () => {
  it("normalizeDraftInput requires title and body", () => {
    const r = normalizeDraftInput({ title: "", body: "" }, "staff1");
    assert.equal(r.ok, false);
  });

  it("applyApprove needs citations for policy and can AI-schedule", () => {
    const bad = applyApprove(
      {
        status: "draft",
        title: "Policy",
        body: "Change",
        tags: ["policy"],
        citations: [],
        scheduledFor: new Date(),
      },
      "staff1"
    );
    assert.equal(bad.ok, false);

    const good = applyApprove(
      {
        status: "draft",
        title: "Policy",
        body: "Change",
        tags: ["policy"],
        citations: [{ title: "GOV.UK", url: "https://www.gov.uk/example" }],
        scheduledFor: new Date(),
      },
      "staff1"
    );
    assert.equal(good.ok, true);
    assert.equal(good.fields.status, "approved");
    assert.equal(good.fields.scheduleSource, "staff");

    const now = new Date("2026-11-24T12:00:00Z"); // Tuesday noon → Tue evening
    const ai = applyApprove(
      {
        status: "draft",
        title: "Remittance",
        body: "Fees moved.",
        tags: ["remittance"],
        citations: [{ title: "News", url: "https://example.com/a" }],
      },
      "staff1",
      { now }
    );
    assert.equal(ai.ok, true);
    assert.equal(ai.fields.scheduleSource, "ai_cadence");
    assert.equal(ai.fields.scheduledFor.toISOString(), "2026-11-24T18:00:00.000Z");

    // Second approve skips the occupied day → Wednesday morning.
    const ai2 = applyApprove(
      {
        status: "draft",
        title: "Visa fees",
        body: "Another story.",
        tags: ["remittance"],
        citations: [{ title: "News", url: "https://example.com/b" }],
        proposedScheduledFor: new Date("2026-11-24T18:00:00Z"),
      },
      "staff1",
      { now, occupiedSlots: [ai.fields.scheduledFor] }
    );
    assert.equal(ai2.ok, true);
    assert.equal(ai2.fields.scheduleSource, "ai_cadence");
    assert.equal(ai2.fields.scheduledFor.toISOString(), "2026-11-25T08:00:00.000Z");
  });

  it("applyDismiss only works on drafts", () => {
    assert.equal(applyDismiss({ status: "approved" }, "s").ok, false);
    assert.equal(applyDismiss({ status: "draft" }, "s").ok, true);
  });
});

describe("diasporaBriefs cadence + fingerprint", () => {
  it("proposeNextCadenceSlot stretches one brief per calendar day", () => {
    assert.deepEqual(CADENCE_HOURS_UTC, [8, 18]);
    // Tuesday noon → Tuesday evening (preferred hour still open)
    const tuePm = proposeNextCadenceSlot(new Date("2026-11-24T12:00:00Z"));
    assert.equal(tuePm.toISOString(), "2026-11-24T18:00:00.000Z");
    // Wednesday 09:00 (morning past) → Wednesday evening same day
    const wedPm = proposeNextCadenceSlot(new Date("2026-11-25T09:00:00Z"));
    assert.equal(wedPm.toISOString(), "2026-11-25T18:00:00.000Z");
    // Friday 19:00 → Saturday evening (next free day)
    const sat = proposeNextCadenceSlot(new Date("2026-11-27T19:00:00Z"));
    assert.equal(sat.toISOString(), "2026-11-28T18:00:00.000Z");
    // Occupied Tuesday → Wednesday morning (not same-day second post)
    const skip = proposeNextCadenceSlot(new Date("2026-11-24T12:00:00Z"), {
      occupied: [new Date("2026-11-24T18:00:00Z")],
    });
    assert.equal(skip.toISOString(), "2026-11-25T08:00:00.000Z");
    assert.equal(
      isCadenceSlotOccupied(tuePm, [new Date("2026-11-24T18:00:00Z")]),
      true
    );
    // Three-deep stretch: Tue evening, Wed morning, Thu evening
    const a = proposeNextCadenceSlot(new Date("2026-11-24T12:00:00Z"));
    const b = proposeNextCadenceSlot(new Date("2026-11-24T12:00:00Z"), {
      occupied: [a],
    });
    const c = proposeNextCadenceSlot(new Date("2026-11-24T12:00:00Z"), {
      occupied: [a, b],
    });
    assert.equal(a.toISOString(), "2026-11-24T18:00:00.000Z");
    assert.equal(b.toISOString(), "2026-11-25T08:00:00.000Z");
    assert.equal(c.toISOString(), "2026-11-26T18:00:00.000Z");
  });

  it("decidePublishStagger blocks within 20h and proposeSlotAfterStagger advances a day", () => {
    const last = new Date("2026-11-25T08:00:00Z");
    const blocked = decidePublishStagger({
      lastBriefAt: last,
      now: new Date("2026-11-25T10:00:00Z"),
    });
    assert.equal(blocked.allow, false);
    assert.equal(blocked.reason, "stagger");
    assert.equal(
      blocked.retryAfter.toISOString(),
      new Date(last.getTime() + PUBLISH_STAGGER_MS).toISOString()
    );
    const next = proposeSlotAfterStagger(blocked.retryAfter, {
      now: new Date("2026-11-25T10:00:00Z"),
      occupied: [last],
    });
    // retryAfter is ~Thu 04:00; Wed occupied → Thu evening
    assert.equal(next.toISOString(), "2026-11-26T18:00:00.000Z");

    const ok = decidePublishStagger({
      lastBriefAt: last,
      now: new Date("2026-11-26T04:05:00Z"),
    });
    assert.equal(ok.allow, true);
  });

  it("sourceFingerprint is stable for trailing slash", () => {
    const a = sourceFingerprint("https://Example.com/path/");
    const b = sourceFingerprint("https://example.com/path");
    assert.equal(a, b);
    assert.equal(a.length, 32);
  });
});

describe("diasporaBriefs lounge payload", () => {
  it("dual rooms share contentId with distinct clientIds", () => {
    assert.deepEqual(LOUNGE_ROOMS, ["uk_general", "ng_general"]);
    const uk = briefClientId("abc", "uk_general");
    const ng = briefClientId("abc", "ng_general");
    assert.equal(uk, "brief-abc-uk_general");
    assert.equal(ng, "brief-abc-ng_general");
    assert.notEqual(uk, ng);

    const payload = buildLoungeMessagePayload({
      contentId: "abc",
      roomId: "uk_general",
      corridor: "UK",
      text: "Diaspora brief\n\nHello",
      citations: [{ title: "Source", url: "https://example.com" }],
    });
    assert.equal(payload.messageKind, MESSAGE_KIND);
    assert.equal(payload.fromAi, true);
    assert.equal(payload.isSystem, false);
    assert.equal(payload.contentId, "abc");
    assert.equal(payload.clientId, uk);
    assert.equal(payload.citations.length, 1);
  });
});
