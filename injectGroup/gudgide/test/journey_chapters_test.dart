import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/features/journey/chapters/chapter_beat.dart';
import 'package:gudgide/features/journey/chapters/chapter_script.dart';
import 'package:gudgide/features/journey/chapters/chapters_cursor.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/services/reputation_scoring.dart';

JourneyProgress _stage1Progress({
  JourneyTaskStatus firstStatus = JourneyTaskStatus.available,
}) {
  final progress = JourneyProgress(
    pathway: MigrationPathway.students,
    corridor: Corridor.nigeria,
    activeStageId: 'stage-1',
    chaptersBootstrapped: true,
  );
  progress.stageStatus['stage-1'] = JourneyStageUiStatus.active;
  final defs = JourneyCatalog.tasksFor(
    pathway: MigrationPathway.students,
    corridor: Corridor.nigeria,
    destinationCountry: 'GB',
  ).where((d) => d.stageId == 'stage-1').toList();
  for (var i = 0; i < defs.length; i++) {
    if (defs[i].kind == JourneyTaskKind.advisorCheckpoint) continue;
    progress.tasks.add(
      JourneyTaskState(
        id: defs[i].id,
        def: defs[i],
        status: i == 0 ? firstStatus : JourneyTaskStatus.available,
      ),
    );
  }
  return progress;
}

void main() {
  test('Stages label and travel copy', () {
    expect(GudgideJourneyVoice.guidedLabel, 'Stages');
    expect(
      GudgideJourneyVoice.chaptersB2Title,
      'When do you plan to travel? 📅',
    );
    expect(GudgideJourneyVoice.chaptersContinue.contains('🗺️'), isFalse);
    expect(
      GudgideJourneyVoice.chaptersWelcomeBackTitle,
      contains('overachiever'),
    );
    expect(
      GudgideJourneyVoice.chaptersWelcomeBackBody.toLowerCase(),
      isNot(contains('chapter')),
    );
    expect(
      GudgideJourneyVoice.chaptersWelcomeBackBody.toLowerCase(),
      isNot(contains('cleared')),
    );
    expect(
      GudgideJourneyVoice.chaptersSeekPastBody.toLowerCase(),
      isNot(contains('cleared')),
    );
  });

  test('Return lane step_pick keeps chosen stageId', () {
    final progress = _stage1Progress();
    progress.stageStatus['stage-1'] = JourneyStageUiStatus.completed;
    progress.badges.add(stageCompleteMedalLabel(1));
    final beat = resolveChapterBeat(
      progress: progress,
      isPlus: true,
      chaptersBootstrapped: true,
      returnPhase: 'step_pick',
      returnStageId: 'stage-3',
    );
    expect(beat, isA<StepPickBeat>());
    expect((beat as StepPickBeat).stageId, 'stage-3');
  });

  test('Bootstrap beat when not bootstrapped', () {
    final progress = JourneyProgress(activeStageId: 'stage-1');
    final beat = resolveChapterBeat(
      progress: progress,
      isPlus: true,
      chaptersBootstrapped: false,
    );
    expect(beat, isA<BootstrapBeat>());
  });

  test('Stage intro before intro ack (first-run)', () {
    final progress = _stage1Progress();
    final beat = resolveChapterBeat(
      progress: progress,
      isPlus: true,
      chaptersBootstrapped: true,
      cursor: const ChaptersCursor(stageId: 'stage-1'),
    );
    expect(beat, isA<StageIntroBeat>());
  });

  test('Task cue after intro ack; soft status when draft', () {
    final progress = _stage1Progress();
    progress.tasks.first.submissionText = 'draft answer';
    final beat = resolveChapterBeat(
      progress: progress,
      isPlus: true,
      chaptersBootstrapped: true,
      cursor: const ChaptersCursor(
        stageId: 'stage-1',
        lastCompletedTaskId: ChaptersCursor.kChaptersIntroAck,
      ),
    );
    expect(beat, isA<TaskCueBeat>());
    final cue = beat! as TaskCueBeat;
    expect(cue.softStatusLine, contains('Still open'));
  });

  test('Plus lock yields StageLockedBeat', () {
    final progress = JourneyProgress(
      activeStageId: 'stage-2',
      chaptersBootstrapped: true,
    );
    progress.stageStatus['stage-2'] = JourneyStageUiStatus.active;
    final beat = resolveChapterBeat(
      progress: progress,
      isPlus: false,
      chaptersBootstrapped: true,
      cursor: const ChaptersCursor(
        stageId: 'stage-2',
        lastCompletedTaskId: ChaptersCursor.kChaptersIntroAck,
      ),
    );
    expect(beat, isA<StageLockedBeat>());
    expect((beat! as StageLockedBeat).reason, 'plus');
  });

  test('Completed stage without badge → MedalBeat once', () {
    final progress = _stage1Progress(firstStatus: JourneyTaskStatus.verified);
    for (final t in progress.tasks) {
      t.status = JourneyTaskStatus.verified;
    }
    progress.stageStatus['stage-1'] = JourneyStageUiStatus.completed;
    final beat = resolveChapterBeat(
      progress: progress,
      isPlus: true,
      chaptersBootstrapped: true,
      cursor: const ChaptersCursor(
        stageId: 'stage-1',
        lastCompletedTaskId: ChaptersCursor.kChaptersIntroAck,
      ),
    );
    expect(beat, isA<MedalBeat>());
  });

  test('Completed stage with badge → WelcomeBack not MedalBeat', () {
    final progress = _stage1Progress(firstStatus: JourneyTaskStatus.verified);
    for (final t in progress.tasks) {
      t.status = JourneyTaskStatus.verified;
    }
    progress.stageStatus['stage-1'] = JourneyStageUiStatus.completed;
    progress.badges.add(stageCompleteMedalLabel(1));
    final beat = resolveChapterBeat(
      progress: progress,
      isPlus: true,
      chaptersBootstrapped: true,
      returnPhase: 'welcome',
      cursor: ChaptersCursor(
        stageId: 'stage-1',
        lastCompletedTaskId: ChaptersCursor.medalAckFor('stage-1'),
      ),
    );
    expect(beat, isA<WelcomeBackBeat>());
    expect(stageMedalAlreadyAwarded(progress, 1), isTrue);
  });

  test('Return lane stage_pick / step_pick', () {
    final progress = _stage1Progress();
    progress.stageStatus['stage-1'] = JourneyStageUiStatus.completed;
    progress.badges.add(stageCompleteMedalLabel(1));
    expect(
      shouldUseChaptersReturnLane(
        progress: progress,
        chaptersBootstrapped: true,
      ),
      isTrue,
    );
    expect(
      resolveChapterBeat(
        progress: progress,
        isPlus: true,
        chaptersBootstrapped: true,
        returnPhase: 'stage_pick',
      ),
      isA<StagePickBeat>(),
    );
    expect(
      resolveChapterBeat(
        progress: progress,
        isPlus: true,
        chaptersBootstrapped: true,
        returnPhase: 'step_pick',
        returnStageId: 'stage-1',
      ),
      isA<StepPickBeat>(),
    );
  });

}
