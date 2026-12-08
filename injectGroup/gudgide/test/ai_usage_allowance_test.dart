import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/ai_usage_service.dart';

void main() {
  final now = DateTime.utc(2026, 12, 8, 12);

  group('AiAllowance.creditsLeft', () {
    test('missing usage doc means full starter pool for Free', () {
      expect(
        AiAllowance.creditsLeft(PlanTier.free, null, now: now),
        AiAllowance.starterCredits,
      );
    });

    test('Free reads starterCreditsRemaining', () {
      expect(
        AiAllowance.creditsLeft(
          PlanTier.free,
          {'starterCreditsRemaining': 3},
          now: now,
        ),
        3,
      );
    });

    test('Plus resets monthlyUsed when monthKey differs', () {
      expect(
        AiAllowance.creditsLeft(
          PlanTier.plus,
          {'monthKey': '2026-11', 'monthlyUsed': 140},
          now: now,
        ),
        AiAllowance.plusMonthlyMessages,
      );
    });

    test('Plus subtracts this month usage', () {
      expect(
        AiAllowance.creditsLeft(
          PlanTier.plus,
          {'monthKey': '2026-12', 'monthlyUsed': 140},
          now: now,
        ),
        10,
      );
    });
  });

  group('AiAllowance.noticeLevel / noticeMessage', () {
    test('none when Free has more than warn threshold', () {
      expect(
        AiAllowance.noticeLevel(
          PlanTier.free,
          {'starterCreditsRemaining': 5},
          now: now,
        ),
        AiAllowanceNoticeLevel.none,
      );
      expect(
        AiAllowance.noticeMessage(
          PlanTier.free,
          {'starterCreditsRemaining': 5},
          now: now,
        ),
        isNull,
      );
    });

    test('nearExhausted at Free warn threshold', () {
      expect(
        AiAllowance.noticeLevel(
          PlanTier.free,
          {'starterCreditsRemaining': AiAllowance.freeWarnAtOrBelow},
          now: now,
        ),
        AiAllowanceNoticeLevel.nearExhausted,
      );
      expect(
        AiAllowance.noticeMessage(
          PlanTier.free,
          {'starterCreditsRemaining': 2},
          now: now,
        ),
        '2 AI messages left. See Plan if you need more.',
      );
      expect(
        AiAllowance.noticeMessage(
          PlanTier.free,
          {'starterCreditsRemaining': 1},
          now: now,
        ),
        '1 AI message left. See Plan if you need more.',
      );
    });

    test('exhausted at 0 for Free and Plus', () {
      expect(
        AiAllowance.noticeLevel(
          PlanTier.free,
          {'starterCreditsRemaining': 0},
          now: now,
        ),
        AiAllowanceNoticeLevel.exhausted,
      );
      expect(
        AiAllowance.noticeLevel(
          PlanTier.plus,
          {
            'monthKey': '2026-12',
            'monthlyUsed': AiAllowance.plusMonthlyMessages,
          },
          now: now,
        ),
        AiAllowanceNoticeLevel.exhausted,
      );
      expect(
        AiAllowance.noticeMessage(
          PlanTier.free,
          {'starterCreditsRemaining': 0},
          now: now,
        ),
        contains('starter AI credits'),
      );
      expect(
        AiAllowance.noticeMessage(
          PlanTier.plus,
          {
            'monthKey': '2026-12',
            'monthlyUsed': AiAllowance.plusMonthlyMessages,
          },
          now: now,
        ),
        contains("month's AI allowance"),
      );
    });

    test('nearExhausted at Plus warn threshold', () {
      expect(
        AiAllowance.noticeLevel(
          PlanTier.plus,
          {
            'monthKey': '2026-12',
            'monthlyUsed':
                AiAllowance.plusMonthlyMessages - AiAllowance.plusWarnAtOrBelow,
          },
          now: now,
        ),
        AiAllowanceNoticeLevel.nearExhausted,
      );
    });
  });

  test('exhaustedGuideCopy mentions community for Free and reset for Plus', () {
    expect(
      AiAllowance.exhaustedGuideCopy(PlanTier.free),
      contains('starter AI credits'),
    );
    expect(
      AiAllowance.exhaustedGuideCopy(PlanTier.plus),
      contains('month'),
    );
  });
}
