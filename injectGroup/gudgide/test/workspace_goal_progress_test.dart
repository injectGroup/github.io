import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_goal_models.dart';
import 'package:gudgide/features/workspace/workspace_goal_progress.dart';

void main() {
  group('goalCheckinCadenceDays', () {
    test('maps weekly fortnightly monthly', () {
      expect(goalCheckinCadenceDays('weekly'), 7);
      expect(goalCheckinCadenceDays('fortnightly'), 14);
      expect(goalCheckinCadenceDays('monthly'), 30);
      expect(goalCheckinCadenceDays(''), 30);
    });
  });

  group('sumGoalCheckinActuals', () {
    test('sums non-null actuals', () {
      final sum = sumGoalCheckinActuals([
        WorkspaceCheckin(
          id: '1',
          planId: 'p',
          goalId: 'g',
          at: DateTime.utc(2026, 1, 1),
          actualValue: 100,
        ),
        WorkspaceCheckin(
          id: '2',
          planId: 'p',
          goalId: 'g',
          at: DateTime.utc(2026, 2, 1),
          actualValue: 50.5,
        ),
        WorkspaceCheckin(
          id: '3',
          planId: 'p',
          goalId: 'g',
          at: DateTime.utc(2026, 3, 1),
        ),
      ]);
      expect(sum, 150.5);
    });

    test('null when no actuals', () {
      expect(
        sumGoalCheckinActuals([
          WorkspaceCheckin(
            id: '1',
            planId: 'p',
            goalId: 'g',
            at: DateTime.utc(2026, 1, 1),
          ),
        ]),
        isNull,
      );
    });
  });

  group('summarizeGoalProgress', () {
    test('fraction and not overdue when next is in future', () {
      final summary = summarizeGoalProgress(
        targetAmount: 1000,
        reviewCadence: 'monthly',
        checkins: [
          WorkspaceCheckin(
            id: '1',
            planId: 'p',
            goalId: 'g',
            at: DateTime.utc(2026, 1, 1),
            actualValue: 250,
            onTrack: true,
          ),
        ],
        now: DateTime.utc(2026, 1, 15),
      );
      expect(summary.savedTotal, 250);
      expect(summary.progressFraction, 0.25);
      expect(summary.overdue, isFalse);
      expect(summary.nextCheckinDue, DateTime.utc(2026, 1, 31));
      expect(summary.lastOnTrack, isTrue);
    });

    test('overdue when next due is before now', () {
      final summary = summarizeGoalProgress(
        targetAmount: 500,
        reviewCadence: 'weekly',
        checkins: [
          WorkspaceCheckin(
            id: '1',
            planId: 'p',
            goalId: 'g',
            at: DateTime.utc(2026, 1, 1),
            actualValue: 10,
          ),
        ],
        now: DateTime.utc(2026, 1, 20),
      );
      expect(summary.overdue, isTrue);
      expect(summary.nextCheckinDue, DateTime.utc(2026, 1, 8));
    });

    test('uses anchor when no check-ins yet', () {
      final summary = summarizeGoalProgress(
        targetAmount: null,
        reviewCadence: 'monthly',
        checkins: const [],
        anchorAt: DateTime.utc(2026, 1, 1),
        now: DateTime.utc(2026, 2, 5),
      );
      expect(summary.overdue, isTrue);
      expect(summary.nextCheckinDue, DateTime.utc(2026, 1, 31));
      expect(summary.progressFraction, isNull);
    });

    test('inactive goals are never overdue', () {
      final summary = summarizeGoalProgress(
        targetAmount: 100,
        reviewCadence: 'weekly',
        checkins: [
          WorkspaceCheckin(
            id: '1',
            planId: 'p',
            goalId: 'g',
            at: DateTime.utc(2026, 1, 1),
            actualValue: 10,
          ),
        ],
        now: DateTime.utc(2026, 3, 1),
        goalActive: false,
      );
      expect(summary.overdue, isFalse);
    });
  });

  group('goal check-in title', () {
    test('parses prefix', () {
      expect(
        goalTitleFromCheckinEventTitle('Goal check-in · Tuition fund'),
        'Tuition fund',
      );
      expect(goalTitleFromCheckinEventTitle('Buy milk'), isNull);
      expect(isGoalCheckinCalendarTitle('Goal check-in · X'), isTrue);
    });
  });
}
