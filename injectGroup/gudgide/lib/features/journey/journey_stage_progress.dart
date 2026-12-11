import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_proof.dart';

/// Denormalized progress for one stage (stored on `journeys/{uid}.stageProgress`).
class StageProgressSnapshot {
  const StageProgressSnapshot({
    required this.completed,
    required this.total,
    required this.verificationState,
  });

  final int completed;
  final int total;

  /// `verified` | `self_attested` | `in_progress` | `empty`
  final String verificationState;

  Map<String, dynamic> toFirestore() => {
        'completed': completed,
        'total': total,
        'verificationState': verificationState,
      };

  factory StageProgressSnapshot.fromFirestore(Map<String, dynamic>? raw) {
    if (raw == null) {
      return const StageProgressSnapshot(
        completed: 0,
        total: 0,
        verificationState: 'empty',
      );
    }
    return StageProgressSnapshot(
      completed: (raw['completed'] as num?)?.toInt() ?? 0,
      total: (raw['total'] as num?)?.toInt() ?? 0,
      verificationState: '${raw['verificationState'] ?? 'empty'}',
    );
  }
}

/// Rebuild [stageProgress] map from in-memory task list (no Firestore reads).
Map<String, StageProgressSnapshot> computeStageProgressMap(
  JourneyProgress progress,
) {
  final out = <String, StageProgressSnapshot>{};
  final byStage = <String, List<JourneyTaskState>>{};
  for (final t in progress.tasks) {
    if (!FeatureFlags.advisors &&
        t.def.kind == JourneyTaskKind.advisorCheckpoint) {
      continue;
    }
    byStage.putIfAbsent(t.def.stageId, () => []).add(t);
  }
  for (final e in byStage.entries) {
    final tasks = e.value;
    final total = tasks.length;
    var completed = 0;
    var anySelf = false;
    for (final t in tasks) {
      if (t.status == JourneyTaskStatus.verified ||
          t.status == JourneyTaskStatus.selfAttested) {
        completed++;
        if (t.status == JourneyTaskStatus.selfAttested ||
            t.proofTier == JourneyProofTier.selfAttested) {
          anySelf = true;
        }
      }
    }
    final ui = progress.statusFor(e.key);
    String verificationState;
    if (total == 0) {
      verificationState = 'empty';
    } else if (completed >= total && ui == JourneyStageUiStatus.completed) {
      verificationState = anySelf ? 'self_attested' : 'verified';
    } else if (completed > 0) {
      verificationState = 'in_progress';
    } else {
      verificationState = 'empty';
    }
    out[e.key] = StageProgressSnapshot(
      completed: completed,
      total: total,
      verificationState: verificationState,
    );
  }
  return out;
}

Map<String, dynamic> stageProgressToFirestore(
  Map<String, StageProgressSnapshot> map,
) =>
    {
      for (final e in map.entries) e.key: e.value.toFirestore(),
    };
