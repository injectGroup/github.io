import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/services/keyword_analytics.dart';
import 'package:gudgide/services/keyword_taxonomy.dart';

void main() {
  test('adminAskInsights feature flag is on for staff builds', () {
    expect(FeatureFlags.adminAskInsights, isTrue);
  });

  test('ProblemCluster build queue includes ready and in-progress', () {
    final ready = ProblemCluster(
      id: 'a',
      title: 'Deposit',
      subCategoryId: 'problem.housing',
      uniqueUserIds: {
        for (var i = 0; i < KeywordTaxonomy.buildSolutionThreshold; i++) 'u$i',
      },
      status: ClusterStatus.readyToBuild,
    );
    final monitoring = ProblemCluster(
      id: 'b',
      title: 'Low',
      subCategoryId: 'problem.housing',
      uniqueUserIds: {'u1', 'u2'},
      status: ClusterStatus.monitoring,
    );
    final inProgress = ready.copyWith(
      status: ClusterStatus.inProgress,
      yuzuTaskId: 'task-1',
    );
    expect(ready.isBuildQueue, isTrue);
    expect(inProgress.isBuildQueue, isTrue);
    expect(inProgress.yuzuTaskId, 'task-1');
    expect(monitoring.isBuildQueue, isFalse);
  });
}
