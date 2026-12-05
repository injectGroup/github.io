import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_collect_fields.dart';
import 'package:gudgide/features/journey/journey_models.dart';

/// Explicit curriculum edges: editing [from] can invalidate later [to] steps
/// even when collectFields do not overlap (common for learn briefings).
///
/// Keep this list small and Stage-3 / funding spine focused — field overlap
/// covers most submit/interview steps automatically.
const kJourneyImpactEdges = <String, Set<String>>{
  's1-learn-overview': {
    's2-funding-self',
    's2-funding-capital',
    's2-students-pof',
    's3-learn-visa',
    's3-flights-book',
  },
  's1-workers-credential-audit': {
    's2-workers-salary-threshold',
    's2-workers-english',
    's3-workers-cos',
    's5-cv',
    's5-license',
  },
  's1-students-school-apply': {
    's2-students-pof',
    's2-students-maintenance-period',
    's3-students-cas',
    's3-students-purpose-prep',
  },
  's3-visa-decision': {
    's3-students-purpose-prep',
    's3-workers-purpose-prep',
    's3-family-purpose-prep',
    's3-purpose-prep',
    's3-students-housing-search',
    's3-workers-housing-search',
    's3-housing-search',
    's3-scam-housing',
    's3-housing-lease',
    's3-fx-transfer',
    's3-landing-cash',
    's3-flights-book',
    's3-travel-day',
    's3-airport-transit',
    's3-confirm-arrived',
  },
  's3-students-cas': {
    's3-visa-decision',
    's3-students-purpose-prep',
    's3-students-housing-search',
    's3-flights-book',
  },
  's3-workers-cos': {
    's3-visa-decision',
    's3-workers-purpose-prep',
    's3-workers-housing-search',
    's3-flights-book',
  },
  's3-housing-search': {
    's3-scam-housing',
    's3-housing-lease',
    's3-housing-move-in',
    's3-flights-book',
  },
  's3-students-housing-search': {
    's3-scam-housing',
    's3-housing-lease',
    's3-housing-move-in',
    's3-flights-book',
  },
  's3-workers-housing-search': {
    's3-scam-housing',
    's3-housing-lease',
    's3-housing-move-in',
    's3-flights-book',
  },
  's3-flights-book': {
    's3-travel-day',
    's3-airport-transit',
    's3-confirm-arrived',
  },
};

/// Result of planning which later verified steps need a revisit.
class JourneyImpactPlan {
  const JourneyImpactPlan({
    required this.sourceTaskId,
    required this.sourceTitle,
    required this.affectedTaskIds,
    required this.affectedTitles,
    required this.changedFields,
    required this.memberSummary,
  });

  final String sourceTaskId;
  final String sourceTitle;
  final List<String> affectedTaskIds;
  final List<String> affectedTitles;
  final Set<String> changedFields;
  final String memberSummary;

  bool get isEmpty => affectedTaskIds.isEmpty;

  /// Compact companion / prompt fuel (no button instructions).
  String get companionAdvisory {
    if (isEmpty) return '';
    final steps = [
      for (var i = 0; i < affectedTaskIds.length; i++)
        '${i + 1}. ${affectedTitles[i]} (Journey → ${affectedTaskIds[i]})',
    ].join('\n');
    return 'Upstream step "$sourceTitle" changed. Member should revisit, '
        'in order:\n$steps';
  }
}

/// True when re-submitted text meaningfully differs from the prior answer.
bool submissionMeaningfullyChanged(String? prior, String? next) {
  final a = _normalizeSubmission(prior);
  final b = _normalizeSubmission(next);
  if (a.isEmpty && b.isEmpty) return false;
  return a != b;
}

String _normalizeSubmission(String? raw) =>
    (raw ?? '').trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

/// Ordered catalog position for stable "later than source" checks.
///
/// Why: use [JourneyCatalog.allTasks] (not pathway-filtered `tasksFor`) so
/// track-scoped sources like `s2-funding-self` still sort before Stage 3.
int journeyCatalogOrderIndex(String taskId) {
  final idx = JourneyCatalog.allTasks.indexWhere((t) => t.id == taskId);
  if (idx >= 0) {
    final stageNum = JourneyCatalog.stageById(
      JourneyCatalog.allTasks[idx].stageId,
    ).number;
    return stageNum * 10000 + idx;
  }
  return 1 << 20;
}

/// Plan which later **verified** tasks should move to needsRevision.
///
/// Selection = explicit edges from [sourceTaskId] ∪ field overlap on
/// [changedFields], restricted to tasks that appear after the source in
/// catalog order and are currently verified on [progress].
JourneyImpactPlan planUpstreamImpact({
  required String sourceTaskId,
  required JourneyProgress progress,
  Set<String> changedFields = const {},
  bool forceSourceFields = false,
}) {
  JourneyTaskState? source;
  for (final t in progress.tasks) {
    if (t.id == sourceTaskId) {
      source = t;
      break;
    }
  }
  JourneyTaskDef? sourceDef = source?.def;
  if (sourceDef == null) {
    for (final d in JourneyCatalog.allTasks) {
      if (d.id == sourceTaskId) {
        sourceDef = d;
        break;
      }
    }
  }
  final sourceTitle = sourceDef?.title ?? sourceTaskId;

  final fields = <String>{
    ...changedFields,
    if (forceSourceFields && sourceDef != null)
      ...resolveJourneyCollectFields(sourceDef),
  };

  final edgeTargets = kJourneyImpactEdges[sourceTaskId] ?? const <String>{};
  if (fields.isEmpty && edgeTargets.isEmpty) {
    return JourneyImpactPlan(
      sourceTaskId: sourceTaskId,
      sourceTitle: sourceTitle,
      affectedTaskIds: const [],
      affectedTitles: const [],
      changedFields: fields,
      memberSummary: '',
    );
  }

  final sourceOrder = journeyCatalogOrderIndex(sourceTaskId);

  final affected = <JourneyTaskState>[];
  for (final task in progress.tasks) {
    if (task.id == sourceTaskId) continue;
    if (task.status != JourneyTaskStatus.verified) continue;
    final order = journeyCatalogOrderIndex(task.id);
    if (order <= sourceOrder) continue;

    final viaEdge = edgeTargets.contains(task.id);
    final taskFields = resolveJourneyCollectFields(task.def).toSet();
    final viaFields =
        fields.isNotEmpty && taskFields.intersection(fields).isNotEmpty;
    if (viaEdge || viaFields) {
      affected.add(task);
    }
  }

  affected.sort(
    (a, b) =>
        journeyCatalogOrderIndex(a.id).compareTo(journeyCatalogOrderIndex(b.id)),
  );

  final ids = [for (final t in affected) t.id];
  final titles = [for (final t in affected) t.def.title];
  final summary = ids.isEmpty
      ? ''
      : 'You updated "$sourceTitle". Please revisit ${ids.length} later '
          'step${ids.length == 1 ? '' : 's'} so they match: '
          '${titles.join('; ')}.';

  return JourneyImpactPlan(
    sourceTaskId: sourceTaskId,
    sourceTitle: sourceTitle,
    affectedTaskIds: ids,
    affectedTitles: titles,
    changedFields: fields,
    memberSummary: summary,
  );
}

/// Apply [plan] onto [progress]: demote affected tasks and reopen stages.
///
/// Does **not** touch relocation milestones (booked/done stay as recorded).
void applyUpstreamImpactPlan(
  JourneyProgress progress,
  JourneyImpactPlan plan,
) {
  if (plan.isEmpty) return;

  final affectedStages = <String>{};
  for (final id in plan.affectedTaskIds) {
    JourneyTaskState? task;
    for (final t in progress.tasks) {
      if (t.id == id) {
        task = t;
        break;
      }
    }
    if (task == null) continue;
    task.status = JourneyTaskStatus.needsRevision;
    task.completedAt = null;
    task.aiAuditFeedback =
        'Needs a fresh check after you updated "${plan.sourceTitle}".';
    affectedStages.add(task.def.stageId);
  }

  for (final stageId in affectedStages) {
    if (progress.statusFor(stageId) == JourneyStageUiStatus.completed) {
      progress.stageStatus[stageId] = JourneyStageUiStatus.active;
    }
  }

  // Point the member at the earliest impacted stage.
  String? earliest;
  var earliestNum = 1 << 20;
  for (final stageId in affectedStages) {
    JourneyStageDef? stage;
    for (final s in JourneyCatalog.stages) {
      if (s.id == stageId) {
        stage = s;
        break;
      }
    }
    if (stage == null) continue;
    if (stage.number < earliestNum) {
      earliestNum = stage.number;
      earliest = stageId;
    }
  }
  if (earliest != null) {
    progress.activeStageId = earliest;
  }

  progress.lastImpactAdvisory = plan.memberSummary;
  progress.lastImpactTaskIds
    ..clear()
    ..addAll(plan.affectedTaskIds);
  progress.lastImpactCompanionAdvisory = plan.companionAdvisory;
}
