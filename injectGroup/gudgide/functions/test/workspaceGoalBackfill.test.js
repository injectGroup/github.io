const { describe, it } = require("node:test");
const assert = require("node:assert/strict");
const { classifyGoalLikeNote } = require("../lib/workspace");

describe("classifyGoalLikeNote", () => {
  it("migrates funding strategy plans to Goals", () => {
    const result = classifyGoalLikeNote({
      topic: "Tuition and Proof-of-Funds Plan",
      body:
        "Funding Strategy: Self-funded from personal liquid savings\n" +
        "Living Costs (UKVI London Rate): £13,347\n" +
        "28-Day Funds Rule Strategy: hold the balance for 28 days.",
      tags: ["proof-of-funds", "tuition"],
    });
    assert.equal(result.isGoal, true);
    assert.equal(result.goalType, "relocateSelfFund");
    assert.equal(result.targetAmount, 13347);
    assert.equal(result.currency, "GBP");
  });

  it("keeps process checklists in Notes", () => {
    const result = classifyGoalLikeNote({
      topic: "Self-Funded Next Steps Checklist: UK Study & Relocation",
      body:
        "- [ ] English Proficiency\n" +
        "- [ ] Academic Credentials\n" +
        "- [ ] Proof of Funds (28-day rule)\n" +
        "- [ ] Offer & CAS\n" +
        "- [ ] Medical Screening",
      tags: ["Relocation", "checklist"],
    });
    assert.equal(result.isGoal, false);
    assert.match(result.reason, /checklist/);
  });

  it("keeps proof-of-funds how-to checklists in Notes", () => {
    const result = classifyGoalLikeNote({
      topic: "Proof of funds",
      body:
        "- [ ] Confirm remaining tuition balance\n" +
        "- [ ] Calculate London living costs: £1,483 per month\n" +
        "- [ ] Maintain the total required amount\n" +
        "- [ ] Ensure funds do not drop below threshold",
      tags: ["finances", "checklist"],
    });
    assert.equal(result.isGoal, false);
  });

  it("skips already migrated notes", () => {
    const result = classifyGoalLikeNote({
      topic: "Tuition and Proof-of-Funds Plan",
      body: "Funding Strategy: savings",
      migratedToGoalId: "goal-1",
    });
    assert.equal(result.isGoal, false);
    assert.equal(result.reason, "already_migrated");
  });
});
