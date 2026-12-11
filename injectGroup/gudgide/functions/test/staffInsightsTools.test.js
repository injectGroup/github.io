const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const {
  proposeBuildSpec,
  proposeKnowledgeReview,
  BUILD_THRESHOLD,
} = require("../lib/staffInsightsTools");
const { tokens, bigrams } = require("../lib/keywordLayerB");

describe("staffInsightsTools proposals", () => {
  it("requires problem and proposedFeature for build spec", () => {
    const bad = proposeBuildSpec({ problem: "x" });
    assert.equal(bad.ok, false);
    const ok = proposeBuildSpec({
      clusterId: "problem.housing:deposit",
      problem: "Deposits",
      proposedFeature: "Deposit checklist",
      evidence: "17 unique",
    });
    assert.equal(ok.ok, true);
    assert.equal(ok.draft, true);
    assert.equal(ok.proposal.clusterId, "problem.housing:deposit");
    assert.match(ok.proposal.northStarNote, /20 unique/);
  });

  it("drafts knowledge review without writing", () => {
    const ok = proposeKnowledgeReview({
      claim: "TB clinics in Abuja",
      reason: "wisdom conflict",
    });
    assert.equal(ok.ok, true);
    assert.equal(ok.proposalType, "knowledge_review");
    assert.equal(ok.proposal.suggestedDeepLink, "admin.knowledge.reviews");
  });

  it("exposes build threshold 20", () => {
    assert.equal(BUILD_THRESHOLD, 20);
  });
});

describe("keywordLayerB helpers", () => {
  it("tokenises and builds bigrams", () => {
    const t = tokens("Visa delay at the biometric appointment centre");
    assert.ok(t.includes("visa"));
    assert.ok(t.includes("biometric"));
    const bg = bigrams(["proof", "of", "address"]);
    assert.deepEqual(bg, ["proof_of", "of_address"]);
  });
});
