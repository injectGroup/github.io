/// Classes members pick when sending in-app feedback.
///
/// Keep [code] values in step with `FEEDBACK_CATEGORIES` in
/// `functions/lib/feedbackCategory.js`.
enum FeedbackCategory {
  general('general', 'General'),
  complaint('complaint', 'Complaint'),
  feature('feature', 'Feature request'),
  bug('bug', 'Bug'),
  praise('praise', 'Praise');

  const FeedbackCategory(this.code, this.label);

  final String code;
  final String label;

  static FeedbackCategory? tryParse(String? raw) {
    final code = (raw ?? '').trim().toLowerCase();
    for (final value in FeedbackCategory.values) {
      if (value.code == code) return value;
    }
    return null;
  }
}
