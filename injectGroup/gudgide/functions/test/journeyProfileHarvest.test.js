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

test("harvests Middlesex top-up and tight visa timeline from overview answer", () => {
  const digest = [
    "[s1-learn-overview] user: I finished three years software development with Patech and will be doing a top up in Middlesex Uni London. I have one month to do visa interview, TB test etc",
  ].join("\n");
  const hints = heuristicRelocationHints(digest, {});
  assert.match(hints.institution || "", /Middlesex/i);
  assert.match(hints.course || "", /top-?up/i);
  assert.match(hints.timelineNote || "", /one month|visa interview|TB test/i);
});
