import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/workspace/workspace_goal_models.dart';

void main() {
  test('goal round-trip preserves type and amount', () {
    final goal = WorkspaceGoal(
      id: 'g1',
      type: WorkspaceGoalType.houseDeposit,
      title: 'Deposit',
      targetAmount: 25000,
      currency: 'GBP',
      status: WorkspaceGoalStatus.active,
      createdAt: DateTime.utc(2026, 1, 1),
    );
    final again = WorkspaceGoal.fromMap(goal.id, goal.toFirestore());
    expect(again.type, WorkspaceGoalType.houseDeposit);
    expect(again.targetAmount, 25000);
    expect(again.title, 'Deposit');
  });

  test('plan stores contingencies as notes not branches', () {
    final plan = WorkspacePlan(
      id: 'p1',
      goalId: 'g1',
      strategySummary: 'Save monthly',
      assumptions: ['My estimates only'],
      contingencyNotes: 'If income drops, extend the date',
      alternativePaths: ['Cut costs', 'Pause'],
    );
    final again = WorkspacePlan.fromMap(plan.id, plan.toFirestore());
    expect(again.alternativePaths, ['Cut costs', 'Pause']);
    expect(again.contingencyNotes, contains('extend'));
  });
}
