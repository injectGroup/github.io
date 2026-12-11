import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/workspace/journey_calendar_due.dart';
import 'package:gudgide/features/workspace/id_cards/digital_id_card_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_licence_models.dart';
import 'package:gudgide/features/workspace/id_cards/digital_national_id_models.dart';
import 'package:gudgide/features/workspace/passport/digital_passport_models.dart';
import 'package:gudgide/features/workspace/workspace_document_catalog.dart';
import 'package:gudgide/features/workspace/workspace_document_expiry.dart';
import 'package:gudgide/features/workspace/workspace_document_purpose.dart';
import 'package:gudgide/features/workspace/workspace_event_remind.dart';
import 'package:gudgide/features/workspace/workspace_goal_models.dart';
import 'package:gudgide/features/workspace/workspace_goal_progress.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/identity_upload.dart';
import 'package:gudgide/services/workspace_local_notifications.dart';
import 'package:uuid/uuid.dart';

/// Firestore + Functions access for Workspace calendar, notes, and documents.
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

  CollectionReference<Map<String, dynamic>> _docsCol(String uid) =>
      _db.collection('users').doc(uid).collection('workspaceDocuments');

  CollectionReference<Map<String, dynamic>> _passportsCol(String uid) =>
      _db.collection('users').doc(uid).collection('digitalPassports');

  CollectionReference<Map<String, dynamic>> _licencesCol(String uid) =>
      _db.collection('users').doc(uid).collection('digitalLicences');

  CollectionReference<Map<String, dynamic>> _nationalIdsCol(String uid) =>
      _db.collection('users').doc(uid).collection('digitalNationalIds');

  DocumentReference<Map<String, dynamic>> _metaRef(String uid) => _db
      .collection('users')
      .doc(uid)
      .collection('workspaceMeta')
      .doc('state');

  CollectionReference<Map<String, dynamic>> _goalsCol(String uid) =>
      _db.collection('users').doc(uid).collection('workspaceGoals');

  CollectionReference<Map<String, dynamic>> _plansCol(String uid) =>
      _db.collection('users').doc(uid).collection('workspacePlans');

  CollectionReference<Map<String, dynamic>> _checkinsCol(String uid) =>
      _db.collection('users').doc(uid).collection('workspaceCheckins');

  Stream<List<WorkspaceGoal>> watchGoals() {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _goalsCol(uid).snapshots().map((snap) {
      final list = [
        for (final d in snap.docs) WorkspaceGoal.fromMap(d.id, d.data()),
      ];
      list.sort((a, b) {
        final at = a.updatedAt ?? a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bt = b.updatedAt ?? b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bt.compareTo(at);
      });
      return list;
    });
  }

  /// Force a server read so pull-to-refresh can confirm connectivity.
  Future<void> refreshGoals() async {
    final uid = _uid;
    if (uid == null) return;
    await _goalsCol(uid).get(const GetOptions(source: Source.server));
  }

  Stream<List<WorkspacePlan>> watchPlansForGoal(String goalId) {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _plansCol(uid)
        .where('goalId', isEqualTo: goalId)
        .snapshots()
        .map((snap) => [
              for (final d in snap.docs) WorkspacePlan.fromMap(d.id, d.data()),
            ]);
  }

  Stream<List<WorkspaceCheckin>> watchCheckinsForGoal(String goalId) {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _checkinsCol(uid)
        .where('goalId', isEqualTo: goalId)
        .snapshots()
        .map((snap) {
          final list = [
            for (final d in snap.docs) WorkspaceCheckin.fromMap(d.id, d.data()),
          ];
          list.sort((a, b) => b.at.compareTo(a.at));
          return list;
        });
  }

  /// Creates a goal + active plan. Optionally schedules a calendar check-in.
  Future<({WorkspaceGoal goal, WorkspacePlan plan})> createGoalWithPlan({
    required SessionState session,
    required WorkspaceGoalType type,
    required String title,
    double? targetAmount,
    String currency = 'GBP',
    DateTime? targetDate,
    required String strategySummary,
    List<String> assumptions = const [],
    String contingencyNotes = '',
    List<String> alternativePaths = const [],
    String reviewCadence = 'monthly',
    bool addCalendarCheckin = true,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final now = DateTime.now().toUtc();
    final goalId = _uuid.v4();
    final planId = _uuid.v4();
    final goal = WorkspaceGoal(
      id: goalId,
      type: type,
      title: title.trim().isEmpty ? type.name : title.trim(),
      targetAmount: targetAmount,
      currency: currency,
      targetDate: targetDate?.toUtc(),
      status: WorkspaceGoalStatus.active,
      createdAt: now,
      updatedAt: now,
    );
    final plan = WorkspacePlan(
      id: planId,
      goalId: goalId,
      strategySummary: strategySummary.trim(),
      assumptions: assumptions,
      reviewCadence: reviewCadence,
      lastReviewedAt: now,
      status: WorkspacePlanStatus.active,
      contingencyNotes: contingencyNotes.trim(),
      alternativePaths: alternativePaths,
      createdAt: now,
      updatedAt: now,
    );
    await _goalsCol(uid).doc(goalId).set(goal.toFirestore());
    await _plansCol(uid).doc(planId).set(plan.toFirestore());
    if (addCalendarCheckin) {
      final next = nextGoalCheckinDue(from: now, cadence: reviewCadence);
      try {
        await addManualEvent(
          session: session,
          title: '$kGoalCheckinTitlePrefix${goal.title}',
          dueAt: next,
          linkedGoalId: goalId,
        );
      } catch (e) {
        debugPrint('goal_checkin_calendar: $e');
      }
    }
    return (goal: goal, plan: plan);
  }

  /// Updates goal fields + the active plan (Path A planning text only).
  Future<void> updateGoalWithPlan({
    required String goalId,
    required String planId,
    required String title,
    required WorkspaceGoalType type,
    double? targetAmount,
    String currency = 'GBP',
    DateTime? targetDate,
    required String strategySummary,
    List<String> assumptions = const [],
    String contingencyNotes = '',
    List<String> alternativePaths = const [],
    String reviewCadence = 'monthly',
    bool clearTargetAmount = false,
    bool clearTargetDate = false,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final now = DateTime.now().toUtc();
    final trimmedTitle = title.trim().isEmpty ? type.name : title.trim();
    final goalPatch = <String, dynamic>{
      'title': trimmedTitle,
      'type': type.name,
      'currency': currency,
      'updatedAt': now.toIso8601String(),
    };
    if (clearTargetAmount) {
      goalPatch['targetAmount'] = FieldValue.delete();
    } else if (targetAmount != null) {
      goalPatch['targetAmount'] = targetAmount;
    }
    if (clearTargetDate) {
      goalPatch['targetDate'] = FieldValue.delete();
    } else if (targetDate != null) {
      goalPatch['targetDate'] = targetDate.toUtc().toIso8601String();
    }
    await _goalsCol(uid).doc(goalId).set(goalPatch, SetOptions(merge: true));
    await _plansCol(uid).doc(planId).set({
      'strategySummary': strategySummary.trim(),
      'assumptions': assumptions,
      'contingencyNotes': contingencyNotes.trim(),
      'alternativePaths': alternativePaths,
      'reviewCadence': reviewCadence,
      'updatedAt': now.toIso8601String(),
    }, SetOptions(merge: true));
  }

  /// Deletes goal, its plans, and check-ins (calendar rows kept; mark done separately).
  Future<void> deleteGoal(String goalId) async {
    final uid = _uid;
    if (uid == null) return;
    final plans = await _plansCol(uid).where('goalId', isEqualTo: goalId).get();
    final checkins =
        await _checkinsCol(uid).where('goalId', isEqualTo: goalId).get();
    final batch = _db.batch();
    for (final d in plans.docs) {
      batch.delete(d.reference);
    }
    for (final d in checkins.docs) {
      batch.delete(d.reference);
    }
    batch.delete(_goalsCol(uid).doc(goalId));
    await batch.commit();
  }

  Future<WorkspaceGoal?> fetchGoal(String goalId) async {
    final uid = _uid;
    if (uid == null) return null;
    final snap = await _goalsCol(uid).doc(goalId).get();
    if (!snap.exists || snap.data() == null) return null;
    return WorkspaceGoal.fromMap(snap.id, snap.data()!);
  }

  Future<WorkspacePlan?> fetchActivePlanForGoal(String goalId) async {
    final uid = _uid;
    if (uid == null) return null;
    final snap =
        await _plansCol(uid).where('goalId', isEqualTo: goalId).get();
    if (snap.docs.isEmpty) return null;
    final plans = [
      for (final d in snap.docs) WorkspacePlan.fromMap(d.id, d.data()),
    ];
    for (final p in plans) {
      if (p.status == WorkspacePlanStatus.active) return p;
    }
    return plans.first;
  }

  /// Resolve a calendar Goal check-in to a goal id (linked field or title match).
  Future<String?> resolveGoalIdForCheckinEvent(
    WorkspaceCalendarEvent event,
  ) async {
    final linked = event.linkedGoalId?.trim();
    if (linked != null && linked.isNotEmpty) {
      final goal = await fetchGoal(linked);
      if (goal != null) return goal.id;
    }
    final title = goalTitleFromCheckinEventTitle(event.title);
    if (title == null) return null;
    final uid = _uid;
    if (uid == null) return null;
    final snap = await _goalsCol(uid).get();
    for (final d in snap.docs) {
      final g = WorkspaceGoal.fromMap(d.id, d.data());
      if (g.title == title) return g.id;
    }
    return null;
  }

  Future<WorkspaceCheckin> addGoalCheckin({
    required SessionState session,
    required String goalId,
    required String planId,
    double? actualValue,
    required bool onTrack,
    String memberNote = '',
    String adjustment = '',
    bool scheduleNext = true,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    final checkin = WorkspaceCheckin(
      id: id,
      planId: planId,
      goalId: goalId,
      at: now,
      actualValue: actualValue,
      onTrack: onTrack,
      memberNote: memberNote.trim(),
      adjustment: adjustment.trim(),
    );
    await _checkinsCol(uid).doc(id).set(checkin.toFirestore());
    await _plansCol(uid).doc(planId).set({
      'lastReviewedAt': now.toIso8601String(),
      'updatedAt': now.toIso8601String(),
    }, SetOptions(merge: true));
    await _goalsCol(uid).doc(goalId).set({
      'updatedAt': now.toIso8601String(),
    }, SetOptions(merge: true));
    if (scheduleNext) {
      try {
        final planSnap = await _plansCol(uid).doc(planId).get();
        final cadence = '${planSnap.data()?['reviewCadence'] ?? 'monthly'}';
        final goalSnap = await _goalsCol(uid).doc(goalId).get();
        final title = '${goalSnap.data()?['title'] ?? 'Goal'}';
        await addManualEvent(
          session: session,
          title: '$kGoalCheckinTitlePrefix$title',
          dueAt: nextGoalCheckinDue(from: now, cadence: cadence),
          linkedGoalId: goalId,
        );
      } catch (e) {
        debugPrint('goal_next_checkin_calendar: $e');
      }
    }
    return checkin;
  }

  Future<void> setGoalStatus(String goalId, WorkspaceGoalStatus status) async {
    final uid = _uid;
    if (uid == null) return;
    await _goalsCol(uid).doc(goalId).set({
      'status': status.name,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    }, SetOptions(merge: true));
  }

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
      // Why: Notes→Goals backfill archives plan notes with migratedToGoalId.
      return snap.docs
          .where((d) {
            final data = d.data();
            final migrated = '${data['migratedToGoalId'] ?? ''}'.trim();
            final archived = data['archivedAt'] != null;
            return migrated.isEmpty && !archived;
          })
          .map((d) => WorkspaceNote.fromFirestore(d.id, d.data()))
          .toList();
    });
  }

  Future<void> refreshNotes() async {
    final uid = _uid;
    if (uid == null) return;
    await _notesCol(uid)
        .orderBy('updatedAt', descending: true)
        .limit(50)
        .get(const GetOptions(source: Source.server));
  }

  Stream<WorkspaceMetaState> watchMeta() {
    final uid = _uid;
    if (uid == null) return Stream.value(WorkspaceMetaState());
    return _metaRef(uid).snapshots().map((snap) {
      return WorkspaceMetaState.fromFirestore(snap.data());
    });
  }

  /// Ensure month doc exists; mirror only Journey tasks with a confirmed due.
  ///
  /// Why: hash-invented dues filled brand-new calendars before the member
  /// confirmed any timeline. Pending stage tasks stay on Journey until then.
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
    final stageTasks = progress == null
        ? const <JourneyTaskState>[]
        : progress.tasksForStage(progress.activeStageId);
    final byTaskId = <String, JourneyTaskState>{
      for (final task in stageTasks) task.id: task,
    };

    // Drop synthetic journey mirrors; keep manuals, rules, and member reminders.
    final merged = <WorkspaceCalendarEvent>[];
    for (final event in existing) {
      if (event.source != WorkspaceEventSource.journey) {
        merged.add(event);
        continue;
      }
      final taskId = event.journeyTaskId?.trim().isNotEmpty == true
          ? event.journeyTaskId!.trim()
          : event.id.startsWith('journey_')
              ? event.id.substring('journey_'.length)
              : '';
      final task = byTaskId[taskId];
      final confirmed = confirmedJourneyCalendarDue(
        completedAt: task?.completedAt,
      );
      if (!keepJourneyCalendarEventOnMirror(
        confirmedDue: confirmed,
        remindAt: event.remindAt,
      )) {
        continue;
      }
      merged.add(event);
    }

    for (final task in stageTasks) {
      final confirmed = confirmedJourneyCalendarDue(
        completedAt: task.completedAt,
      );
      if (confirmed == null) continue;
      if (confirmed.year != m.year || confirmed.month != m.month) continue;

      final eventId = 'journey_${task.id}';
      final idx = merged.indexWhere((e) => e.id == eventId);
      final status = _statusFromTask(task.status);
      final color = status == WorkspaceEventStatus.missed
          ? 'missed'
          : status == WorkspaceEventStatus.done
              ? 'done'
              : 'normal';
      final prev = idx >= 0 ? merged[idx] : null;
      // Why: keep member title/due/remind/notes edits across mirror refresh;
      // status/critical still track the Journey task.
      final event = WorkspaceCalendarEvent(
        id: eventId,
        title: prev?.title.isNotEmpty == true ? prev!.title : task.def.title,
        dueAt: prev?.dueAt ?? confirmed,
        source: WorkspaceEventSource.journey,
        journeyTaskId: task.id,
        status: status,
        critical: task.def.kind == JourneyTaskKind.advisorCheckpoint ||
            task.def.kind == JourneyTaskKind.submitFile,
        colorState: color,
        delayCause: prev?.delayCause,
        remindAt: prev?.remindAt,
        notes: prev?.notes,
      );
      if (idx >= 0) {
        merged[idx] = event;
      } else {
        merged.add(event);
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
      systemSoundId: session.profile.systemNotificationSoundId,
      alarmSoundId: session.profile.alarmNotificationSoundId,
      vibrationEnabled: session.profile.notificationVibrationEnabled,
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
    // Why: Notes is a private owner-only space — keep personal details (unlike public chat).
    final body = rawBody.trim();
    if (body.isEmpty) throw ArgumentError('Note body is empty');
    final id = _uuid.v4();
    final note = WorkspaceNote(
      id: id,
      body: body,
      piiRedacted: false,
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
    final body = draftText.trim();
    final callable = _functions.httpsCallable('organizeWorkspaceNote');
    final result = await callable.call(<String, dynamic>{
      'draftText': body,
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
      body: '${data['body'] ?? body}',
      topic: data['topic'] as String?,
      tags: (data['tags'] as List?)?.map((e) => '$e').toList() ?? const [],
      piiRedacted: false,
    );
  }

  Future<void> deleteNote(String noteId) async {
    final uid = _uid;
    if (uid == null) return;
    await _notesCol(uid).doc(noteId).delete();
  }

  /// Direct owner write for edits / checklist toggles (private scratchpad).
  Future<WorkspaceNote> updateNote({
    required String noteId,
    required String body,
    String? topic,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final trimmed = body.trim();
    if (trimmed.isEmpty) throw ArgumentError('Note body is empty');
    final patch = <String, dynamic>{
      'body': trimmed,
      'piiRedacted': false,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    if (topic != null) {
      final t = topic.trim();
      if (t.isEmpty) {
        patch['topic'] = FieldValue.delete();
      } else {
        patch['topic'] = t.length > 120 ? t.substring(0, 120) : t;
      }
    }
    await _notesCol(uid).doc(noteId).set(patch, SetOptions(merge: true));
    await _metaRef(uid).set({
      'lastNotesActivityAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    final snap = await _notesCol(uid).doc(noteId).get();
    if (snap.exists && snap.data() != null) {
      return WorkspaceNote.fromFirestore(noteId, snap.data()!);
    }
    return WorkspaceNote(
      id: noteId,
      body: trimmed,
      topic: topic?.trim().isNotEmpty == true ? topic!.trim() : null,
    );
  }


  Stream<List<WorkspaceDocument>> watchDocuments() {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _docsCol(uid).snapshots().map((snap) {
      final docs = snap.docs
          .map((d) => WorkspaceDocument.fromFirestore(d.id, d.data()))
          .toList();
      docs.sort((a, b) => a.title.compareTo(b.title));
      return docs;
    });
  }

  Future<void> refreshDocuments() async {
    final uid = _uid;
    if (uid == null) return;
    await _docsCol(uid).get(const GetOptions(source: Source.server));
  }

  /// Upload bytes into the Documents vault and upsert the checklist row.
  Future<WorkspaceDocument> uploadDocument({
    required WorkspaceDocCatalogItem item,
    required List<int> bytes,
    required String fileName,
    required String contentType,
    String? holderName,
    String? dateOfBirth,
    String? documentNumber,
    DateTime? expiresAt,
    String? replaceDocId,
    String? memberPurpose,
    String? memberPurposeNote,
    SessionState? session,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    if (bytes.length > kWorkspaceDocMaxUploadBytes) {
      throw StateError('file_too_large');
    }
    final purpose = (memberPurpose ?? item.memberPurpose)?.trim();
    final purposeNote =
        (memberPurposeNote ?? item.memberPurposeNote)?.trim();
    var docId = replaceDocId;
    var replacing = replaceDocId != null && replaceDocId.isNotEmpty;
    if (docId == null || docId.isEmpty) {
      final existing = await _docsCol(uid)
          .where('checklistItemId', isEqualTo: item.id)
          .limit(1)
          .get();
      if (existing.docs.isNotEmpty) {
        docId = existing.docs.first.id;
        replacing = true;
      } else {
        docId = _uuid.v4();
      }
    }
    final expiryUtc = expiresAt?.toUtc();
    if (kDebugMode && uid.startsWith('local')) {
      final local = WorkspaceDocument(
        id: docId,
        checklistItemId: item.id,
        title: item.title,
        sectionTags: item.sectionTags.map((e) => e.tag).toList(),
        status: WorkspaceDocumentStatus.uploaded,
        storagePath: 'local://workspaceDocs/$docId/$fileName',
        downloadUrl: 'local://workspaceDocs/$docId/$fileName',
        contentType: contentType,
        holderName: holderName,
        dateOfBirth: dateOfBirth,
        documentNumber: documentNumber,
        expiresAt: expiryUtc,
        profileField: item.profileLink?.name,
        memberPurpose: purpose,
        memberPurposeNote: purposeNote,
        createdAt: DateTime.now().toUtc(),
        updatedAt: DateTime.now().toUtc(),
      );
      await _docsCol(uid).doc(docId).set(local.toFirestore());
      if (session != null && expiryUtc != null) {
        await mirrorDocumentExpiryCalendar(
          session: session,
          docId: docId,
          title: item.title,
          expiresAt: expiryUtc,
        );
      }
      return local;
    }
    final callable = _functions.httpsCallable(
      'uploadWorkspaceDocument',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 120)),
    );
    final result = await callable.call(<String, dynamic>{
      'docId': docId,
      'checklistItemId': item.id,
      'title': item.title,
      'sectionTags': item.sectionTags.map((e) => e.tag).toList(),
      'fileName': fileName,
      'contentType': contentType,
      'bytesBase64': base64Encode(bytes),
      'holderName': ?holderName,
      'dateOfBirth': ?dateOfBirth,
      'documentNumber': ?documentNumber,
      if (purpose != null && purpose.isNotEmpty) 'memberPurpose': purpose,
      if (purposeNote != null && purposeNote.isNotEmpty)
        'memberPurposeNote': purposeNote,
      if (expiryUtc != null) 'expiresAt': expiryUtc.toIso8601String(),
      if (item.profileLink != null) 'profileField': item.profileLink!.name,
      if (replacing) 'replaceDocId': docId,
    });
    final data = Map<String, dynamic>.from(result.data as Map? ?? {});
    final id = '${data['docId'] ?? docId}';
    final snap = await _docsCol(uid).doc(id).get();
    WorkspaceDocument doc;
    if (snap.exists && snap.data() != null) {
      doc = WorkspaceDocument.fromFirestore(id, snap.data()!);
    } else {
      doc = WorkspaceDocument(
        id: id,
        checklistItemId: item.id,
        title: item.title,
        sectionTags: item.sectionTags.map((e) => e.tag).toList(),
        downloadUrl: data['downloadUrl'] as String?,
        storagePath: data['path'] as String?,
        contentType: contentType,
        holderName: holderName,
        dateOfBirth: dateOfBirth,
        documentNumber: documentNumber,
        expiresAt: expiryUtc,
        memberPurpose: purpose,
        memberPurposeNote: purposeNote,
      );
    }
    if (session != null && doc.expiresAt != null) {
      await mirrorDocumentExpiryCalendar(
        session: session,
        docId: doc.id,
        title: doc.title.isEmpty ? item.title : doc.title,
        expiresAt: doc.expiresAt!,
      );
    }
    return doc;
  }

  /// Rename a vault document display title (member-owned label).
  Future<void> renameWorkspaceDocument({
    required String docId,
    required String title,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final next = title.trim();
    if (next.isEmpty) throw ArgumentError('title required');
    await _docsCol(uid).doc(docId).set(
      {
        'title': next,
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      },
      SetOptions(merge: true),
    );
  }

  /// Set or clear vault [expiresAt], mirror Calendar, refresh local reminders.
  Future<void> setDocumentExpiresAt({
    required SessionState session,
    required String docId,
    required String title,
    DateTime? expiresAt,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final ref = _docsCol(uid).doc(docId);
    final expiryUtc = expiresAt?.toUtc();
    if (expiryUtc == null) {
      await ref.set({
        'expiresAt': FieldValue.delete(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      }, SetOptions(merge: true));
      await removeDocumentExpiryCalendar(session: session, docId: docId);
    } else {
      await ref.set({
        'expiresAt': expiryUtc.toIso8601String(),
        'updatedAt': DateTime.now().toUtc().toIso8601String(),
      }, SetOptions(merge: true));
      await mirrorDocumentExpiryCalendar(
        session: session,
        docId: docId,
        title: title,
        expiresAt: expiryUtc,
      );
    }
    final snap = await _docsCol(uid).get();
    final docs = snap.docs
        .map((d) => WorkspaceDocument.fromFirestore(d.id, d.data()))
        .toList();
    await syncDocumentExpiryReminders(session: session, documents: docs);
  }

  /// Upsert a manual Calendar event for a vault expiry (survives rebuild).
  Future<void> mirrorDocumentExpiryCalendar({
    required SessionState session,
    required String docId,
    required String title,
    required DateTime expiresAt,
  }) async {
    final uid = _uid;
    if (uid == null) return;
    final event = WorkspaceDocumentExpiry.calendarEventFor(
      docId: docId,
      title: title,
      expiresAt: expiresAt,
    );
    final monthId = WorkspaceMonthDoc.monthIdFor(event.dueAt);
    final eventId = event.id;

    // Why: expiry may move months — drop stale mirrors before writing the new one.
    await _removeExpiryEventsEverywhere(uid, eventId, keepMonthId: monthId);

    final ref = _monthRef(uid, monthId);
    final snap = await ref.get();
    final existing = <WorkspaceCalendarEvent>[];
    if (snap.exists && snap.data() != null) {
      final raw = snap.data()!['events'];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            final ev =
                WorkspaceCalendarEvent.fromMap(Map<String, dynamic>.from(item));
            if (ev.id == eventId) continue;
            existing.add(ev);
          }
        }
      }
    }
    existing.add(event);
    existing.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    await ref.set({
      'events': existing.map((e) => e.toFirestore()).toList(),
      'schemaVersion': 1,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _localNotifs.syncMonthEvents(
      existing,
      notificationsEnabled: session.profile.notificationsEnabled,
      systemSoundId: session.profile.systemNotificationSoundId,
      alarmSoundId: session.profile.alarmNotificationSoundId,
      vibrationEnabled: session.profile.notificationVibrationEnabled,
    );
  }

  Future<void> removeDocumentExpiryCalendar({
    required SessionState session,
    required String docId,
  }) async {
    final uid = _uid;
    if (uid == null) return;
    final eventId = WorkspaceDocumentExpiry.calendarEventId(docId);
    await _removeExpiryEventsEverywhere(uid, eventId);
  }

  Future<void> _removeExpiryEventsEverywhere(
    String uid,
    String eventId, {
    String? keepMonthId,
  }) async {
    final col = _db.collection('users').doc(uid).collection('workspaceCalendar');
    final snap = await col.get();
    for (final doc in snap.docs) {
      if (keepMonthId != null && doc.id == keepMonthId) continue;
      final raw = doc.data()['events'];
      if (raw is! List) continue;
      final next = <Map<String, dynamic>>[];
      var changed = false;
      for (final item in raw) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        if ('${map['id']}' == eventId) {
          changed = true;
          continue;
        }
        next.add(map);
      }
      if (!changed) continue;
      await doc.reference.set({
        'events': next,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
  }

  /// Reschedule local OS daily / 90-day expiry reminders from vault rows.
  Future<void> syncDocumentExpiryReminders({
    required SessionState session,
    required List<WorkspaceDocument> documents,
  }) async {
    await _localNotifs.syncDocumentExpiry(
      documents,
      notificationsEnabled: session.profile.notificationsEnabled,
      systemSoundId: session.profile.systemNotificationSoundId,
      vibrationEnabled: session.profile.notificationVibrationEnabled,
    );
  }

  /// Bridge Journey vault uploads into the same Documents store.
  ///
  /// Returns the vault [docId] when the task maps to a checklist item.
  Future<String?> upsertFromJourneyUpload({
    required String taskId,
    required String downloadUrl,
    String? storagePath,
    String? contentType,
  }) async {
    final uid = _uid;
    if (uid == null) return null;
    final checklistId = checklistIdForJourneyTask(taskId);
    if (checklistId == null) return null;
    final item = WorkspaceDocumentCatalog.byId(checklistId);
    if (item == null) return null;
    final existing = await _docsCol(uid)
        .where('checklistItemId', isEqualTo: checklistId)
        .limit(1)
        .get();
    final hadCheck = existing.docs.any((d) {
      final s = d.data()['lastCheckAt'];
      return s != null && '$s'.trim().isNotEmpty;
    });
    final docId =
        existing.docs.isNotEmpty ? existing.docs.first.id : _uuid.v4();
    final doc = WorkspaceDocument(
      id: docId,
      checklistItemId: item.id,
      title: item.title,
      sectionTags: item.sectionTags.map((e) => e.tag).toList(),
      status: hadCheck
          ? WorkspaceDocumentStatus.needsRecheck
          : WorkspaceDocumentStatus.uploaded,
      downloadUrl: downloadUrl,
      storagePath: storagePath,
      contentType: contentType,
      journeyTaskId: taskId,
      createdAt: DateTime.now().toUtc(),
      updatedAt: DateTime.now().toUtc(),
    );
    await _docsCol(uid).doc(docId).set(doc.toFirestore(), SetOptions(merge: true));
    return docId;
  }

  Future<Map<String, dynamic>> checkDocumentConsistency({
    List<String>? docIds,
  }) async {
    final callable = _functions.httpsCallable(
      'checkWorkspaceDocumentConsistency',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 45)),
    );
    final result = await callable.call(<String, dynamic>{
      'docIds': ?docIds,
    });
    return Map<String, dynamic>.from(result.data as Map? ?? {});
  }

  /// Path A OCR / open document read (`read_fields` | `understand` | `lease_review` alias).
  Future<Map<String, dynamic>> analyseWorkspaceDocument({
    required String docId,
    required String mode,
  }) async {
    final callable = _functions.httpsCallable(
      'analyseWorkspaceDocument',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 90)),
    );
    final result = await callable.call(<String, dynamic>{
      'docId': docId,
      'mode': mode,
    });
    return Map<String, dynamic>.from(result.data as Map? ?? {});
  }

  /// Confirm-before-write: patch OCR-suggested holder fields on a vault row.
  Future<void> updateDocumentExtractedFields({
    required String docId,
    String? holderName,
    String? dateOfBirth,
    String? documentNumber,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final patch = <String, dynamic>{
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };
    if (holderName != null) {
      final v = holderName.trim();
      patch['holderName'] = v.isEmpty ? FieldValue.delete() : v;
    }
    if (dateOfBirth != null) {
      final v = dateOfBirth.trim();
      patch['dateOfBirth'] = v.isEmpty ? FieldValue.delete() : v;
    }
    if (documentNumber != null) {
      final v = documentNumber.trim();
      patch['documentNumber'] = v.isEmpty ? FieldValue.delete() : v;
    }
    await _docsCol(uid).doc(docId).set(patch, SetOptions(merge: true));
  }

  Future<void> deleteDocument(
    String docId, {
    SessionState? session,
  }) async {
    final uid = _uid;
    if (uid == null) return;
    await _docsCol(uid).doc(docId).delete();
    if (session != null) {
      await removeDocumentExpiryCalendar(session: session, docId: docId);
      final snap = await _docsCol(uid).get();
      final docs = snap.docs
          .map((d) => WorkspaceDocument.fromFirestore(d.id, d.data()))
          .toList();
      await syncDocumentExpiryReminders(session: session, documents: docs);
    }
  }

  /// Member-owned calendar row (Add task). Survives rebuild via server merge.
  Future<WorkspaceCalendarEvent> addManualEvent({
    required SessionState session,
    required String title,
    required DateTime dueAt,
    DateTime? remindAt,
    String? notes,
    String? linkedGoalId,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final trimmed = title.trim();
    if (trimmed.isEmpty) throw ArgumentError('Title is empty');
    final due = dueAt.toUtc();
    DateTime? remind;
    if (remindAt != null) {
      remind = remindAt.toUtc();
      if (!isValidRemindAt(dueAt: due, remindAt: remind)) {
        throw ArgumentError('remindAt must be before dueAt and in the future');
      }
    }
    final trimmedNotes = notes?.trim();
    final linked = linkedGoalId?.trim();
    final monthId = WorkspaceMonthDoc.monthIdFor(due);
    final ref = _monthRef(uid, monthId);
    final event = WorkspaceCalendarEvent(
      id: 'manual_${_uuid.v4().replaceAll('-', '').substring(0, 12)}',
      title: trimmed,
      dueAt: due,
      source: WorkspaceEventSource.manual,
      status: WorkspaceEventStatus.pending,
      critical: false,
      colorState: 'normal',
      remindAt: remind,
      notes: (trimmedNotes == null || trimmedNotes.isEmpty)
          ? null
          : trimmedNotes,
      linkedGoalId: (linked == null || linked.isEmpty) ? null : linked,
    );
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
    existing.add(event);
    existing.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    await ref.set({
      'events': existing.map((e) => e.toFirestore()).toList(),
      'schemaVersion': 1,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
    await _localNotifs.syncMonthEvents(
      existing,
      notificationsEnabled: session.profile.notificationsEnabled,
      systemSoundId: session.profile.systemNotificationSoundId,
      alarmSoundId: session.profile.alarmNotificationSoundId,
      vibrationEnabled: session.profile.notificationVibrationEnabled,
    );
    return event;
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

  /// Update title / due / remind on any calendar row; may move months.
  /// Pass [remindAt] null with [clearRemindAt] true (or omit override) to use
  /// the default lead again.
  Future<WorkspaceCalendarEvent> updateCalendarEvent({
    required SessionState session,
    required WorkspaceCalendarEvent event,
    required String title,
    required DateTime dueAt,
    DateTime? remindAt,
    bool clearRemindAt = false,
    String? notes,
    bool clearNotes = false,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final trimmed = title.trim();
    if (trimmed.isEmpty) throw ArgumentError('Title is empty');
    final due = dueAt.toUtc();
    final DateTime? remind;
    if (clearRemindAt) {
      remind = null;
    } else if (remindAt != null) {
      remind = remindAt.toUtc();
    } else {
      remind = event.remindAt?.toUtc();
    }
    if (remind != null && !isValidRemindAt(dueAt: due, remindAt: remind)) {
      throw ArgumentError('remindAt must be before dueAt and in the future');
    }
    final trimmedNotes = notes?.trim();
    final next = event.copyWith(
      title: trimmed,
      dueAt: due,
      remindAt: remind,
      clearRemindAt: clearRemindAt || remind == null,
      notes: clearNotes
          ? null
          : ((trimmedNotes == null || trimmedNotes.isEmpty)
              ? event.notes
              : trimmedNotes),
      clearNotes: clearNotes,
    );

    final oldMonthId = WorkspaceMonthDoc.monthIdFor(event.dueAt);
    final newMonthId = WorkspaceMonthDoc.monthIdFor(due);
    if (oldMonthId != newMonthId) {
      await _removeEventFromMonth(uid, oldMonthId, event.id);
      await _upsertEventInMonth(uid, newMonthId, next);
    } else {
      await _upsertEventInMonth(uid, newMonthId, next);
    }
    final monthEvents = await _loadMonthEvents(uid, newMonthId);
    await _localNotifs.syncMonthEvents(
      monthEvents,
      notificationsEnabled: session.profile.notificationsEnabled,
      systemSoundId: session.profile.systemNotificationSoundId,
      alarmSoundId: session.profile.alarmNotificationSoundId,
      vibrationEnabled: session.profile.notificationVibrationEnabled,
    );
    return next;
  }

  Future<void> deleteCalendarEvent({
    required SessionState session,
    required WorkspaceCalendarEvent event,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final monthId = WorkspaceMonthDoc.monthIdFor(event.dueAt);
    await _removeEventFromMonth(uid, monthId, event.id);
    final monthEvents = await _loadMonthEvents(uid, monthId);
    await _localNotifs.syncMonthEvents(
      monthEvents,
      notificationsEnabled: session.profile.notificationsEnabled,
      systemSoundId: session.profile.systemNotificationSoundId,
      alarmSoundId: session.profile.alarmNotificationSoundId,
      vibrationEnabled: session.profile.notificationVibrationEnabled,
    );
  }

  Future<List<WorkspaceCalendarEvent>> _loadMonthEvents(
    String uid,
    String monthId,
  ) async {
    final snap = await _monthRef(uid, monthId).get();
    final out = <WorkspaceCalendarEvent>[];
    if (!snap.exists || snap.data() == null) return out;
    final raw = snap.data()!['events'];
    if (raw is! List) return out;
    for (final item in raw) {
      if (item is Map) {
        out.add(
          WorkspaceCalendarEvent.fromMap(Map<String, dynamic>.from(item)),
        );
      }
    }
    return out;
  }

  Future<void> _upsertEventInMonth(
    String uid,
    String monthId,
    WorkspaceCalendarEvent event,
  ) async {
    final ref = _monthRef(uid, monthId);
    final existing = await _loadMonthEvents(uid, monthId);
    final idx = existing.indexWhere((e) => e.id == event.id);
    if (idx >= 0) {
      existing[idx] = event;
    } else {
      existing.add(event);
    }
    existing.sort((a, b) => a.dueAt.compareTo(b.dueAt));
    await ref.set({
      'events': existing.map((e) => e.toFirestore()).toList(),
      'schemaVersion': 1,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _removeEventFromMonth(
    String uid,
    String monthId,
    String eventId,
  ) async {
    final ref = _monthRef(uid, monthId);
    final existing = await _loadMonthEvents(uid, monthId);
    final next = existing.where((e) => e.id != eventId).toList();
    await ref.set({
      'events': next.map((e) => e.toFirestore()).toList(),
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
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

  // --- Digital passport books (Travel) ---------------------------------

  Stream<List<DigitalPassportBook>> watchPassports() {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _passportsCol(uid).snapshots().map((snap) {
      final books = snap.docs
          .map((d) => DigitalPassportBook.fromFirestore(d.id, d.data()))
          .toList();
      books.sort((a, b) {
        final byNat = a.nationality.iso.compareTo(b.nationality.iso);
        if (byNat != 0) return byNat;
        return (a.createdAt ?? DateTime(0))
            .compareTo(b.createdAt ?? DateTime(0));
      });
      return books;
    });
  }

  Stream<DigitalPassportBook?> watchPassport(String passportId) {
    final uid = _uid;
    if (uid == null) return Stream.value(null);
    return _passportsCol(uid).doc(passportId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return DigitalPassportBook.fromFirestore(snap.id, snap.data()!);
    });
  }

  Future<DigitalPassportBook> createPassport({
    required DigitalPassportNationality nationality,
    String label = '',
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final id = _uuid.v4();
    final book = DigitalPassportTemplates.newSampleBook(
      id: id,
      nationality: nationality,
      label: label,
    );
    await _passportsCol(uid).doc(id).set(book.toFirestore());
    return book;
  }

  /// Removes the passport book document (owner-only). Page Storage objects
  /// are not bulk-deleted here — avoid cascading Storage failures on delete.
  Future<void> deletePassport(String passportId) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final id = passportId.trim();
    if (id.isEmpty) throw StateError('passport_id_required');
    await _passportsCol(uid).doc(id).delete();
  }

  Future<String> renamePassportPage({
    required String passportId,
    required int pageIndex,
    required String title,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final next = title.trim();
    if (next.isEmpty) throw ArgumentError('title required');
    final ref = _passportsCol(uid).doc(passportId);
    final snap = await ref.get();
    if (!snap.exists || snap.data() == null) {
      throw StateError('passport_not_found');
    }
    var book = DigitalPassportBook.fromFirestore(snap.id, snap.data()!);
    final pages = List<DigitalPassportPage>.from(book.pages);
    final i = pages.indexWhere((p) => p.index == pageIndex);
    if (i < 0) throw StateError('page_not_found');
    pages[i] = pages[i].copyWith(title: next);
    book = book.copyWith(pages: pages, updatedAt: DateTime.now().toUtc());
    await ref.set(book.toFirestore(), SetOptions(merge: true));
    return next;
  }

  /// Upload (or replace) one page image; Storage via identity upload callable path.
  ///
  /// Why: web needs Admin SDK upload (CORS); IdentityUploadService already
  /// handles that. Label encodes passport + page for Storage object names.
  Future<DigitalPassportBook> uploadPassportPage({
    required String passportId,
    required int pageIndex,
    required List<int> bytes,
    required String fileName,
    required String contentType,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final ref = _passportsCol(uid).doc(passportId);
    final snap = await ref.get();
    if (!snap.exists || snap.data() == null) {
      throw StateError('passport_not_found');
    }
    var book = DigitalPassportBook.fromFirestore(snap.id, snap.data()!);
    final pages = List<DigitalPassportPage>.from(book.pages);
    final i = pages.indexWhere((p) => p.index == pageIndex);
    if (i < 0) throw StateError('page_not_found');

    String downloadUrl;
    String? storagePath;
    if (kDebugMode && uid.startsWith('local')) {
      downloadUrl = 'local://digitalPassports/$passportId/$fileName';
      storagePath = downloadUrl;
    } else {
      downloadUrl = await IdentityUploadService().uploadIdentityImage(
        bytes: Uint8List.fromList(bytes),
        label: 'digitalPassport_${passportId}_p$pageIndex',
        contentType: contentType,
      );
      storagePath = 'users/$uid/identity/digitalPassport_${passportId}_p$pageIndex';
    }

    pages[i] = pages[i].copyWith(
      downloadUrl: downloadUrl,
      storagePath: storagePath,
      contentType: contentType,
      updatedAt: DateTime.now().toUtc(),
    );
    // Why: local:// is not network-viewable — still record so progress counts
    // in debug; UI falls back to sample when hasUpload is false.
    book = book.copyWith(pages: pages, updatedAt: DateTime.now().toUtc());
    await ref.set(book.toFirestore(), SetOptions(merge: true));
    return book;
  }

  // --- Digital driving licences ---------------------------------------

  Stream<List<DigitalLicenceBook>> watchLicences() {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _licencesCol(uid).snapshots().map((snap) {
      final books = snap.docs
          .map((d) => DigitalLicenceBook.fromFirestore(d.id, d.data()))
          .toList();
      books.sort((a, b) {
        final byCountry = a.country.iso.compareTo(b.country.iso);
        if (byCountry != 0) return byCountry;
        return (a.createdAt ?? DateTime(0))
            .compareTo(b.createdAt ?? DateTime(0));
      });
      return books;
    });
  }

  Stream<DigitalLicenceBook?> watchLicence(String licenceId) {
    final uid = _uid;
    if (uid == null) return Stream.value(null);
    return _licencesCol(uid).doc(licenceId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return DigitalLicenceBook.fromFirestore(snap.id, snap.data()!);
    });
  }

  Future<DigitalLicenceBook> createLicence({
    required DigitalIdCountry country,
    String label = '',
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final id = _uuid.v4();
    final book = DigitalLicenceTemplates.newSampleBook(
      id: id,
      country: country,
      label: label,
    );
    await _licencesCol(uid).doc(id).set(book.toFirestore());
    return book;
  }

  Future<void> deleteLicence(String licenceId) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final id = licenceId.trim();
    if (id.isEmpty) throw StateError('licence_id_required');
    await _licencesCol(uid).doc(id).delete();
  }

  Future<String> renameLicencePage({
    required String licenceId,
    required int pageIndex,
    required String title,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final next = title.trim();
    if (next.isEmpty) throw ArgumentError('title required');
    final ref = _licencesCol(uid).doc(licenceId);
    final snap = await ref.get();
    if (!snap.exists || snap.data() == null) {
      throw StateError('licence_not_found');
    }
    var book = DigitalLicenceBook.fromFirestore(snap.id, snap.data()!);
    final pages = List<DigitalIdPage>.from(book.pages);
    final i = pages.indexWhere((p) => p.index == pageIndex);
    if (i < 0) throw StateError('page_not_found');
    pages[i] = pages[i].copyWith(title: next);
    book = book.copyWith(pages: pages, updatedAt: DateTime.now().toUtc());
    await ref.set(book.toFirestore(), SetOptions(merge: true));
    return next;
  }

  Future<DigitalLicenceBook> uploadLicencePage({
    required String licenceId,
    required int pageIndex,
    required List<int> bytes,
    required String fileName,
    required String contentType,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final ref = _licencesCol(uid).doc(licenceId);
    final snap = await ref.get();
    if (!snap.exists || snap.data() == null) {
      throw StateError('licence_not_found');
    }
    var book = DigitalLicenceBook.fromFirestore(snap.id, snap.data()!);
    final pages = List<DigitalIdPage>.from(book.pages);
    final i = pages.indexWhere((p) => p.index == pageIndex);
    if (i < 0) throw StateError('page_not_found');

    String downloadUrl;
    String? storagePath;
    if (kDebugMode && uid.startsWith('local')) {
      downloadUrl = 'local://digitalLicences/$licenceId/$fileName';
      storagePath = downloadUrl;
    } else {
      downloadUrl = await IdentityUploadService().uploadIdentityImage(
        bytes: Uint8List.fromList(bytes),
        label: 'digitalLicence_${licenceId}_p$pageIndex',
        contentType: contentType,
      );
      storagePath =
          'users/$uid/identity/digitalLicence_${licenceId}_p$pageIndex';
    }

    pages[i] = pages[i].copyWith(
      downloadUrl: downloadUrl,
      storagePath: storagePath,
      contentType: contentType,
      updatedAt: DateTime.now().toUtc(),
    );
    book = book.copyWith(pages: pages, updatedAt: DateTime.now().toUtc());
    await ref.set(book.toFirestore(), SetOptions(merge: true));
    return book;
  }

  // --- Digital national IDs (NIN / ID card / NINO) ---------------------

  Stream<List<DigitalNationalIdBook>> watchNationalIds() {
    final uid = _uid;
    if (uid == null) return Stream.value(const []);
    return _nationalIdsCol(uid).snapshots().map((snap) {
      final books = snap.docs
          .map((d) => DigitalNationalIdBook.fromFirestore(d.id, d.data()))
          .toList();
      books.sort((a, b) {
        final byKind = a.kind.name.compareTo(b.kind.name);
        if (byKind != 0) return byKind;
        return (a.createdAt ?? DateTime(0))
            .compareTo(b.createdAt ?? DateTime(0));
      });
      return books;
    });
  }

  Stream<DigitalNationalIdBook?> watchNationalId(String nationalIdId) {
    final uid = _uid;
    if (uid == null) return Stream.value(null);
    return _nationalIdsCol(uid).doc(nationalIdId).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return DigitalNationalIdBook.fromFirestore(snap.id, snap.data()!);
    });
  }

  Future<DigitalNationalIdBook> createNationalId({
    required DigitalNationalIdKind kind,
    DigitalIdCountry? country,
    String label = '',
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final id = _uuid.v4();
    final book = DigitalNationalIdTemplates.newSampleBook(
      id: id,
      kind: kind,
      country: country,
      label: label,
    );
    await _nationalIdsCol(uid).doc(id).set(book.toFirestore());
    return book;
  }

  Future<void> deleteNationalId(String nationalIdId) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final id = nationalIdId.trim();
    if (id.isEmpty) throw StateError('national_id_required');
    await _nationalIdsCol(uid).doc(id).delete();
  }

  Future<String> renameNationalIdPage({
    required String nationalIdId,
    required int pageIndex,
    required String title,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final next = title.trim();
    if (next.isEmpty) throw ArgumentError('title required');
    final ref = _nationalIdsCol(uid).doc(nationalIdId);
    final snap = await ref.get();
    if (!snap.exists || snap.data() == null) {
      throw StateError('national_id_not_found');
    }
    var book = DigitalNationalIdBook.fromFirestore(snap.id, snap.data()!);
    final pages = List<DigitalIdPage>.from(book.pages);
    final i = pages.indexWhere((p) => p.index == pageIndex);
    if (i < 0) throw StateError('page_not_found');
    pages[i] = pages[i].copyWith(title: next);
    book = book.copyWith(pages: pages, updatedAt: DateTime.now().toUtc());
    await ref.set(book.toFirestore(), SetOptions(merge: true));
    return next;
  }

  Future<DigitalNationalIdBook> uploadNationalIdPage({
    required String nationalIdId,
    required int pageIndex,
    required List<int> bytes,
    required String fileName,
    required String contentType,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in required');
    final ref = _nationalIdsCol(uid).doc(nationalIdId);
    final snap = await ref.get();
    if (!snap.exists || snap.data() == null) {
      throw StateError('national_id_not_found');
    }
    var book = DigitalNationalIdBook.fromFirestore(snap.id, snap.data()!);
    final pages = List<DigitalIdPage>.from(book.pages);
    final i = pages.indexWhere((p) => p.index == pageIndex);
    if (i < 0) throw StateError('page_not_found');

    String downloadUrl;
    String? storagePath;
    if (kDebugMode && uid.startsWith('local')) {
      downloadUrl = 'local://digitalNationalIds/$nationalIdId/$fileName';
      storagePath = downloadUrl;
    } else {
      downloadUrl = await IdentityUploadService().uploadIdentityImage(
        bytes: Uint8List.fromList(bytes),
        label: 'digitalNationalId_${nationalIdId}_p$pageIndex',
        contentType: contentType,
      );
      storagePath =
          'users/$uid/identity/digitalNationalId_${nationalIdId}_p$pageIndex';
    }

    pages[i] = pages[i].copyWith(
      downloadUrl: downloadUrl,
      storagePath: storagePath,
      contentType: contentType,
      updatedAt: DateTime.now().toUtc(),
    );
    book = book.copyWith(pages: pages, updatedAt: DateTime.now().toUtc());
    await ref.set(book.toFirestore(), SetOptions(merge: true));
    return book;
  }
}
