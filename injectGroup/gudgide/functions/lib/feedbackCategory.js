/**
 * Feedback classes members pick in the Feedback screen.
 * Keep in step with `FeedbackCategory` in lib/core/feedback_category.dart.
 */

const FEEDBACK_CATEGORIES = Object.freeze({
  general: "General",
  complaint: "Complaint",
  feature: "Feature request",
  bug: "Bug",
  praise: "Praise",
});

/**
 * @param {unknown} raw
 * @returns {{ category: string, categoryLabel: string } | { error: string }}
 */
function parseFeedbackCategory(raw) {
  const code = String(raw || "")
    .trim()
    .toLowerCase();
  if (!Object.hasOwn(FEEDBACK_CATEGORIES, code)) {
    return { error: "category_required" };
  }
  return { category: code, categoryLabel: FEEDBACK_CATEGORIES[code] };
}

module.exports = {
  FEEDBACK_CATEGORIES,
  parseFeedbackCategory,
};
