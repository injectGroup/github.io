import 'package:gudgide/core/feature_flags.dart';

/// Irreversible / high-stakes Journey steps that need Path A honesty in chat.
///
/// Why: paid advisors may be flag-off; the companion still reminds members to
/// check the official source / consider an advisor before filing or booking.
/// Sheet chrome must stay Progress → companion only (no body disclaimer).
const kJourneyHitlHonestyTaskIds = <String>{
  's2-students-pof',
  's2-workers-salary-threshold',
  's2-family-maintenance',
  's2-visitors-bank',
  's2-ancestry-funds',
  's2-religious-funds',
  's2-other-funds',
  's3-learn-visa',
  's3-workers-cos',
  's3-students-cas',
  's3-family-ihs',
  's3-innovator-file',
  's3-asylum-interview',
  's3-ancestry-entry',
  's3-religious-entry',
  's3-visitors-border',
  's3-other-dossier',
  's3-housing-move-in',
  's3-flights-book',
  's3-ng-dest-entry-prep',
};

bool journeyTaskNeedsHitlHonesty(String taskId) =>
    kJourneyHitlHonestyTaskIds.contains(taskId);

/// Shared honesty copy for irreversible ACT gates (tests / companion fuel).
///
/// Not sheet chrome — keep this out of `task_workspace_sheet` body Text.
String journeyHitlHonestyBanner({required String taskId}) {
  final advisorLine = FeatureFlags.advisors
      ? 'If you want a human review, use the advisor checkpoint when it appears.'
      : 'gudgide does not give personalised immigration advice. For case-specific '
          'judgement, use an official source or a regulated adviser.';
  return 'Check the official source before you pay fees, lock proof-of-funds, '
      'or book non-refundable travel. $advisorLine';
}

/// Companion fuel line injected for honesty gates (Path A).
const kJourneyHitlHonestyCompanionFuel =
    'HITL HONESTY: Before they pay non-refundable fees, lock proof-of-funds, or '
    'book flights/move-in, remind them once to verify the current rule on the '
    'official page and that gudgide is information + logistics coaching — not '
    'personalised immigration advice. Offer help.contact Feedback if stuck. '
    'Do not invent fees or eligibility judgements.';
