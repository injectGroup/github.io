import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/services/journey_service.dart';

void main() {
  test('latestUnsharedCompletedStage prefers highest completed unshared', () {
    final progress = JourneyProgress(
      stageStatus: {
        'stage-1': JourneyStageUiStatus.completed,
        'stage-2': JourneyStageUiStatus.completed,
        'stage-3': JourneyStageUiStatus.completed,
        'stage-4': JourneyStageUiStatus.active,
      },
      sharedStageWinIds: ['stage-1', 'stage-2'],
    );

    final latest = latestUnsharedCompletedStage(progress);
    expect(latest?.id, 'stage-3');
  });

  test('latestUnsharedCompletedStage is null when all completed wins shared', () {
    final progress = JourneyProgress(
      stageStatus: {
        'stage-3': JourneyStageUiStatus.completed,
      },
      sharedStageWinIds: ['stage-3'],
    );

    expect(latestUnsharedCompletedStage(progress), isNull);
  });

  test('wasStageWinShared tracks posted stage ids', () {
    final progress = JourneyProgress(sharedStageWinIds: ['stage-3']);
    expect(progress.wasStageWinShared('stage-3'), isTrue);
    expect(progress.wasStageWinShared('stage-2'), isFalse);
  });
}
