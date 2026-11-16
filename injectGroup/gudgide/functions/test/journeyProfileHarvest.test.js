const test = require("node:test");
const assert = require("node:assert/strict");
const { heuristicRelocationHints } = require("../lib/journeyProfileHarvest");

test("harvests job, years, and degree from prior user answers", () => {
  const digest = [
    "[s1-learn-overview] user: UI UX designer",
    "[s1-learn-overview] user: Yes i have more than 5 years experience and my portfolio is www.abdulkadirmohammed.com",
    "[s1-learn-overview] user: I am on mariage visa and my deadline is december 2029",
  ].join("\n");
  const hints = heuristicRelocationHints(digest, {});
  assert.match(hints.targetJob || "", /UI\s*\/?\s*UX\s*designer/i);
  assert.equal(hints.yearsExperience, "5+");
  assert.match(hints.otherNote || "", /abdulkadirmohammed/i);
  assert.match(hints.timelineNote || "", /december 2029/i);
});
