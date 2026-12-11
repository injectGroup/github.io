/// Task-anchored Chapters resume cursor (JRN-002).
///
/// Why: store task ids, never beatIndex — revisions cannot leave a stale index.
class ChaptersCursor {
  const ChaptersCursor({
    required this.stageId,
    this.lastCompletedTaskId,
  });

  final String stageId;

  /// Last verified/self-attested task id, or [kChaptersIntroAck] after StageIntro.
  final String? lastCompletedTaskId;

  /// Sentinel: member entered the stage intro; no task completed yet.
  static const String kChaptersIntroAck = '__intro__';

  /// Sentinel: member dismissed the stage medal celebration for [stageId].
  static const String kChaptersMedalAckPrefix = '__medal__';

  static String medalAckFor(String stageId) => '$kChaptersMedalAckPrefix$stageId';

  bool get introAcknowledged =>
      lastCompletedTaskId != null &&
      lastCompletedTaskId != '';

  bool isMedalAcknowledged(String stageId) =>
      lastCompletedTaskId == medalAckFor(stageId);

  Map<String, dynamic> toFirestore() => {
        'stageId': stageId,
        if (lastCompletedTaskId != null) 'lastCompletedTaskId': lastCompletedTaskId,
      };

  static ChaptersCursor? fromFirestore(dynamic raw) {
    if (raw is! Map) return null;
    final stageId = '${raw['stageId'] ?? ''}'.trim();
    if (stageId.isEmpty) return null;
    final last = raw['lastCompletedTaskId'];
    final lastId = last == null ? null : '$last'.trim();
    return ChaptersCursor(
      stageId: stageId,
      lastCompletedTaskId:
          (lastId == null || lastId.isEmpty) ? null : lastId,
    );
  }

  ChaptersCursor copyWith({
    String? stageId,
    String? lastCompletedTaskId,
    bool clearLastCompleted = false,
  }) {
    return ChaptersCursor(
      stageId: stageId ?? this.stageId,
      lastCompletedTaskId: clearLastCompleted
          ? null
          : (lastCompletedTaskId ?? this.lastCompletedTaskId),
    );
  }
}
