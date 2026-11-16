/// Workspace calendar + notes models (month-keyed Firestore).
library;

enum WorkspaceEventSource { journey, aiRule, manual }

enum WorkspaceEventStatus { pending, done, missed }

class WorkspaceCalendarEvent {
  WorkspaceCalendarEvent({
    required this.id,
    required this.title,
    required this.dueAt,
    required this.source,
    this.journeyTaskId,
    this.ruleKey,
    this.status = WorkspaceEventStatus.pending,
    this.critical = false,
    this.colorState = 'normal',
    this.delayCause,
  });

  final String id;
  final String title;
  final DateTime dueAt;
  final WorkspaceEventSource source;
  final String? journeyTaskId;
  final String? ruleKey;
  final WorkspaceEventStatus status;
  final bool critical;
  final String colorState;

  /// `external` | `user` — external delays do not pause Workspace streak.
  final String? delayCause;

  bool get isMissed =>
      status == WorkspaceEventStatus.missed || colorState == 'missed';

  Map<String, dynamic> toFirestore() => {
        'id': id,
        'title': title,
        'dueAt': dueAt.toUtc().toIso8601String(),
        'source': switch (source) {
          WorkspaceEventSource.journey => 'journey',
          WorkspaceEventSource.aiRule => 'ai_rule',
          WorkspaceEventSource.manual => 'manual',
        },
        if (journeyTaskId != null) 'journeyTaskId': journeyTaskId,
        if (ruleKey != null) 'ruleKey': ruleKey,
        'status': status.name,
        'critical': critical,
        'colorState': colorState,
        if (delayCause != null && delayCause!.isNotEmpty)
          'delayCause': delayCause,
      };

  static WorkspaceCalendarEvent fromMap(Map<String, dynamic> data) {
    return WorkspaceCalendarEvent(
      id: '${data['id'] ?? ''}',
      title: '${data['title'] ?? ''}',
      dueAt: _parseTime(data['dueAt']) ?? DateTime.now().toUtc(),
      source: _parseSource('${data['source']}'),
      journeyTaskId: data['journeyTaskId'] as String?,
      ruleKey: data['ruleKey'] as String?,
      status: _parseStatus('${data['status']}'),
      critical: data['critical'] == true,
      colorState: '${data['colorState'] ?? 'normal'}',
      delayCause: data['delayCause'] == null
          ? null
          : '${data['delayCause']}'.trim(),
    );
  }
}

class WorkspaceMonthDoc {
  WorkspaceMonthDoc({
    required this.monthId,
    List<WorkspaceCalendarEvent>? events,
    this.updatedAt,
    this.schemaVersion = 1,
  }) : events = events ?? [];

  final String monthId;
  final List<WorkspaceCalendarEvent> events;
  final DateTime? updatedAt;
  final int schemaVersion;

  static String monthIdFor(DateTime d) {
    final y = d.year.toString().padLeft(4, '0');
    final m = d.month.toString().padLeft(2, '0');
    return '$y-$m';
  }
}

class WorkspaceNoteLink {
  WorkspaceNoteLink({
    required this.url,
    this.title,
    this.previewStatus = 'pending',
  });

  final String url;
  final String? title;
  final String previewStatus;

  Map<String, dynamic> toFirestore() => {
        'url': url,
        if (title != null) 'title': title,
        'previewStatus': previewStatus,
      };

  static WorkspaceNoteLink fromMap(Map<String, dynamic> data) =>
      WorkspaceNoteLink(
        url: '${data['url'] ?? ''}',
        title: data['title'] as String?,
        previewStatus: '${data['previewStatus'] ?? 'pending'}',
      );
}

class WorkspaceNote {
  WorkspaceNote({
    required this.id,
    required this.body,
    this.topic,
    List<String>? tags,
    List<WorkspaceNoteLink>? links,
    this.piiRedacted = false,
    this.organizedAt,
    this.createdAt,
    this.updatedAt,
  })  : tags = tags ?? [],
        links = links ?? [];

  final String id;
  final String body;
  final String? topic;
  final List<String> tags;
  final List<WorkspaceNoteLink> links;
  final bool piiRedacted;
  final DateTime? organizedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Map<String, dynamic> toFirestoreCreate() => {
        'body': body,
        if (topic != null) 'topic': topic,
        'tags': tags,
        'links': links.map((e) => e.toFirestore()).toList(),
        'piiRedacted': piiRedacted,
        if (organizedAt != null)
          'organizedAt': organizedAt!.toUtc().toIso8601String(),
        'createdAt': DateTime.now().toUtc().toIso8601String(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      };

  static WorkspaceNote fromFirestore(String id, Map<String, dynamic> data) {
    final rawLinks = data['links'];
    final links = <WorkspaceNoteLink>[];
    if (rawLinks is List) {
      for (final item in rawLinks) {
        if (item is Map) {
          links.add(
            WorkspaceNoteLink.fromMap(Map<String, dynamic>.from(item)),
          );
        }
      }
    }
    final rawTags = data['tags'];
    return WorkspaceNote(
      id: id,
      body: '${data['body'] ?? ''}',
      topic: data['topic'] as String?,
      tags: rawTags is List ? rawTags.map((e) => '$e').toList() : [],
      links: links,
      piiRedacted: data['piiRedacted'] == true,
      organizedAt: _parseTime(data['organizedAt']),
      createdAt: _parseTime(data['createdAt']),
      updatedAt: _parseTime(data['updatedAt']),
    );
  }
}

class WorkspaceMetaState {
  WorkspaceMetaState({
    this.targetArrivalAt,
    this.targetRelocationLabel,
    this.consistencyStreak = 0,
    this.streakPaused = false,
    this.criticalMissCount = 0,
    this.fallingBehindAt,
    this.lastNotesActivityAt,
    this.rescueCopy,
  });

  final DateTime? targetArrivalAt;
  final String? targetRelocationLabel;
  final int consistencyStreak;
  final bool streakPaused;
  final int criticalMissCount;
  final DateTime? fallingBehindAt;
  final DateTime? lastNotesActivityAt;
  final String? rescueCopy;

  bool get isFallingBehind =>
      fallingBehindAt != null || criticalMissCount >= 2;

  static WorkspaceMetaState fromFirestore(Map<String, dynamic>? data) {
    if (data == null) return WorkspaceMetaState();
    return WorkspaceMetaState(
      targetArrivalAt: _parseTime(data['targetArrivalAt']),
      targetRelocationLabel: data['targetRelocationLabel'] as String?,
      consistencyStreak: (data['consistencyStreak'] as num?)?.toInt() ?? 0,
      streakPaused: data['streakPaused'] == true,
      criticalMissCount: (data['criticalMissCount'] as num?)?.toInt() ?? 0,
      fallingBehindAt: _parseTime(data['fallingBehindAt']),
      lastNotesActivityAt: _parseTime(data['lastNotesActivityAt']),
      rescueCopy: data['rescueCopy'] as String?,
    );
  }
}

/// Client-side PII mask before any note write (ISO-minded first pass).
String maskWorkspacePii(String input) {
  var out = input;
  // Why: block obvious card / passport dumps before Firestore sync.
  out = out.replaceAllMapped(
    RegExp(r'\b(?:\d[ -]*?){13,19}\b'),
    (_) => '[card number removed]',
  );
  out = out.replaceAllMapped(
    RegExp(r'\b[A-Z]{1,2}\d{6,9}\b', caseSensitive: false),
    (_) => '[passport number removed]',
  );
  out = out.replaceAllMapped(
    RegExp(r'\b\d{3}-\d{2}-\d{4}\b'),
    (_) => '[ID number removed]',
  );
  return out;
}

WorkspaceEventSource _parseSource(String raw) {
  switch (raw) {
    case 'ai_rule':
      return WorkspaceEventSource.aiRule;
    case 'manual':
      return WorkspaceEventSource.manual;
    default:
      return WorkspaceEventSource.journey;
  }
}

WorkspaceEventStatus _parseStatus(String raw) {
  switch (raw) {
    case 'done':
      return WorkspaceEventStatus.done;
    case 'missed':
      return WorkspaceEventStatus.missed;
    default:
      return WorkspaceEventStatus.pending;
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
