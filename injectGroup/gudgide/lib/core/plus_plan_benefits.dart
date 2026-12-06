import 'package:gudgide/services/ai_usage_service.dart';

/// Canonical gudgide Plus value copy for Plan UI and Terms.
///
/// Why: the Upgrade confirm sheet and Terms §5 must list the same paid
/// features so members know what the subscription covers before they pay.
abstract final class PlusPlanBenefits {
  /// Short lines for the Upgrade confirm sheet (and similar pay surfaces).
  static List<String> get upgradeSheetLines => [
        'Journey Stages 2 to 7',
        'Community Lounge and Journey chat rooms (open and post)',
        '${AiAllowance.plusMonthlyMessages} AI guide messages every month',
        'Document checks',
        'Smart Notes and reminders',
      ];

  /// Formal bullets for Terms §5 (what a Plus subscription pays for).
  static const List<String> termsBullets = [
    'Journey Stages 2 to 7;',
    'Opening and posting in Community Lounge and Journey chat rooms;',
    'A monthly allowance of AI guide messages;',
    'Document checks;',
    'Notes and reminders (Smart Notes).',
  ];
}
