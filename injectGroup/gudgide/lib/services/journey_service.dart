import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:uuid/uuid.dart';

/// Persists Journey stage/task progress under `journeys/{uid}`.
class JourneyService {
  JourneyService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final _uuid = const Uuid();

  DocumentReference<Map<String, dynamic>> _journeyRef(String uid) =>
      _db.collection('journeys').doc(uid);

  CollectionReference<Map<String, dynamic>> _tasksRef(String uid) =>
      _journeyRef(uid).collection('tasks');

  /// Ensure a journey doc + task docs exist for the signed-in session pathway.
  Future<JourneyProgress> ensureSeeded(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    final progress = _buildFromCatalog(session);

    if (uid == null) {
      session.applyJourneyProgress(progress);
      return progress;
    }

    final snap = await _journeyRef(uid).get();
    if (!snap.exists) {
      await _writeSeed(uid, session, progress);
      session.applyJourneyProgress(progress);
      return progress;
    }

    final data = snap.data()!;
    final loaded = await _loadProgress(uid, session, data);
    session.applyJourneyProgress(loaded);
    return loaded;
  }

  /// Re-seed incomplete tasks when pathway changes; keep vault URLs on verified tasks.
  Future<JourneyProgress> reseedForPathwayChange(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    final fresh = _buildFromCatalog(session);
    if (uid == null) {
      session.applyJourneyProgress(fresh);
      return fresh;
    }

    final existing = await _tasksRef(uid).get();
    final verifiedById = <String, Map<String, dynamic>>{};
    for (final doc in existing.docs) {
      final d = doc.data();
      if (d['status'] == 'verified' || d['attachedFileUrl'] != null) {
        verifiedById[doc.id] = d;
      }
    }

    final batch = _db.batch();
    for (final doc in existing.docs) {
      if (!verifiedById.containsKey(doc.id)) {
        batch.delete(doc.reference);
      }
    }

    for (final task in fresh.tasks) {
      final prior = verifiedById[task.id];
      if (prior != null) {
        task.status = _parseStatus(prior['status'] as String?);
        task.submissionText = '${prior['submissionText'] ?? ''}';
        task.attachedFileUrl = '${prior['attachedFileUrl'] ?? ''}';
        task.aiAuditFeedback = '${prior['aiAuditFeedback'] ?? ''}';
      }
      batch.set(_tasksRef(uid).doc(task.id), task.toFirestore(), SetOptions(merge: true));
    }

    batch.set(
      _journeyRef(uid),
      _journeyDocMap(session, fresh),
      SetOptions(merge: true),
    );
    await batch.commit();
    session.applyJourneyProgress(fresh);
    return fresh;
  }

  Future<void> markArrived(SessionState session) async {
    final progress = session.journey ?? await ensureSeeded(session);
    progress.arrivedAt = DateTime.now();
    _unlockPostArrival(progress);
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
  }

  Future<void> setShareStageWinInChat(SessionState session, bool value) async {
    final progress = session.journey ?? await ensureSeeded(session);
    if (value && !progress.journeyCredibilityReady) {
      throw StateError('backfill_required');
    }
    progress.shareStageWinInChat = value;
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid != null) {
      await _journeyRef(uid).set({
        'shareStageWinInChat': value,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    session.applyJourneyProgress(progress);
  }

  Future<void> submitTask({
    required SessionState session,
    required JourneyTaskState task,
    String? submissionText,
    String? attachedFileUrl,
    String? calculatorChoiceTrackValue,
  }) async {
    final progress = session.journey ?? await ensureSeeded(session);
    if (progress.statusFor(task.def.stageId) == JourneyStageUiStatus.comingSoon) {
      throw StateError('stage_coming_soon');
    }

    if (task.def.kind == JourneyTaskKind.advisorCheckpoint) {
      throw StateError('use_advisor_checkpoint_flow');
    }

    if (submissionText != null) task.submissionText = submissionText;
    if (attachedFileUrl != null) task.attachedFileUrl = attachedFileUrl;

    if (task.def.kind == JourneyTaskKind.calculator &&
        task.def.setsTrackKey != null) {
      final value = calculatorChoiceTrackValue ?? task.def.setsTrackValue ?? '';
      if (value.isNotEmpty) {
        progress.selectedTracks[task.def.setsTrackKey!] = value;
      }
    }

    if (task.def.kind == JourneyTaskKind.learn) {
      task.status = JourneyTaskStatus.verified;
      task.completedAt = DateTime.now();
      task.aiAuditFeedback = 'Briefing acknowledged.';
      _awardBadge(progress, task.def.badgeOnVerify);
      await _saveTask(session, progress, task);
      await _maybeCompleteStage(session, progress, task.def.stageId);
      return;
    }

    task.status = JourneyTaskStatus.submitted;
    final audit = await _auditTask(session, task);
    task.aiAuditFeedback = audit.feedback;
    task.status = audit.verified
        ? JourneyTaskStatus.verified
        : JourneyTaskStatus.needsRevision;
    if (audit.verified) {
      task.completedAt = DateTime.now();
      _awardBadge(progress, task.def.badgeOnVerify);
    }
    await _saveTask(session, progress, task);

    // Why: funding track may inject track-scoped tasks after calculator.
    if (task.def.kind == JourneyTaskKind.calculator) {
      await _mergeMissingTrackTasks(session, progress);
    }

    if (audit.verified) {
      await _maybeCompleteStage(session, progress, task.def.stageId);
      // Why: fire-and-forget cheap extract — never block the user on harvest.
      unawaited(_harvestInsight(session, task, backfill: false));
    }
    session.applyJourneyProgress(progress);
  }

  /// Backfill a skipped stage task (Contribute your experience / Veteran path).
  Future<void> submitBackfill({
    required SessionState session,
    required JourneyTaskState task,
    required String submissionText,
  }) async {
    final progress = session.journey ?? await ensureSeeded(session);
    if (progress.statusFor(task.def.stageId) !=
        JourneyStageUiStatus.skippedUnverified) {
      await submitTask(
        session: session,
        task: task,
        submissionText: submissionText,
      );
      return;
    }
    task.submissionText = submissionText;
    task.status = JourneyTaskStatus.submitted;
    final audit = await _auditTask(session, task);
    task.aiAuditFeedback = audit.feedback;
    task.status = audit.verified
        ? JourneyTaskStatus.verified
        : JourneyTaskStatus.needsRevision;
    if (audit.verified) {
      task.completedAt = DateTime.now();
      _awardBadge(progress, task.def.badgeOnVerify);
      await _saveTask(session, progress, task);
      await _maybeResolveSkippedStage(session, progress, task.def.stageId);
      unawaited(_harvestInsight(session, task, backfill: true));
    } else {
      await _saveTask(session, progress, task);
    }
  }

  Future<void> _maybeResolveSkippedStage(
    SessionState session,
    JourneyProgress progress,
    String stageId,
  ) async {
    final tasks = progress.tasksForStage(stageId);
    if (tasks.isEmpty) return;
    final done = tasks.every((t) => t.status == JourneyTaskStatus.verified);
    if (!done) return;
    progress.stageStatus[stageId] = JourneyStageUiStatus.completed;
    if (!progress.hasSkippedUnverified) {
      _awardBadge(progress, 'Trailblazer');
      _awardBadge(progress, 'Visa Veteran');
    }
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
  }

  Future<void> _harvestInsight(
    SessionState session,
    JourneyTaskState task, {
    required bool backfill,
  }) async {
    final text = task.submissionText.trim();
    if (text.length < 24) return;
    try {
      final callable = _functions.httpsCallable(
        'extractJourneyInsight',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 25)),
      );
      await callable.call(<String, dynamic>{
        'taskId': task.id,
        'title': task.def.title,
        'stageId': task.def.stageId,
        'pathway': session.pathway?.name,
        'corridor': session.corridor.name,
        'submissionText': text,
        'backfill': backfill,
      });
    } catch (e) {
      debugPrint('extractJourneyInsight_skip: $e');
    }
  }

  /// True when a live stage just flipped to completed (for confetti / Trailblazer prompt).
  bool didJustCompleteStage(JourneyProgress progress, String stageId) =>
      progress.statusFor(stageId) == JourneyStageUiStatus.completed;

  Future<void> completeAdvisorCheckpoint({
    required SessionState session,
    required JourneyTaskState task,
  }) async {
    final progress = session.journey ?? await ensureSeeded(session);
    task.status = JourneyTaskStatus.verified;
    task.completedAt = DateTime.now();
    task.aiAuditFeedback =
        'Advisor checkpoint recorded. Continue with your Plan booking / HITL ticket.';
    _awardBadge(progress, task.def.badgeOnVerify);
    await _saveTask(session, progress, task);
    await _maybeCompleteStage(session, progress, task.def.stageId);
  }

  /// Upload bytes into the Relocation vault (callable on web).
  Future<String> uploadVaultFile({
    required Uint8List bytes,
    required String taskId,
    String contentType = 'application/octet-stream',
    String fileName = 'upload.bin',
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      if (kDebugMode) {
        return 'local://vault/$taskId/${_uuid.v4()}';
      }
      throw StateError('not_signed_in');
    }
    final callable = _functions.httpsCallable(
      'uploadJourneyVaultFile',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 60)),
    );
    final result = await callable.call(<String, dynamic>{
      'taskId': taskId,
      'fileName': fileName,
      'contentType': contentType,
      'bytesBase64': base64Encode(bytes),
    });
    final data = Map<String, dynamic>.from(result.data as Map);
    final url = '${data['downloadUrl'] ?? ''}'.trim();
    if (url.isEmpty) throw StateError('upload_missing_url');
    return url;
  }

  String buildDossierMarkdown(JourneyProgress progress) {
    final buf = StringBuffer();
    buf.writeln('# gudgide Relocation dossier');
    buf.writeln();
    buf.writeln('- Pathway: ${progress.pathway?.label ?? '—'}');
    buf.writeln(
      '- Corridor: ${progress.corridor == Corridor.uk ? 'United Kingdom' : 'Nigeria'}',
    );
    if (progress.readinessStage != null) {
      buf.writeln('- Readiness: ${progress.readinessStage}');
    }
    if (progress.targetRelocationLabel != null &&
        progress.targetRelocationLabel!.isNotEmpty) {
      buf.writeln('- Target: ${progress.targetRelocationLabel}');
    }
    buf.writeln('- Generated: ${DateTime.now().toUtc().toIso8601String()}');
    buf.writeln();
    for (final stage in JourneyCatalog.stages) {
      buf.writeln('## Stage ${stage.number}: ${stage.title}');
      final tasks = progress.tasksForStage(stage.id);
      if (tasks.isEmpty) {
        buf.writeln('_No tasks for current pathway / tracks._');
        buf.writeln();
        continue;
      }
      for (final t in tasks) {
        buf.writeln('### ${t.def.title}');
        buf.writeln('- Status: ${t.status.name}');
        if (t.submissionText.isNotEmpty) {
          buf.writeln('- Submission:');
          buf.writeln();
          buf.writeln(t.submissionText);
          buf.writeln();
        }
        if (t.attachedFileUrl.isNotEmpty) {
          buf.writeln('- Attachment: ${t.attachedFileUrl}');
        }
        if (t.aiAuditFeedback.isNotEmpty) {
          buf.writeln('- AI verification: ${t.aiAuditFeedback}');
        }
        buf.writeln();
      }
    }
    if (progress.badges.isNotEmpty) {
      buf.writeln('## Badges');
      for (final b in progress.badges) {
        buf.writeln('- $b');
      }
    }
    return buf.toString();
  }

  JourneyProgress _buildFromCatalog(SessionState session) {
    final defs = JourneyCatalog.tasksFor(pathway: session.pathway);
    final entryId = session.journeyEntryStageId ?? 'stage-1';
    final entryNum = JourneyCatalog.stageById(entryId).number.clamp(1, 5);

    final progress = JourneyProgress(
      pathway: session.pathway,
      corridor: session.corridor,
      readinessStage: session.readinessStage,
      activeStageId: 'stage-$entryNum',
      entryStageId: 'stage-$entryNum',
      targetRelocationLabel: session.journey?.targetRelocationLabel,
      shareStageWinInChat: session.journey?.shareStageWinInChat ?? false,
    );

    for (final stage in JourneyCatalog.stages) {
      if (stage.comingSoon) {
        progress.stageStatus[stage.id] = JourneyStageUiStatus.comingSoon;
      } else if (stage.number < entryNum) {
        // Why: flexible entry — prior stages are skipped until the user backfills.
        progress.stageStatus[stage.id] = JourneyStageUiStatus.skippedUnverified;
      } else if (stage.number == entryNum) {
        progress.stageStatus[stage.id] = JourneyStageUiStatus.active;
      } else {
        progress.stageStatus[stage.id] = JourneyStageUiStatus.locked;
      }
    }

    if (entryNum >= 4) {
      progress.arrivedAt = DateTime.now();
    }

    for (final def in defs) {
      final stageStatus = progress.statusFor(def.stageId);
      final initial = stageStatus == JourneyStageUiStatus.active ||
              stageStatus == JourneyStageUiStatus.skippedUnverified
          ? JourneyTaskStatus.available
          : JourneyTaskStatus.locked;
      progress.tasks.add(JourneyTaskState(id: def.id, def: def, status: initial));
    }
    return progress;
  }

  Future<void> _writeSeed(
    String uid,
    SessionState session,
    JourneyProgress progress,
  ) async {
    final batch = _db.batch();
    batch.set(_journeyRef(uid), _journeyDocMap(session, progress));
    for (final task in progress.tasks) {
      batch.set(_tasksRef(uid).doc(task.id), {
        ...task.toFirestore(),
        'status': journeyTaskStatusFirestore(task.status),
      });
    }
    await batch.commit();
  }

  Map<String, dynamic> _journeyDocMap(
    SessionState session,
    JourneyProgress progress,
  ) {
    return {
      'pathway': session.pathway?.name ?? progress.pathway?.name,
      'corridor': session.corridor.name,
      'readinessStage': session.readinessStage ?? progress.readinessStage,
      'activeStageId': progress.activeStageId,
      'stageStatus': {
        for (final e in progress.stageStatus.entries)
          e.key: journeyStageStatusFirestore(e.value),
      },
      'selectedTracks': progress.selectedTracks,
      'targetRelocationLabel': progress.targetRelocationLabel,
      'badges': progress.badges,
      'shareStageWinInChat': progress.shareStageWinInChat,
      'entryStageId': progress.entryStageId ?? session.journeyEntryStageId,
      if (progress.arrivedAt != null)
        'arrivedAt': Timestamp.fromDate(progress.arrivedAt!),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  Future<JourneyProgress> _loadProgress(
    String uid,
    SessionState session,
    Map<String, dynamic> data,
  ) async {
    final progress = _buildFromCatalog(session);
    final entryFromDoc = data['entryStageId'] as String?;
    if (entryFromDoc != null && entryFromDoc.isNotEmpty) {
      progress.entryStageId = entryFromDoc;
      session.journeyEntryStageId ??= entryFromDoc;
    }
    progress.activeStageId = '${data['activeStageId'] ?? progress.activeStageId}';
    progress.targetRelocationLabel = data['targetRelocationLabel'] as String?;
    progress.shareStageWinInChat = data['shareStageWinInChat'] == true;
    progress.arrivedAt = _parseTime(data['arrivedAt']);
    if (data['badges'] is List) {
      progress.badges
        ..clear()
        ..addAll((data['badges'] as List).map((e) => '$e'));
    }
    if (data['selectedTracks'] is Map) {
      progress.selectedTracks
        ..clear()
        ..addAll(
          (data['selectedTracks'] as Map).map(
            (k, v) => MapEntry('$k', '$v'),
          ),
        );
    }
    if (data['stageStatus'] is Map) {
      for (final e in (data['stageStatus'] as Map).entries) {
        progress.stageStatus['${e.key}'] = parseStageStatus('${e.value}');
      }
    }

    // Rebuild task list with track filters after loading tracks.
    final defs = JourneyCatalog.tasksFor(
      pathway: session.pathway,
      selectedTracks: progress.selectedTracks,
    );
    progress.tasks
      ..clear()
      ..addAll(
        defs.map(
          (d) {
            final stageStatus = progress.statusFor(d.stageId);
            final open = stageStatus == JourneyStageUiStatus.active ||
                stageStatus == JourneyStageUiStatus.skippedUnverified;
            return JourneyTaskState(
              id: d.id,
              def: d,
              status: open
                  ? JourneyTaskStatus.available
                  : JourneyTaskStatus.locked,
            );
          },
        ),
      );

    final taskSnaps = await _tasksRef(uid).get();
    final byId = {for (final d in taskSnaps.docs) d.id: d.data()};
    for (final task in progress.tasks) {
      final raw = byId[task.id];
      if (raw == null) continue;
      task.status = _parseStatus(raw['status'] as String?);
      task.submissionText = '${raw['submissionText'] ?? ''}';
      task.attachedFileUrl = '${raw['attachedFileUrl'] ?? ''}';
      task.aiAuditFeedback = '${raw['aiAuditFeedback'] ?? ''}';
      task.completedAt = _parseTime(raw['completedAt']);
      // Why: older seeds locked skipped stages; reopen for veteran backfill.
      final stageStatus = progress.statusFor(task.def.stageId);
      final shouldBeOpen = stageStatus == JourneyStageUiStatus.active ||
          stageStatus == JourneyStageUiStatus.skippedUnverified;
      if (shouldBeOpen && task.status == JourneyTaskStatus.locked) {
        task.status = JourneyTaskStatus.available;
      }
    }

    if (progress.arrivedAt != null) {
      _unlockPostArrival(progress);
    }
    return progress;
  }

  Future<void> _mergeMissingTrackTasks(
    SessionState session,
    JourneyProgress progress,
  ) async {
    final defs = JourneyCatalog.tasksFor(
      pathway: session.pathway,
      selectedTracks: progress.selectedTracks,
    );
    final existing = {for (final t in progress.tasks) t.id};
    for (final def in defs) {
      if (existing.contains(def.id)) continue;
      final stageStatus = progress.statusFor(def.stageId);
      final open = stageStatus == JourneyStageUiStatus.active ||
          stageStatus == JourneyStageUiStatus.skippedUnverified;
      progress.tasks.add(
        JourneyTaskState(
          id: def.id,
          def: def,
          status: open
              ? JourneyTaskStatus.available
              : JourneyTaskStatus.locked,
        ),
      );
    }
    await _persistJourneyMeta(session, progress);
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    final batch = _db.batch();
    for (final task in progress.tasks) {
      if (!existing.contains(task.id)) {
        batch.set(_tasksRef(uid).doc(task.id), {
          ...task.toFirestore(),
          'status': journeyTaskStatusFirestore(task.status),
        });
      }
    }
    await batch.commit();
  }

  Future<void> _saveTask(
    SessionState session,
    JourneyProgress progress,
    JourneyTaskState task,
  ) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid != null) {
      await _tasksRef(uid).doc(task.id).set({
        ...task.toFirestore(),
        'status': journeyTaskStatusFirestore(task.status),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      await _persistJourneyMeta(session, progress);
    }
    session.applyJourneyProgress(progress);
  }

  Future<void> _persistJourneyMeta(
    SessionState session,
    JourneyProgress progress,
  ) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _journeyRef(uid).set(
      _journeyDocMap(session, progress),
      SetOptions(merge: true),
    );
  }

  void _unlockPostArrival(JourneyProgress progress) {
    for (final stage in JourneyCatalog.stages) {
      if (stage.comingSoon) {
        progress.stageStatus[stage.id] = JourneyStageUiStatus.comingSoon;
        continue;
      }
      if (stage.number < 4) {
        final current = progress.stageStatus[stage.id];
        // Why: veterans keep Skipped (Unverified) for backfill — do not auto-complete.
        if (current == JourneyStageUiStatus.skippedUnverified) continue;
        if (current != JourneyStageUiStatus.completed) {
          progress.stageStatus[stage.id] = JourneyStageUiStatus.completed;
        }
      }
    }
    if (progress.statusFor('stage-4') == JourneyStageUiStatus.locked) {
      progress.stageStatus['stage-4'] = JourneyStageUiStatus.active;
      progress.activeStageId = 'stage-4';
      for (final t in progress.tasksForStage('stage-4')) {
        if (t.status == JourneyTaskStatus.locked) {
          t.status = JourneyTaskStatus.available;
        }
      }
    }
  }

  Future<void> _maybeCompleteStage(
    SessionState session,
    JourneyProgress progress,
    String stageId,
  ) async {
    final stage = JourneyCatalog.stageById(stageId);
    if (stage.comingSoon) return;

    final tasks = progress.tasksForStage(stageId);
    if (tasks.isEmpty) return;
    final allDone = tasks.every((t) => t.status == JourneyTaskStatus.verified);
    if (!allDone) return;

    progress.stageStatus[stageId] = JourneyStageUiStatus.completed;
    final badge = 'Stage ${stage.number} complete';
    _awardBadge(progress, badge);

    // Unlock next non-coming-soon stage (post-arrival stages need arrivedAt).
    JourneyStageDef? next;
    for (final s in JourneyCatalog.stages) {
      if (s.number == stage.number + 1) {
        next = s;
        break;
      }
    }
    if (next != null) {
      if (next.comingSoon) {
        progress.stageStatus[next.id] = JourneyStageUiStatus.comingSoon;
      } else if (next.number >= 4 && progress.arrivedAt == null) {
        // Stay completed on stage 3 until user marks arrived.
      } else {
        progress.stageStatus[next.id] = JourneyStageUiStatus.active;
        progress.activeStageId = next.id;
        for (final t in progress.tasksForStage(next.id)) {
          if (t.status == JourneyTaskStatus.locked) {
            t.status = JourneyTaskStatus.available;
          }
        }
      }
    }

    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);

    if (progress.shareStageWinInChat) {
      await _postStageWin(session, stage);
    }
  }

  Future<void> _postStageWin(SessionState session, JourneyStageDef stage) async {
    if (!session.canJoinCommunityChat) return;
    final name = session.profile.fullLegalName.trim().isEmpty
        ? 'A community member'
        : session.profile.fullLegalName.trim().split(RegExp(r'\s+')).first;
    session.addCommunityMessage(
      ChatLine(
        author: name,
        text:
            'Milestone: completed Journey stage ${stage.number} — ${stage.title}.',
        corridor: session.corridor,
        at: DateTime.now(),
      ),
    );
  }

  void _awardBadge(JourneyProgress progress, String? badge) {
    if (badge == null || badge.isEmpty) return;
    if (!progress.badges.contains(badge)) progress.badges.add(badge);
  }

  Future<({bool verified, String feedback})> _auditTask(
    SessionState session,
    JourneyTaskState task,
  ) async {
    try {
      final callable = _functions.httpsCallable(
        'auditJourneyTask',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 45)),
      );
      final result = await callable.call(<String, dynamic>{
        'taskId': task.id,
        'title': task.def.title,
        'kind': task.def.kind.name,
        'pathway': session.pathway?.name,
        'corridor': session.corridor.name,
        'submissionText': task.submissionText,
        'attachedFileUrl': task.attachedFileUrl,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return (
        verified: data['verified'] == true,
        feedback: '${data['feedback'] ?? 'Reviewed.'}',
      );
    } catch (e) {
      debugPrint('auditJourneyTask_fallback: $e');
      // Why: offline / missing function still lets scaffold progress with a clear note.
      final thin = task.submissionText.trim().length < 12 &&
          task.attachedFileUrl.isEmpty &&
          task.def.kind != JourneyTaskKind.calculator;
      if (thin) {
        return (
          verified: false,
          feedback:
              'Add more detail or an attachment, then submit again for verification.',
        );
      }
      return (
        verified: true,
        feedback:
            'Local verification: submission recorded. Cloud AI audit unavailable — re-submit later for a full check against current guidance.',
      );
    }
  }

  JourneyTaskStatus _parseStatus(String? raw) {
    if (raw == 'needs_revision') return JourneyTaskStatus.needsRevision;
    for (final v in JourneyTaskStatus.values) {
      if (v.name == raw) return v;
    }
    return JourneyTaskStatus.locked;
  }

  DateTime? _parseTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }
}
