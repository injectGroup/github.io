import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:gudgide/core/staff_knowledge_catalog.dart';
import 'package:gudgide/features/admin/staff_training_catalog.dart';

/// Per-tutorial reading progress inside a training session (or library).
class TutorialProgress {
  const TutorialProgress({
    this.openedAt,
    this.completedAt,
    this.activeSeconds = 0,
    this.markedRead = false,
  });

  final DateTime? openedAt;
  final DateTime? completedAt;

  /// Accumulated foreground seconds while the tutorial sheet was open.
  final int activeSeconds;

  /// Explicit "Mark as read" — stronger signal than open alone.
  final bool markedRead;

  bool get started => openedAt != null;
  bool get completed => completedAt != null || markedRead;

  factory TutorialProgress.fromMap(Map<String, dynamic>? raw) {
    if (raw == null) return const TutorialProgress();
    return TutorialProgress(
      openedAt: _asDate(raw['openedAt']),
      completedAt: _asDate(raw['completedAt']),
      activeSeconds: (raw['activeSeconds'] as num?)?.toInt() ?? 0,
      markedRead: raw['markedRead'] == true || raw['completedAt'] != null,
    );
  }

  Map<String, dynamic> toMap() => {
        if (openedAt != null) 'openedAt': Timestamp.fromDate(openedAt!),
        if (completedAt != null) 'completedAt': Timestamp.fromDate(completedAt!),
        'activeSeconds': activeSeconds,
        'markedRead': markedRead,
      };
}

/// Whether dwell + mark-as-read make a real read likely.
///
/// Why: staff can tap Mark as read instantly — compare dwell to ~40% of the
/// catalog estimate (floor 20s) before calling it likely.
enum TutorialReadLikelihood { likely, unlikely, unknown }

TutorialReadLikelihood tutorialReadLikelihood({
  required TutorialProgress progress,
  required int estimatedMinutes,
}) {
  if (!progress.started && !progress.completed) {
    return TutorialReadLikelihood.unknown;
  }
  final need = (estimatedMinutes * 60 * 0.4).round().clamp(20, 30 * 60);
  if (progress.activeSeconds >= need && progress.markedRead) {
    return TutorialReadLikelihood.likely;
  }
  if (progress.markedRead && progress.activeSeconds < 15) {
    return TutorialReadLikelihood.unlikely;
  }
  if (progress.activeSeconds >= need) return TutorialReadLikelihood.likely;
  if (progress.completed || progress.started) {
    return TutorialReadLikelihood.unlikely;
  }
  return TutorialReadLikelihood.unknown;
}

class StaffTrainingSessionProgress {
  const StaffTrainingSessionProgress({
    required this.sessionId,
    required this.status,
    this.assignedAt,
    this.completedAt,
    this.tutorialProgress = const {},
  });

  final String sessionId;

  /// `assigned` | `in_progress` | `completed`
  final String status;
  final DateTime? assignedAt;
  final DateTime? completedAt;
  final Map<String, TutorialProgress> tutorialProgress;

  bool get isCompleted => status == 'completed' || completedAt != null;

  factory StaffTrainingSessionProgress.fromMap(
    String sessionId,
    Map<String, dynamic> raw,
  ) {
    final tpRaw = raw['tutorialProgress'];
    final tp = <String, TutorialProgress>{};
    if (tpRaw is Map) {
      for (final e in tpRaw.entries) {
        final v = e.value;
        tp['${e.key}'] = TutorialProgress.fromMap(
          v is Map ? Map<String, dynamic>.from(v) : null,
        );
      }
    }
    return StaffTrainingSessionProgress(
      sessionId: sessionId,
      status: '${raw['status'] ?? 'assigned'}',
      assignedAt: _asDate(raw['assignedAt']),
      completedAt: _asDate(raw['completedAt']),
      tutorialProgress: tp,
    );
  }
}

/// Aggregate reading stats across all catalog tutorials.
class StaffReadingStats {
  const StaffReadingStats({
    required this.totalTutorials,
    required this.completed,
    required this.reading,
    required this.missing,
  });

  final int totalTutorials;
  final int completed;
  final int reading;
  final int missing;
}

/// Firestore `staffTraining/{uid}` progress + assignment.
class StaffTrainingService {
  StaffTrainingService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String uid) =>
      _db.collection('staffTraining').doc(uid);

  Stream<Map<String, StaffTrainingSessionProgress>> watchSessions(String uid) {
    return _doc(uid).snapshots().map((snap) {
      final data = snap.data() ?? const <String, dynamic>{};
      final sessionsRaw = data['sessions'];
      final out = <String, StaffTrainingSessionProgress>{};
      if (sessionsRaw is Map) {
        for (final e in sessionsRaw.entries) {
          final v = e.value;
          if (v is! Map) continue;
          out['${e.key}'] = StaffTrainingSessionProgress.fromMap(
            '${e.key}',
            Map<String, dynamic>.from(v),
          );
        }
      }
      return out;
    });
  }

  /// Flat tutorial progress across all sessions (latest wins).
  Stream<Map<String, TutorialProgress>> watchTutorialProgress(String uid) {
    return watchSessions(uid).map((sessions) {
      final out = <String, TutorialProgress>{};
      for (final s in sessions.values) {
        for (final e in s.tutorialProgress.entries) {
          final prev = out[e.key];
          if (prev == null ||
              (e.value.completed && !prev.completed) ||
              (e.value.started && !prev.started && !prev.completed)) {
            out[e.key] = e.value;
          }
        }
      }
      // Also merge top-level libraryProgress if present.
      return out;
    });
  }

  Stream<Map<String, TutorialProgress>> watchAllProgress(String uid) {
    return _doc(uid).snapshots().map((snap) {
      final data = snap.data() ?? const <String, dynamic>{};
      final out = <String, TutorialProgress>{};
      final library = data['libraryProgress'];
      if (library is Map) {
        for (final e in library.entries) {
          final v = e.value;
          out['${e.key}'] = TutorialProgress.fromMap(
            v is Map ? Map<String, dynamic>.from(v) : null,
          );
        }
      }
      final sessionsRaw = data['sessions'];
      if (sessionsRaw is Map) {
        for (final se in sessionsRaw.entries) {
          final sv = se.value;
          if (sv is! Map) continue;
          final tp = sv['tutorialProgress'];
          if (tp is! Map) continue;
          for (final e in tp.entries) {
            final v = e.value;
            final next = TutorialProgress.fromMap(
              v is Map ? Map<String, dynamic>.from(v) : null,
            );
            final prev = out['${e.key}'];
            if (prev == null ||
                (next.completed && !prev.completed) ||
                (next.started && !prev.started && !prev.completed)) {
              out['${e.key}'] = next;
            }
          }
        }
      }
      return out;
    });
  }

  /// Pure KPI math — safe to call without Firebase.
  static StaffReadingStats readingStats(Map<String, TutorialProgress> progress) {
    var completed = 0;
    var reading = 0;
    for (final t in StaffKnowledgeCatalog.all) {
      final p = progress[t.id];
      if (p?.completed == true) {
        completed++;
      } else if (p?.started == true) {
        reading++;
      }
    }
    final total = StaffKnowledgeCatalog.all.length;
    return StaffReadingStats(
      totalTutorials: total,
      completed: completed,
      reading: reading,
      missing: (total - completed - reading).clamp(0, total),
    );
  }

  /// Ensure sessions for current privileges exist on the staff doc.
  Future<void> ensureAssignedSessions({
    required String uid,
    required Iterable<String> privileges,
    required bool isSuperAdmin,
  }) async {
    final defs = StaffTrainingCatalog.sessionsForPrivileges(
      privileges: privileges,
      isSuperAdmin: isSuperAdmin,
    );
    final ref = _doc(uid);
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data() ?? <String, dynamic>{};
      final sessions = Map<String, dynamic>.from(
        data['sessions'] is Map
            ? Map<String, dynamic>.from(data['sessions'] as Map)
            : const {},
      );
      var changed = false;
      final now = FieldValue.serverTimestamp();
      for (final def in defs) {
        if (sessions.containsKey(def.id)) continue;
        sessions[def.id] = {
          'status': 'assigned',
          'assignedAt': now,
          'tutorialProgress': <String, dynamic>{},
        };
        changed = true;
      }
      if (!changed && snap.exists) return;
      tx.set(
        ref,
        {
          'sessions': sessions,
          'updatedAt': now,
          'uid': uid,
        },
        SetOptions(merge: true),
      );
    });
  }

  Future<void> markTutorialOpened({
    required String uid,
    required String tutorialId,
    String? sessionId,
  }) async {
    final now = FieldValue.serverTimestamp();
    final ref = _doc(uid);
    final updates = <String, dynamic>{
      'updatedAt': now,
      'libraryProgress.$tutorialId.openedAt': now,
    };
    if (sessionId != null) {
      updates['sessions.$sessionId.tutorialProgress.$tutorialId.openedAt'] =
          now;
      updates['sessions.$sessionId.status'] = 'in_progress';
    }
    await ref.set(updates, SetOptions(merge: true));
  }

  Future<void> markTutorialCompleted({
    required String uid,
    required String tutorialId,
    String? sessionId,
    int? activeSeconds,
  }) async {
    final now = FieldValue.serverTimestamp();
    final ref = _doc(uid);
    final updates = <String, dynamic>{
      'updatedAt': now,
      'libraryProgress.$tutorialId.openedAt': now,
      'libraryProgress.$tutorialId.completedAt': now,
      'libraryProgress.$tutorialId.markedRead': true,
    };
    if (activeSeconds != null && activeSeconds > 0) {
      updates['libraryProgress.$tutorialId.activeSeconds'] = activeSeconds;
    }
    if (sessionId != null) {
      updates['sessions.$sessionId.tutorialProgress.$tutorialId.openedAt'] =
          now;
      updates['sessions.$sessionId.tutorialProgress.$tutorialId.completedAt'] =
          now;
      updates['sessions.$sessionId.tutorialProgress.$tutorialId.markedRead'] =
          true;
      if (activeSeconds != null && activeSeconds > 0) {
        updates['sessions.$sessionId.tutorialProgress.$tutorialId.activeSeconds'] =
            activeSeconds;
      }
      updates['sessions.$sessionId.status'] = 'in_progress';
    }
    await ref.set(updates, SetOptions(merge: true));
    if (sessionId != null) {
      await _maybeCompleteSession(uid: uid, sessionId: sessionId);
    }
  }

  /// Persist dwell time without forcing mark-as-read.
  Future<void> recordTutorialDwell({
    required String uid,
    required String tutorialId,
    required int activeSeconds,
    String? sessionId,
  }) async {
    if (activeSeconds <= 0) return;
    final now = FieldValue.serverTimestamp();
    final updates = <String, dynamic>{
      'updatedAt': now,
      'libraryProgress.$tutorialId.activeSeconds': activeSeconds,
      'libraryProgress.$tutorialId.openedAt': now,
    };
    if (sessionId != null) {
      updates['sessions.$sessionId.tutorialProgress.$tutorialId.activeSeconds'] =
          activeSeconds;
      updates['sessions.$sessionId.tutorialProgress.$tutorialId.openedAt'] =
          now;
      updates['sessions.$sessionId.status'] = 'in_progress';
    }
    await _doc(uid).set(updates, SetOptions(merge: true));
  }

  Future<void> _maybeCompleteSession({
    required String uid,
    required String sessionId,
  }) async {
    final def = StaffTrainingCatalog.byId(sessionId);
    if (def == null) return;
    final snap = await _doc(uid).get();
    final data = snap.data();
    if (data == null) return;
    final sessions = data['sessions'];
    if (sessions is! Map) return;
    final raw = sessions[sessionId];
    if (raw is! Map) return;
    final tp = raw['tutorialProgress'];
    if (tp is! Map) return;
    for (final id in def.tutorialIds) {
      final row = tp[id];
      if (row is! Map || row['completedAt'] == null) return;
    }
    await _doc(uid).set({
      'sessions.$sessionId.status': 'completed',
      'sessions.$sessionId.completedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}

DateTime? _asDate(dynamic v) {
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  return null;
}
