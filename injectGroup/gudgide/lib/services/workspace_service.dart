import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/workspace_local_notifications.dart';
import 'package:uuid/uuid.dart';

/// Firestore + Functions access for Workspace calendar and notes.
class WorkspaceService {
  WorkspaceService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    FirebaseAuth? auth,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance,
        _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final FirebaseAuth _auth;
  final _uuid = const Uuid();
  final _localNotifs = WorkspaceLocalNotifications();

  String? get _uid => _auth.currentUser?.uid;

  DocumentReference<Map<String, dynamic>> _monthRef(String uid, String monthId) =>
      _db
          .collection('users')
          .doc(uid)
          .collection('workspaceCalendar')
          .doc(monthId);

  CollectionReference<Map<String, dynamic>> _notesCol(String uid) =>
      _db.collection('users').doc(uid).collection('workspaceNotes');

  DocumentReference<Map<String, dynamic>> _metaRef(String uid) => _db
      .collection('users')
      .doc(uid)
      .collection('workspaceMeta')
      .doc('state');

  Stream<WorkspaceMonthDoc> watchMonth(DateTime month) {
    final uid = _uid;
    if (uid == null) {
      return Stream.value(WorkspaceMonthDoc(monthId: WorkspaceMonthDoc.monthIdFor(month)));
    }
    final monthId = WorkspaceMonthDoc.monthIdFor(month);
    return _monthRef(uid, monthId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) {
        return WorkspaceMonthDoc(monthId: monthId);
      }
      final data = snap.data()!;
      final raw = data['events'];
      final events = <WorkspaceCalendarEvent>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            events.add(
              WorkspaceCalendarEvent.fromMap(Map<String, dynamic>.from(item)),
            );
          }
        }
      }
      events.sort((a, b) => a.dueAt.compareTo(b.dueAt));
      return WorkspaceMonthDoc(
        monthId: monthId,
        events: events,
        updatedAt: _parseTs(data['updatedAt']),
        schemaVersion: (data['schemaVersion'] as num?)?.toInt() ?? 1,
      );
    });
  }

  Stream<List<WorkspaceNote>> watchNotes() {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _notesCol(uid)
        .orderBy('updatedAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snap) {
      return snap.docs
          .map((d) => WorkspaceNote.fromFirestore(d.id, d.data()))
          .toList();
    });
  }

  Stream<WorkspaceMetaState> watchMeta() {
    final uid = _uid;
    if (uid == null) return Stream.value(WorkspaceMetaState());
    return _metaRef(uid).snapshots().map((snap) {
      return WorkspaceMetaState.fromFirestore(snap.data());
    });
  }

  /// Ensure month doc exists; mirror active Journey stage tasks locally.
  Future<void> ensureMonthAndMirrorJourney(
    SessionState session, {
    DateTime? month,
  }) async {
    final uid = _uid;
    if (uid == null) return;
    final m = month ?? DateTime.now();
    final monthId = WorkspaceMonthDoc.monthIdFor(m);
    final ref = _monthRef(uid, monthId);
    final snap = await ref.get();
    final existing = <WorkspaceCalendarEvent>[];
    if (snap.exists && snap.data() != null) {
      final raw = snap.data()!['events'];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            existing.add(
              WorkspaceCalendarEvent.fromMap(Map<String, dynamic>.from(item)),
            );
          }
        }
      }
    }

    final progress = session.journey;
    final merged = List<WorkspaceCalendarEvent>.from(existing);
    if (progress != null) {
      final activeId = progress.activeStageId;
      final stageTasks = progress.tasksForStage(activeId);
      final now = DateTime.now().toUtc();
      for (final task in stageTasks) {
        final eventId = 'journey_${task.id}';
        final idx = merged.indexWhere((e) => e.id == eventId);
        final status = _statusFromTask(task.status);
        final due = _defaultDueForTask(task, now, m);
        final color = status == WorkspaceEventStatus.missed
            ? 'missed'
            : status == WorkspaceEventStatus.done
                ? 'done'
                : 'normal';
        final event = WorkspaceCalendarEvent(
          id: eventId,
          title: task.def.title,
          dueAt: due,
          source: WorkspaceEventSource.journey,
          journeyTaskId: task.id,
          status: status,
          critical: task.def.kind == JourneyTaskKind.advisorCheckpoint ||
              task.def.kind == JourneyTaskKind.submitFile,
          colorState: color,
        );
        if (idx >= 0) {
          // Preserve rule/manual events; refresh journey mirror fields.
          merged[idx] = event;
        } else if (due.year == m.year && due.month == m.month) {
          merged.add(event);
        }
      }
    }

    await ref.set({
      'events': merged.map((e) => e.toFirestore()).toList(),
      'schemaVersion': 1,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    await _localNotifs.syncMonthEvents(
      merged,
      notificationsEnabled: session.profile.notificationsEnabled,
    );
  }

  Future<void> setTargetArrival({
    required SessionState session,
    required DateTime arrivalAt,
    String? label,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final progress = session.journey;
    if (progress != null) {
      progress.targetArrivalAt = arrivalAt;
      if (label != null && label.isNotEmpty) {
        progress.targetRelocationLabel = label;
      }
      await _db.collection('journeys').doc(uid).set({
        'targetArrivalAt': Timestamp.fromDate(arrivalAt.toUtc()),
        if (label != null && label.isNotEmpty) 'targetRelocationLabel': label,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      session.applyJourneyProgress(progress);
    }
    // Client may set target fields only on meta (not streak counters).
    await _metaRef(uid).set({
      'targetArrivalAt': Timestamp.fromDate(arrivalAt.toUtc()),
      if (label != null && label.isNotEmpty) 'targetRelocationLabel': label,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));

    try {
      await rebuildCalendar();
    } catch (e) {
      debugPrint('rebuildWorkspaceCalendar_after_target: $e');
      await ensureMonthAndMirrorJourney(session);
    }
  }

  Future<Map<String, dynamic>> rebuildCalendar() async {
    final callable = _functions.httpsCallable('rebuildWorkspaceCalendar');
    final result = await callable.call(<String, dynamic>{});
    final data = Map<String, dynamic>.from(result.data as Map? ?? {});
    return data;
  }

  Future<WorkspaceNote> createNote(String rawBody) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final masked = maskWorkspacePii(rawBody.trim());
    if (masked.isEmpty) throw ArgumentError('Note body is empty');
    final id = _uuid.v4();
    final note = WorkspaceNote(
      id: id,
      body: masked,
      piiRedacted: masked != rawBody.trim(),
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
    );
    await _notesCol(uid).doc(id).set(note.toFirestoreCreate());
    // Client-safe activity bump (not streak counters).
    await _metaRef(uid).set({
      'lastNotesActivityAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    return note;
  }

  Future<WorkspaceNote> organizeNote({
    required String draftText,
    String? noteId,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final masked = maskWorkspacePii(draftText.trim());
    final callable = _functions.httpsCallable('organizeWorkspaceNote');
    final result = await callable.call(<String, dynamic>{
      'draftText': masked,
      'noteId': ?noteId,
    });
    final data = Map<String, dynamic>.from(result.data as Map? ?? {});
    final id = '${data['noteId'] ?? noteId ?? _uuid.v4()}';
    final snap = await _notesCol(uid).doc(id).get();
    if (snap.exists && snap.data() != null) {
      return WorkspaceNote.fromFirestore(id, snap.data()!);
    }
    return WorkspaceNote(
      id: id,
      body: '${data['body'] ?? masked}',
      topic: data['topic'] as String?,
      tags: (data['tags'] as List?)?.map((e) => '$e').toList() ?? const [],
      piiRedacted: true,
    );
  }

  Future<void> deleteNote(String noteId) async {
    final uid = _uid;
    if (uid == null) return;
    await _notesCol(uid).doc(noteId).delete();
  }

  Future<void> markEventDone(String monthId, String eventId) async {
    final uid = _uid;
    if (uid == null) return;
    final ref = _monthRef(uid, monthId);
    final snap = await ref.get();
    if (!snap.exists || snap.data() == null) return;
    final raw = snap.data()!['events'];
    if (raw is! List) return;
    final events = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final map = Map<String, dynamic>.from(item);
      if ('${map['id']}' == eventId) {
        map['status'] = 'done';
        map['colorState'] = 'done';
      }
      events.add(map);
    }
    await ref.set({
      'events': events,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    try {
      await rebuildCalendar();
    } catch (e) {
      debugPrint('rebuild_after_mark_done: $e');
    }
  }

  WorkspaceEventStatus _statusFromTask(JourneyTaskStatus s) {
    switch (s) {
      case JourneyTaskStatus.verified:
        return WorkspaceEventStatus.done;
      case JourneyTaskStatus.needsRevision:
        return WorkspaceEventStatus.missed;
      default:
        return WorkspaceEventStatus.pending;
    }
  }

  DateTime _defaultDueForTask(
    JourneyTaskState task,
    DateTime now,
    DateTime month,
  ) {
    if (task.completedAt != null) return task.completedAt!.toUtc();
    // Spread active tasks across the visible month so the agenda is usable.
    final day = (task.id.hashCode.abs() % 27) + 1;
    final candidate = DateTime.utc(month.year, month.month, day, 12);
    if (candidate.isBefore(now) &&
        task.status != JourneyTaskStatus.verified) {
      return now.add(const Duration(days: 3));
    }
    return candidate;
  }

  DateTime? _parseTs(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    try {
      return (value as dynamic).toDate() as DateTime?;
    } catch (_) {
      return null;
    }
  }
}
