/// Workspace calendar + notes + documents models (month-keyed Firestore).
library;

import 'package:gudgide/features/workspace/workspace_document_catalog.dart';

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
    this.linkedGoalId,
    this.status = WorkspaceEventStatus.pending,
    this.critical = false,
    this.colorState = 'normal',
    this.delayCause,
    this.remindAt,
    this.notes,
  });

  final String id;
  final String title;
  final DateTime dueAt;
  final WorkspaceEventSource source;
  final String? journeyTaskId;
  final String? ruleKey;

  /// When set, this manual event is a Path A Goals check-in reminder.
  final String? linkedGoalId;
  final WorkspaceEventStatus status;
  final bool critical;
  final String colorState;

  /// `external` | `user` — external delays do not pause Workspace streak.
  final String? delayCause;

  /// Optional member/AI override for when the local reminder fires.
  /// Null → default lead (~2d critical / 12h non-critical) before [dueAt].
  final DateTime? remindAt;

  /// Member free-text context (what / where / why). Sticky across rebuild.
  final String? notes;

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
        if (linkedGoalId != null && linkedGoalId!.trim().isNotEmpty)
          'linkedGoalId': linkedGoalId!.trim(),
        'status': status.name,
        'critical': critical,
        'colorState': colorState,
        if (delayCause != null && delayCause!.isNotEmpty)
          'delayCause': delayCause,
        if (remindAt != null) 'remindAt': remindAt!.toUtc().toIso8601String(),
        if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
      };

  static WorkspaceCalendarEvent fromMap(Map<String, dynamic> data) {
    final rawNotes = data['notes'] == null ? null : '${data['notes']}'.trim();
    return WorkspaceCalendarEvent(
      id: '${data['id'] ?? ''}',
      title: '${data['title'] ?? ''}',
      dueAt: _parseTime(data['dueAt']) ?? DateTime.now().toUtc(),
      source: _parseSource('${data['source']}'),
      journeyTaskId: data['journeyTaskId'] as String?,
      ruleKey: data['ruleKey'] as String?,
      linkedGoalId: _optionalTrimmedString(data['linkedGoalId']),
      status: _parseStatus('${data['status']}'),
      critical: data['critical'] == true,
      colorState: '${data['colorState'] ?? 'normal'}',
      delayCause: data['delayCause'] == null
          ? null
          : '${data['delayCause']}'.trim(),
      remindAt: _parseTime(data['remindAt']),
      notes: (rawNotes == null || rawNotes.isEmpty) ? null : rawNotes,
    );
  }

  WorkspaceCalendarEvent copyWith({
    String? id,
    String? title,
    DateTime? dueAt,
    WorkspaceEventSource? source,
    String? journeyTaskId,
    String? ruleKey,
    String? linkedGoalId,
    WorkspaceEventStatus? status,
    bool? critical,
    String? colorState,
    String? delayCause,
    DateTime? remindAt,
    String? notes,
    bool clearRemindAt = false,
    bool clearDelayCause = false,
    bool clearNotes = false,
    bool clearLinkedGoalId = false,
  }) {
    return WorkspaceCalendarEvent(
      id: id ?? this.id,
      title: title ?? this.title,
      dueAt: dueAt ?? this.dueAt,
      source: source ?? this.source,
      journeyTaskId: journeyTaskId ?? this.journeyTaskId,
      ruleKey: ruleKey ?? this.ruleKey,
      linkedGoalId:
          clearLinkedGoalId ? null : (linkedGoalId ?? this.linkedGoalId),
      status: status ?? this.status,
      critical: critical ?? this.critical,
      colorState: colorState ?? this.colorState,
      delayCause: clearDelayCause ? null : (delayCause ?? this.delayCause),
      remindAt: clearRemindAt ? null : (remindAt ?? this.remindAt),
      notes: clearNotes ? null : (notes ?? this.notes),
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

enum WorkspaceDocumentStatus { uploaded, needsRecheck }

class WorkspaceDocument {
  WorkspaceDocument({
    required this.id,
    required this.checklistItemId,
    required this.title,
    List<String>? sectionTags,
    this.status = WorkspaceDocumentStatus.uploaded,
    this.storagePath,
    this.downloadUrl,
    this.contentType,
    this.journeyTaskId,
    this.profileField,
    this.holderName,
    this.dateOfBirth,
    this.documentNumber,
    this.expiresAt,
    this.lastCheckAt,
    this.lastCheckSummary,
    this.memberPurpose,
    this.memberPurposeNote,
    this.createdAt,
    this.updatedAt,
    this.schemaVersion = 1,
  }) : sectionTags = sectionTags ?? [];

  final String id;
  final String checklistItemId;
  final String title;
  final List<String> sectionTags;
  final WorkspaceDocumentStatus status;
  final String? storagePath;
  final String? downloadUrl;
  final String? contentType;
  final String? journeyTaskId;
  final String? profileField;
  final String? holderName;
  final String? dateOfBirth;
  final String? documentNumber;
  final DateTime? expiresAt;
  final DateTime? lastCheckAt;
  final String? lastCheckSummary;

  /// Add-other purpose id for AI / vault context (`application_evidence`, …).
  final String? memberPurpose;

  /// Free-text "what this is for" from Add other.
  final String? memberPurposeNote;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int schemaVersion;

  bool get hasFile =>
      (downloadUrl != null && downloadUrl!.trim().isNotEmpty) ||
      (storagePath != null && storagePath!.startsWith('local://'));

  bool get isVideo {
    final ct = (contentType ?? '').toLowerCase();
    return ct.startsWith('video/');
  }

  Map<String, dynamic> toFirestore() => {
        'checklistItemId': checklistItemId,
        'title': title,
        'sectionTags': sectionTags,
        'status': status == WorkspaceDocumentStatus.needsRecheck
            ? 'needs_recheck'
            : 'uploaded',
        if (storagePath != null) 'storagePath': storagePath,
        if (downloadUrl != null) 'downloadUrl': downloadUrl,
        if (contentType != null) 'contentType': contentType,
        if (journeyTaskId != null) 'journeyTaskId': journeyTaskId,
        if (profileField != null) 'profileField': profileField,
        if (holderName != null) 'holderName': holderName,
        if (dateOfBirth != null) 'dateOfBirth': dateOfBirth,
        if (documentNumber != null) 'documentNumber': documentNumber,
        if (expiresAt != null) 'expiresAt': expiresAt!.toUtc().toIso8601String(),
        if (lastCheckAt != null)
          'lastCheckAt': lastCheckAt!.toUtc().toIso8601String(),
        if (lastCheckSummary != null) 'lastCheckSummary': lastCheckSummary,
        if (memberPurpose != null && memberPurpose!.trim().isNotEmpty)
          'memberPurpose': memberPurpose!.trim(),
        if (memberPurposeNote != null && memberPurposeNote!.trim().isNotEmpty)
          'memberPurposeNote': memberPurposeNote!.trim(),
        'schemaVersion': schemaVersion,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
        'createdAt':
            (createdAt ?? DateTime.now().toUtc()).toUtc().toIso8601String(),
      };

  static WorkspaceDocument fromFirestore(String id, Map<String, dynamic> data) {
    final rawTags = data['sectionTags'];
    return WorkspaceDocument(
      id: id,
      checklistItemId: '${data['checklistItemId'] ?? ''}',
      title: '${data['title'] ?? ''}',
      sectionTags:
          rawTags is List ? rawTags.map((e) => '$e').toList() : const [],
      status: '${data['status']}' == 'needs_recheck'
          ? WorkspaceDocumentStatus.needsRecheck
          : WorkspaceDocumentStatus.uploaded,
      storagePath: data['storagePath'] as String?,
      downloadUrl: data['downloadUrl'] as String?,
      contentType: data['contentType'] as String?,
      journeyTaskId: data['journeyTaskId'] as String?,
      profileField: data['profileField'] as String?,
      holderName: data['holderName'] as String?,
      dateOfBirth: data['dateOfBirth'] as String?,
      documentNumber: data['documentNumber'] as String?,
      expiresAt: _parseTime(data['expiresAt']),
      lastCheckAt: _parseTime(data['lastCheckAt']),
      lastCheckSummary: data['lastCheckSummary'] as String?,
      memberPurpose: data['memberPurpose'] == null
          ? null
          : '${data['memberPurpose']}'.trim(),
      memberPurposeNote: data['memberPurposeNote'] == null
          ? null
          : '${data['memberPurposeNote']}'.trim(),
      createdAt: _parseTime(data['createdAt']),
      updatedAt: _parseTime(data['updatedAt']),
      schemaVersion: (data['schemaVersion'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Computed checklist row for Documents UI (catalog + vault + Profile link).
enum WorkspaceChecklistStatus { missing, uploaded, needsRecheck }

class WorkspaceChecklistRow {
  const WorkspaceChecklistRow({
    required this.item,
    required this.status,
    this.document,
    this.satisfiedByProfile = false,
  });

  final WorkspaceDocCatalogItem item;
  final WorkspaceChecklistStatus status;
  final WorkspaceDocument? document;
  final bool satisfiedByProfile;
}

class WorkspaceDocReadiness {
  const WorkspaceDocReadiness({
    required this.total,
    required this.ready,
    required this.missing,
    required this.needsRecheck,
  });

  final int total;
  final int ready;
  final int missing;
  final int needsRecheck;

  double get progress => total == 0 ? 0 : ready / total;
}

WorkspaceDocReadiness computeDocReadiness(List<WorkspaceChecklistRow> rows) {
  var ready = 0;
  var missing = 0;
  var needsRecheck = 0;
  for (final row in rows) {
    switch (row.status) {
      case WorkspaceChecklistStatus.uploaded:
        ready += 1;
      case WorkspaceChecklistStatus.missing:
        missing += 1;
      case WorkspaceChecklistStatus.needsRecheck:
        needsRecheck += 1;
    }
  }
  return WorkspaceDocReadiness(
    total: rows.length,
    ready: ready,
    missing: missing,
    needsRecheck: needsRecheck,
  );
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

String? _optionalTrimmedString(dynamic value) {
  if (value == null) return null;
  final trimmed = '$value'.trim();
  return trimmed.isEmpty ? null : trimmed;
}
