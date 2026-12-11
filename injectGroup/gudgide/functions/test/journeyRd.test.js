const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  MIN_UNIQUE_USERS,
  evaluateGatheringGate,
  isBingeWaitCandidate,
  aggregateJourneyRdMetrics,
  defaultPhases,
  defaultRisks,
} = require("../lib/journeyRd");

describe("journeyRd gathering gate", () => {
  it("pauses below 20 unique members", () => {
    const g = evaluateGatheringGate(19);
    assert.equal(g.gatheringActive, false);
    assert.equal(g.remaining, 1);
    assert.ok(g.progress < 1);
  });

  it("activates at the Build Solution north-star (20)", () => {
    const g = evaluateGatheringGate(MIN_UNIQUE_USERS);
    assert.equal(g.gatheringActive, true);
    assert.equal(g.remaining, 0);
    assert.equal(g.progress, 1);
  });
});

describe("journeyRd binge-wait heuristic", () => {
  it("flags completed stage-3 without arrivedAt", () => {
    assert.equal(
      isBingeWaitCandidate({
        activeStageId: "stage-3",
        stageStatus: { "stage-3": "completed" },
      }),
      true
    );
  });

  it("ignores members who already arrived", () => {
    assert.equal(
      isBingeWaitCandidate({
        activeStageId: "stage-3",
        stageStatus: { "stage-3": "completed" },
        arrivedAt: "2026-01-01T00:00:00Z",
      }),
      false
    );
  });

  it("ignores stage-4+ actives", () => {
    assert.equal(
      isBingeWaitCandidate({
        activeStageId: "stage-4",
        stageStatus: { "stage-4": "active" },
      }),
      false
    );
  });
});

describe("journeyRd aggregateJourneyRdMetrics", () => {
  it("suppresses funnel metrics below the cohort gate", () => {
    const journeys = Array.from({ length: 5 }, () => ({
      activeStageId: "stage-3",
      stageStatus: { "stage-3": "completed" },
    }));
    const m = aggregateJourneyRdMetrics(journeys);
    assert.equal(m.gatheringActive, false);
    assert.equal(m.metricsSuppressed, true);
    assert.equal(m.bingeWaitEstimate, null);
    assert.equal(m.remainingToThreshold, 15);
  });

  it("exposes binge-wait share once the cohort clears 20", () => {
    const journeys = [];
    for (let i = 0; i < 18; i++) {
      journeys.push({
        activeStageId: "stage-1",
        stageStatus: { "stage-1": "active" },
      });
    }
    journeys.push({
      activeStageId: "stage-3",
      stageStatus: { "stage-3": "completed" },
    });
    journeys.push({
      activeStageId: "stage-3",
      stageStatus: { "stage-3": "completed" },
    });
    const m = aggregateJourneyRdMetrics(journeys);
    assert.equal(m.gatheringActive, true);
    assert.equal(m.metricsSuppressed, false);
    assert.equal(m.bingeWaitEstimate.count, 2);
    assert.equal(m.bingeWaitEstimate.shareOfUnique, 0.1);
    assert.equal(m.stageActiveMix["stage-1"], 18);
  });
});

describe("journeyRd blueprint", () => {
  it("ships four phases and five ordered risks", () => {
    assert.equal(defaultPhases().length, 4);
    assert.equal(defaultRisks().length, 5);
    assert.equal(defaultPhases()[0].id, "phase-0");
    assert.equal(defaultRisks()[0].id, "binge-then-churn");
  });
});
