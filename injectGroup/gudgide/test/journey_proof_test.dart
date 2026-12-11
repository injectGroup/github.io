import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/journey/journey_proof.dart';
import 'package:gudgide/features/journey/journey_stage_progress.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/core/constants.dart';

void main() {
  test('Tier 2 booking ref shapes', () {
    expect(looksLikeAirlineBookingRef('ABC12'), isTrue);
    expect(looksLikeAirlineBookingRef('ab'), isFalse);
    expect(looksLikeClinicOrVacRef('VAC-123456'), isTrue);
    expect(looksLikeClinicOrVacRef('ABCDEF'), isFalse);
  });

  test('stageProgress counts verified and selfAttested', () {
    final def = JourneyCatalog.tasksFor(
      pathway: MigrationPathway.students,
      corridor: Corridor.nigeria,
      destinationCountry: 'GB',
    ).firstWhere((d) => d.stageId == 'stage-1');
    final progress = JourneyProgress(activeStageId: 'stage-1');
    progress.stageStatus['stage-1'] = JourneyStageUiStatus.active;
    progress.tasks.addAll([
      JourneyTaskState(
        id: '${def.id}-a',
        def: def,
        status: JourneyTaskStatus.verified,
      ),
      JourneyTaskState(
        id: '${def.id}-b',
        def: def,
        status: JourneyTaskStatus.selfAttested,
        proofTier: JourneyProofTier.selfAttested,
      ),
    ]);
    final map = computeStageProgressMap(progress);
    final snap = map['stage-1']!;
    expect(snap.completed, 2);
    expect(snap.total, 2);
    expect(snap.verificationState, 'in_progress');
  });
}
