/// Path A-safe durable goals (Phases 2–3). Planning only — not immigration advice.
library;

enum WorkspaceGoalType {
  relocateSelfFund,
  houseDeposit,
  car,
  holiday,
  other,
}

enum WorkspaceGoalStatus { active, paused, completed, cancelled }

enum WorkspacePlanStatus { draft, active, completed, cancelled }

class WorkspaceGoal {
  WorkspaceGoal({
    required this.id,
    required this.type,
    required this.title,
    this.targetAmount,
    this.currency = 'GBP',
    this.targetDate,
    this.status = WorkspaceGoalStatus.active,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final WorkspaceGoalType type;
  final String title;
  final double? targetAmount;
  final String currency;
  final DateTime? targetDate;
  final WorkspaceGoalStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String get typeLabel => switch (type) {
        WorkspaceGoalType.relocateSelfFund => 'Relocation savings',
        WorkspaceGoalType.houseDeposit => 'House deposit',
        WorkspaceGoalType.car => 'Car',
        WorkspaceGoalType.holiday => 'Holiday',
        WorkspaceGoalType.other => 'Other goal',
      };

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'type': type.name,
        'title': title,
        if (targetAmount != null) 'targetAmount': targetAmount,
        'currency': currency,
        if (targetDate != null) 'targetDate': targetDate!.toUtc().toIso8601String(),
        'status': status.name,
        if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  static WorkspaceGoal fromMap(String id, Map<String, dynamic> data) {
    return WorkspaceGoal(
      id: id,
      type: _parseType('${data['type']}'),
      title: '${data['title'] ?? ''}'.trim().isEmpty
          ? 'Goal'
          : '${data['title']}'.trim(),
      targetAmount: _parseDouble(data['targetAmount']),
      currency: '${data['currency'] ?? 'GBP'}',
      targetDate: _parseTime(data['targetDate']),
      status: _parseGoalStatus('${data['status']}'),
      createdAt: _parseTime(data['createdAt']),
      updatedAt: _parseTime(data['updatedAt']),
    );
  }
}

class WorkspacePlan {
  WorkspacePlan({
    required this.id,
    required this.goalId,
    required this.strategySummary,
    this.assumptions = const [],
    this.reviewCadence = 'monthly',
    this.lastReviewedAt,
    this.status = WorkspacePlanStatus.active,
    this.contingencyNotes = '',
    this.alternativePaths = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String goalId;
  final String strategySummary;
  final List<String> assumptions;
  final String reviewCadence;
  final DateTime? lastReviewedAt;
  final WorkspacePlanStatus status;

  /// Path A: free-text contingencies — not branching eligibility advice.
  final String contingencyNotes;
  final List<String> alternativePaths;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'goalId': goalId,
        'strategySummary': strategySummary,
        'assumptions': assumptions,
        'reviewCadence': reviewCadence,
        if (lastReviewedAt != null)
          'lastReviewedAt': lastReviewedAt!.toUtc().toIso8601String(),
        'status': status.name,
        'contingencyNotes': contingencyNotes,
        'alternativePaths': alternativePaths,
        if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
      };

  static WorkspacePlan fromMap(String id, Map<String, dynamic> data) {
    return WorkspacePlan(
      id: id,
      goalId: '${data['goalId'] ?? ''}',
      strategySummary: '${data['strategySummary'] ?? ''}',
      assumptions: _stringList(data['assumptions']),
      reviewCadence: '${data['reviewCadence'] ?? 'monthly'}',
      lastReviewedAt: _parseTime(data['lastReviewedAt']),
      status: _parsePlanStatus('${data['status']}'),
      contingencyNotes: '${data['contingencyNotes'] ?? ''}',
      alternativePaths: _stringList(data['alternativePaths']),
      createdAt: _parseTime(data['createdAt']),
      updatedAt: _parseTime(data['updatedAt']),
    );
  }
}

class WorkspaceCheckin {
  WorkspaceCheckin({
    required this.id,
    required this.planId,
    required this.goalId,
    required this.at,
    this.actualValue,
    this.onTrack = true,
    this.memberNote = '',
    this.adjustment = '',
  });

  final String id;
  final String planId;
  final String goalId;
  final DateTime at;
  final double? actualValue;
  final bool onTrack;
  final String memberNote;
  final String adjustment;

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'planId': planId,
        'goalId': goalId,
        'at': at.toUtc().toIso8601String(),
        if (actualValue != null) 'actualValue': actualValue,
        'onTrack': onTrack,
        'memberNote': memberNote,
        'adjustment': adjustment,
      };

  static WorkspaceCheckin fromMap(String id, Map<String, dynamic> data) {
    return WorkspaceCheckin(
      id: id,
      planId: '${data['planId'] ?? ''}',
      goalId: '${data['goalId'] ?? ''}',
      at: _parseTime(data['at']) ?? DateTime.now().toUtc(),
      actualValue: _parseDouble(data['actualValue']),
      onTrack: data['onTrack'] != false,
      memberNote: '${data['memberNote'] ?? ''}',
      adjustment: '${data['adjustment'] ?? ''}',
    );
  }
}

WorkspaceGoalType _parseType(String raw) {
  for (final v in WorkspaceGoalType.values) {
    if (v.name == raw) return v;
  }
  return WorkspaceGoalType.other;
}

WorkspaceGoalStatus _parseGoalStatus(String raw) {
  for (final v in WorkspaceGoalStatus.values) {
    if (v.name == raw) return v;
  }
  return WorkspaceGoalStatus.active;
}

WorkspacePlanStatus _parsePlanStatus(String raw) {
  for (final v in WorkspacePlanStatus.values) {
    if (v.name == raw) return v;
  }
  return WorkspacePlanStatus.active;
}

double? _parseDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse('$value');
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

List<String> _stringList(dynamic raw) {
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      if ('$item'.trim().isNotEmpty) '$item'.trim(),
  ];
}
