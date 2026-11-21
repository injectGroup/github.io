const test = require("node:test");
const assert = require("node:assert/strict");
const {
  FEEDBACK_CATEGORIES,
  parseFeedbackCategory,
} = require("../lib/feedbackCategory");

test("known feedback classes are accepted", () => {
  for (const code of Object.keys(FEEDBACK_CATEGORIES)) {
    const parsed = parseFeedbackCategory(code);
    assert.equal(parsed.category, code);
    assert.equal(parsed.categoryLabel, FEEDBACK_CATEGORIES[code]);
  }
});

test("missing or unknown class is refused", () => {
  assert.deepEqual(parseFeedbackCategory(""), { error: "category_required" });
  assert.deepEqual(parseFeedbackCategory("spam"), {
    error: "category_required",
  });
});
