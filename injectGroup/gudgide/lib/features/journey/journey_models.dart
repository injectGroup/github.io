import 'package:gudgide/core/constants.dart';

/// Journey task kinds (learn → submit → AI verify, or advisor HITL).
enum JourneyTaskKind {
  learn,
  submitText,
  submitFile,
  calculator,
  advisorCheckpoint,
}

enum JourneyTaskStatus {
  locked,
  available,
  submitted,
  verified,
  needsRevision,
}

enum JourneyStageUiStatus {
  locked,
  active,
  completed,
  comingSoon,

  /// User jumped ahead; prior stages need optional backfill for credibility.
  skippedUnverified,
}

class JourneyStageDef {
  const JourneyStageDef({
    required this.id,
    required this.number,
    required this.title,
    required this.summary,
    this.comingSoon = false,
  });

  final String id;
  final int number;
  final String title;
  final String summary;
  final bool comingSoon;
}

class JourneyTaskDef {
  const JourneyTaskDef({
    required this.id,
    required this.stageId,
    required this.title,
    required this.whyItMatters,
    required this.kind,
    this.pathwayScope = 'all',
    this.trackId,
    this.trackKey,
    this.setsTrackKey,
    this.setsTrackValue,
    this.learnBody,
    this.badgeOnVerify,
  });

  final String id;
  final String stageId;
  final String title;
  final String whyItMatters;
  final JourneyTaskKind kind;

  /// `all` or a [MigrationPathway.name].
  final String pathwayScope;

  /// When set, task only appears if `selectedTracks[trackKey] == trackId`.
  final String? trackId;
  final String? trackKey;

  /// Calculator / diagnostic may set a track on the journey doc.
  final String? setsTrackKey;
  final String? setsTrackValue;

  final String? learnBody;
  final String? badgeOnVerify;

  bool matchesPathway(MigrationPathway? pathway) {
    if (pathwayScope == 'all') return true;
    if (pathway == null) return pathwayScope == 'other';
    return pathwayScope == pathway.name;
  }

  bool matchesTracks(Map<String, String> selectedTracks) {
    if (trackKey == null || trackId == null) return true;
    return selectedTracks[trackKey!] == trackId;
  }
}

class JourneyTaskState {
  JourneyTaskState({
    required this.id,
    required this.def,
    this.status = JourneyTaskStatus.locked,
    this.submissionText = '',
    this.attachedFileUrl = '',
    this.aiAuditFeedback = '',
    this.completedAt,
  });

  final String id;
  final JourneyTaskDef def;
  JourneyTaskStatus status;
  String submissionText;
  String attachedFileUrl;
  String aiAuditFeedback;
  DateTime? completedAt;

  factory JourneyTaskState.fromFirestore(
    Map<String, dynamic> data,
    JourneyTaskDef def,
  ) {
    return JourneyTaskState(
      id: def.id,
      def: def,
      status: _parseTaskStatus(data['status'] as String?),
      submissionText: '${data['submissionText'] ?? ''}',
      attachedFileUrl: '${data['attachedFileUrl'] ?? ''}',
      aiAuditFeedback: '${data['aiAuditFeedback'] ?? ''}',
      completedAt: _parseTime(data['completedAt']),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'stageId': def.stageId,
        'pathwayScope': def.pathwayScope,
        'trackId': def.trackId,
        'title': def.title,
        'kind': def.kind.name,
        'status': status.name,
        'submissionText': submissionText,
        'attachedFileUrl': attachedFileUrl,
        'aiAuditFeedback': aiAuditFeedback,
        if (completedAt != null) 'completedAt': completedAt!.toIso8601String(),
        'whyItMatters': def.whyItMatters,
      };
}

class JourneyProgress {
  JourneyProgress({
    this.pathway,
    this.corridor = Corridor.nigeria,
    this.readinessStage,
    this.activeStageId = 'stage-1',
    Map<String, JourneyStageUiStatus>? stageStatus,
    Map<String, String>? selectedTracks,
    this.arrivedAt,
    this.targetRelocationLabel,
    List<String>? badges,
    List<JourneyTaskState>? tasks,
    this.shareStageWinInChat = false,
    this.entryStageId,
  })  : stageStatus = stageStatus ?? {},
        selectedTracks = selectedTracks ?? {},
        badges = badges ?? [],
        tasks = tasks ?? [];

  MigrationPathway? pathway;
  Corridor corridor;
  String? readinessStage;
  String activeStageId;
  Map<String, JourneyStageUiStatus> stageStatus;
  Map<String, String> selectedTracks;
  DateTime? arrivedAt;
  String? targetRelocationLabel;
  List<String> badges;
  List<JourneyTaskState> tasks;
  bool shareStageWinInChat;

  /// Onboarding pin: `stage-1` … `stage-5` (where the user starts).
  String? entryStageId;

  JourneyStageUiStatus statusFor(String stageId) =>
      stageStatus[stageId] ?? JourneyStageUiStatus.locked;

  List<JourneyTaskState> tasksForStage(String stageId) =>
      tasks.where((t) => t.def.stageId == stageId).toList();

  bool get hasSkippedUnverified =>
      stageStatus.values.contains(JourneyStageUiStatus.skippedUnverified);

  /// Credibility for mentorship-style community posts after backfill / Trailblazer.
  bool get journeyCredibilityReady =>
      badges.contains('Trailblazer') || !hasSkippedUnverified;
}

JourneyTaskStatus _parseTaskStatus(String? raw) {
  for (final v in JourneyTaskStatus.values) {
    if (v.name == raw) return v;
  }
  // Legacy / seed aliases
  switch (raw) {
    case 'needs_revision':
      return JourneyTaskStatus.needsRevision;
    default:
      return JourneyTaskStatus.locked;
  }
}

DateTime? _parseTime(dynamic value) {
  if (value == null) return null;
  if (value is DateTime) return value;
  if (value is String) return DateTime.tryParse(value);
  try {
    return (value as dynamic).toDate() as DateTime?;
  } catch (_) {
    return null;
  }
}

String journeyTaskStatusFirestore(JourneyTaskStatus s) => switch (s) {
      JourneyTaskStatus.needsRevision => 'needs_revision',
      _ => s.name,
    };

String journeyStageStatusFirestore(JourneyStageUiStatus s) => switch (s) {
      JourneyStageUiStatus.comingSoon => 'coming_soon',
      JourneyStageUiStatus.skippedUnverified => 'skipped_unverified',
      _ => s.name,
    };

JourneyStageUiStatus parseStageStatus(String? raw) {
  switch (raw) {
    case 'active':
      return JourneyStageUiStatus.active;
    case 'completed':
      return JourneyStageUiStatus.completed;
    case 'coming_soon':
      return JourneyStageUiStatus.comingSoon;
    case 'skipped_unverified':
      return JourneyStageUiStatus.skippedUnverified;
    default:
      return JourneyStageUiStatus.locked;
  }
}
