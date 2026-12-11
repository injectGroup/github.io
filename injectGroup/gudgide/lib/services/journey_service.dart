import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/journey/journey_act_contracts.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_opening_script.dart';
import 'package:gudgide/features/journey/journey_pathway_reroute.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/journey/journey_progress_repair.dart';
import 'package:gudgide/features/journey/journey_upstream_impact.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/journey_proof.dart';
import 'package:gudgide/features/journey/journey_stage_progress.dart';
import 'package:gudgide/services/journey_scheduled_notices.dart';
import 'package:gudgide/services/auth_service.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:uuid/uuid.dart';

/// Outcome of posting a Journey stage-win milestone into chat.
class StageWinShareResult {
  const StageWinShareResult({
    required this.posted,
    this.roomId,
    this.messageId,
  });

  static const notPosted = StageWinShareResult(posted: false);

  final bool posted;
  final String? roomId;
  final String? messageId;

  bool get canOpenInChat =>
      posted &&
      (roomId?.isNotEmpty ?? false) &&
      (messageId?.isNotEmpty ?? false);
}

/// Persists Journey stage/task progress under `journeys/{uid}`.
class JourneyService {
  JourneyService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
    CommunityChatService? communityChat,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _db = firestore ?? FirebaseFirestore.instance,
       _functions = functions ?? FirebaseFunctions.instance,
       _communityChat = communityChat ?? CommunityChatService();

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;
  final CommunityChatService _communityChat;
  final _uuid = const Uuid();

  DocumentReference<Map<String, dynamic>> _journeyRef(String uid) =>
      _db.collection('journeys').doc(uid);

  CollectionReference<Map<String, dynamic>> _tasksRef(String uid) =>
      _journeyRef(uid).collection('tasks');

  CollectionReference<Map<String, dynamic>> _sharesRef(String uid) =>
      _journeyRef(uid).collection('dossierShares');

  DocumentReference<Map<String, dynamic>> _inviteRef(String shareId) =>
      _db.collection('dossierInvites').doc(shareId);

  DocumentReference<Map<String, dynamic>> _inviteIndexRef(
    String ownerUid,
    String email,
  ) =>
      _db.collection('dossierInviteIndex').doc(_inviteIndexId(ownerUid, email));

  /// Offline / widget-test stand-in for dossier shares when Auth has no uid.
  static final List<DossierShare> _localShares = <DossierShare>[];

  static String _inviteIndexId(String ownerUid, String email) =>
      '${ownerUid}__${email.trim().toLowerCase()}';

  static String normalizeInviteEmail(String email) =>
      email.trim().toLowerCase();

  /// Public web link invitees open after signing in with the invited email.
  static String dossierShareLink(String shareId) =>
      'https://gudgide.web.app/?dossier=$shareId';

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
    // Why: Settings destination flip used to skip reseed when pathway stayed
    // compatible — heal GB↔NG mismatch so local runs do not keep UKVI spines.
    final storedDest = data['destinationCountry'] as String?;
    if (destinationCountryChanged(storedDest, session.destinationCountry)) {
      return reseedForDestinationChange(
        session,
        fromDestination: storedDest,
      );
    }
    // Why: legacy journey docs lack destinationCountry; if the member is on NG
    // but stored tasks are still the GB spine, force the destination pack.
    if (storedDest == null &&
        isNgDestination(session.destinationCountry) &&
        await _legacyJourneyLooksGbBound(uid)) {
      return reseedForDestinationChange(
        session,
        fromDestination: kUkDestinationCountryCode,
      );
    }

    final loaded = await _loadProgress(uid, session, data);
    // Why: if Journey was seeded before the onboarding pin landed, rebuild from
    // the session pin so Chat / Workspace default to the stage the user chose.
    final pin = session.journeyEntryStageId?.trim();
    final loadedEntry = loaded.entryStageId?.trim();
    final pinMissingOnJourney =
        pin != null &&
        pin.isNotEmpty &&
        (loadedEntry == null || loadedEntry.isEmpty);
    final pinDisagreesWithFreshSeed =
        pin != null &&
        pin.isNotEmpty &&
        loadedEntry != null &&
        loadedEntry.isNotEmpty &&
        loadedEntry != pin &&
        loaded.activeStageId == loadedEntry &&
        !loaded.stageStatus.values.any(
          (s) => s == JourneyStageUiStatus.completed,
        );
    if (pinMissingOnJourney || pinDisagreesWithFreshSeed) {
      return reseedForPathwayChange(session);
    }
    session.applyJourneyProgress(loaded);
    return loaded;
  }

  Future<bool> _legacyJourneyLooksGbBound(String uid) async {
    final existing = await _tasksRef(uid).get();
    if (existing.docs.isEmpty) return false;
    final ids = existing.docs.map((d) => d.id).toSet();
    const gbMarkers = {
      's1-learn-overview',
      's3-fx-transfer',
      's3-workers-cos',
      's3-students-cas',
      's3-confirm-arrived',
    };
    final ngMarkers = ids.where(
      (id) => id.contains('-ng-dest-') || id.contains('-ng-citizen-'),
    );
    if (ngMarkers.isNotEmpty) return false;
    return ids.intersection(gbMarkers).isNotEmpty;
  }

  /// Re-seed when pathway changes using the carry / retire contract.
  ///
  /// Keeps vault URLs + companion threads on tasks that still match the new
  /// catalog; deletes retired pathway-scoped tasks; records [lastRerouteSummary].
  Future<JourneyProgress> reseedForPathwayChange(SessionState session) async {
    return _reseedCatalog(
      session,
      summaryBuilder: (plan, _, _) => plan.memberSummary,
      extraDropMilestones: const {},
    );
  }

  /// Re-seed when destination changes (GB↔NG) even if pathway stays the same.
  Future<JourneyProgress> reseedForDestinationChange(
    SessionState session, {
    String? fromDestination,
  }) async {
    final priorDest = fromDestination ?? kUkDestinationCountryCode;
    return _reseedCatalog(
      session,
      summaryBuilder: (plan, _, _) => destinationRerouteMemberSummary(
        fromDestination: priorDest,
        toDestination: session.destinationCountry,
        plan: plan,
      ),
      extraDropMilestones: kDestinationFlipDropMilestones,
      fromDestinationOverride: priorDest,
    );
  }

  Future<JourneyProgress> _reseedCatalog(
    SessionState session, {
    required String Function(
      PathwayReroutePlan plan,
      MigrationPathway? priorPathway,
      MigrationPathway toPathway,
    ) summaryBuilder,
    required Set<String> extraDropMilestones,
    String? fromDestinationOverride,
  }) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    final toPathway = session.pathway ?? MigrationPathway.other;
    final fresh = _buildFromCatalog(session);
    if (uid == null) {
      final offlinePlan = planPathwayReroute(
        from: session.journey?.pathway,
        to: toPathway,
        priorTaskIds: session.journey?.tasks.map((t) => t.id) ?? const [],
        corridor: session.corridor,
        destinationCountry: session.destinationCountry,
        selectedTracks: session.journey?.selectedTracks ?? const {},
      );
      fresh.lastRerouteSummary = summaryBuilder(
        offlinePlan,
        session.journey?.pathway,
        toPathway,
      );
      session.applyJourneyProgress(fresh);
      return fresh;
    }

    final journeySnap = await _journeyRef(uid).get();
    final priorPathway = _pathwayFrom(
      '${journeySnap.data()?['pathway'] ?? session.journey?.pathway?.name ?? ''}',
    );
    final existing = await _tasksRef(uid).get();
    final priorIds = existing.docs.map((d) => d.id).toList();
    final plan = planPathwayReroute(
      from: priorPathway,
      to: toPathway,
      priorTaskIds: priorIds,
      corridor: session.corridor,
      destinationCountry: session.destinationCountry,
      selectedTracks: session.journey?.selectedTracks ?? const {},
    );
    final summary = summaryBuilder(plan, priorPathway, toPathway);
    fresh.lastRerouteSummary = summary;

    final keepById = <String, Map<String, dynamic>>{};
    for (final doc in existing.docs) {
      final d = doc.data();
      final history = d['companionHistory'];
      final hasCompanion = history is List && history.isNotEmpty;
      final keepPayload = d['status'] == 'verified' ||
          d['attachedFileUrl'] != null ||
          hasCompanion;
      // Why: only carry state for tasks that still exist on the new catalog.
      if (keepPayload && plan.carryTaskIds.contains(doc.id)) {
        keepById[doc.id] = d;
      }
    }

    final batch = _db.batch();
    // Why: delete retired destination/pathway tasks (even if verified) and
    // unfinished shared tasks; only merge keepById (carry + verified/vault).
    for (final doc in existing.docs) {
      if (!keepById.containsKey(doc.id)) {
        batch.delete(doc.reference);
      }
    }

    for (final task in fresh.tasks) {
      final prior = keepById[task.id];
      if (prior != null) {
        task.status = _parseStatus(prior['status'] as String?);
        task.submissionText = '${prior['submissionText'] ?? ''}';
        task.attachedFileUrl = '${prior['attachedFileUrl'] ?? ''}';
        task.aiAuditFeedback = '${prior['aiAuditFeedback'] ?? ''}';
        task.companionHistory
          ..clear()
          ..addAll(
            JourneyTaskState.fromFirestore(prior, task.def).companionHistory,
          );
      }
      batch.set(
        _tasksRef(uid).doc(task.id),
        task.toFirestore(),
        SetOptions(merge: true),
      );
    }

    final meta = _journeyDocMap(session, fresh);
    meta['lastRerouteSummary'] = summary;
    meta['lastRerouteAt'] = FieldValue.serverTimestamp();
    meta['lastRerouteFrom'] = priorPathway?.name;
    meta['lastRerouteTo'] = toPathway.name;
    if (fromDestinationOverride != null) {
      meta['lastRerouteFromDestination'] = fromDestinationOverride;
      meta['lastRerouteToDestination'] =
          effectiveDestinationCountry(session.destinationCountry);
    }
    batch.set(_journeyRef(uid), meta, SetOptions(merge: true));
    await batch.commit();

    final drop = <String>{
      ...plan.dropMilestoneKeys,
      ...extraDropMilestones,
    };
    if (drop.isNotEmpty) {
      await _dropPathwayMilestones(uid, drop);
    }

    repairJourneyStageStatuses(
      fresh,
      isPlus: isPlusMember(session.profile, roles: session.roles),
    );
    session.applyJourneyProgress(fresh);
    return fresh;
  }

  Future<void> _dropPathwayMilestones(
    String uid,
    Set<String> keys,
  ) async {
    if (keys.isEmpty) return;
    final userRef = _db.collection('users').doc(uid);
    final snap = await userRef.get();
    final raw = snap.data()?['relocationMilestones'];
    if (raw is! Map) return;
    final next = Map<String, dynamic>.from(raw);
    var changed = false;
    for (final key in keys) {
      if (next.remove(key) != null) changed = true;
    }
    if (!changed) return;
    await userRef.set({
      'relocationMilestones': next,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Why: verifying an act-contract step means that logistics item is sorted —
  /// later Journey cold-opens must not re-remind (TB / VAC / etc.).
  Future<void> _closeActMilestoneForVerifiedTask(
    String uid,
    String taskId,
  ) async {
    final contract = journeyActContractFor(taskId);
    if (contract == null) return;
    final userRef = _db.collection('users').doc(uid);
    final snap = await userRef.get();
    final raw = snap.data()?['relocationMilestones'];
    final next = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};
    var changed = _writeClosedActMilestone(
      next,
      contract.milestoneKey,
    );
    // Why: student/worker harvest stores "visa interview" on visa_interview, but
    // s3-visa-decision owns interview+outcome — cascade so housing stops citing
    // a provisional Dec interview window after decision is verified.
    if (contract.milestoneKey == 'visa_decision') {
      if (_writeClosedActMilestone(
        next,
        'visa_interview',
        closedNote: 'Closed with visa decision',
      )) {
        changed = true;
      }
    }
    if (!changed) return;
    await userRef.set({
      'relocationMilestones': next,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Returns true when [milestones] was mutated for [key].
  bool _writeClosedActMilestone(
    Map<String, dynamic> milestones,
    String key, {
    String closedNote = 'Closed when Journey step verified',
  }) {
    final existing = milestones[key];
    final status = existing is Map
        ? '${existing['status'] ?? ''}'.trim().toLowerCase()
        : '';
    final priorWindow =
        existing is Map ? '${existing['targetWindow'] ?? ''}'.trim() : '';
    final priorNote =
        existing is Map ? '${existing['note'] ?? ''}'.trim() : '';
    // Why: "Awaiting booking…" notes on CLOSED keys still fuel re-reminders.
    final scrubbedNote = _scrubOpenActionMilestoneNote(
      priorNote,
      fallback: closedNote,
    );
    if (status == 'booked' || status == 'done') {
      if (scrubbedNote == priorNote) return false;
      milestones[key] = {
        'status': status,
        'targetWindow': priorWindow,
        'note': scrubbedNote,
      };
      return true;
    }
    milestones[key] = {
      'status': 'done',
      'targetWindow': priorWindow,
      'note': scrubbedNote,
    };
    return true;
  }

  String _scrubOpenActionMilestoneNote(
    String note, {
    String fallback = 'Closed when Journey step verified',
  }) {
    final raw = note.trim();
    if (raw.isEmpty) return fallback;
    if (RegExp(
      r'\b(awaiting|still\s+need|book(?:ing)?\s+(?:soon|now|window)|not\s+yet\s+booked)\b',
      caseSensitive: false,
    ).hasMatch(raw)) {
      return fallback;
    }
    return raw;
  }

  /// Why: older verifies left `tb_test` / VAC provisional, so later cold-opens
  /// kept re-reminding. Heal on every Journey load when the act step is verified.
  Future<void> _repairClosedActMilestonesForVerifiedTasks(
    String uid,
    JourneyProgress progress,
  ) async {
    final verifiedActIds = progress.tasks
        .where(
          (t) =>
              t.status == JourneyTaskStatus.verified &&
              journeyActContractFor(t.id) != null,
        )
        .map((t) => t.id)
        .toList();
    if (verifiedActIds.isEmpty) return;
    for (final id in verifiedActIds) {
      await _closeActMilestoneForVerifiedTask(uid, id);
    }
  }

  /// Why: retired `s3-landing-plan` calendar rows still say "Flight, TB test…"
  /// and stay pending after the split — clear them when the replacement steps
  /// (or TB) are already verified so Workspace stops nagging.
  Future<void> _scrubLegacyLandingPlanCalendar(String uid) async {
    final months = await _db
        .collection('users')
        .doc(uid)
        .collection('workspaceCalendar')
        .get();
    for (final doc in months.docs) {
      final raw = doc.data()['events'];
      if (raw is! List) continue;
      var changed = false;
      final next = <Map<String, dynamic>>[];
      for (final item in raw) {
        if (item is! Map) continue;
        final map = Map<String, dynamic>.from(item);
        final id = '${map['id'] ?? ''}';
        final journeyTaskId = '${map['journeyTaskId'] ?? ''}';
        final title = '${map['title'] ?? ''}';
        final isLegacyLanding = id == 'journey_s3-landing-plan' ||
            journeyTaskId == 's3-landing-plan' ||
            journeyTaskId == 's3-citizen-landing-plan' ||
            RegExp(
              r'flight,\s*tb\s*test',
              caseSensitive: false,
            ).hasMatch(title);
        if (isLegacyLanding && '${map['status']}' != 'done') {
          map['status'] = 'done';
          map['colorState'] = 'done';
          changed = true;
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

  /// Sets relocation arrival/intake anchor used by Workspace backward scheduling.
  Future<void> setTargetArrival(
    SessionState session, {
    required DateTime arrivalAt,
    String? label,
  }) async {
    final progress = session.journey;
    if (progress == null) return;
    progress.targetArrivalAt = arrivalAt.toUtc();
    if (label != null && label.isNotEmpty) {
      progress.targetRelocationLabel = label;
    }
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
  }

  Future<void> markArrived(SessionState session) async {
    final progress = session.journey ?? await ensureSeeded(session);
    progress.arrivedAt = DateTime.now();
    repairJourneyStageStatuses(
      progress,
      isPlus: isPlusMember(session.profile, roles: session.roles),
    );
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
  }

  /// Toggles stage-win sharing in community chat. When turning **on**, also
  /// posts the latest completed stage that has not been shared yet (so finishing
  /// Stage 3 then flipping the switch still celebrates in chat).
  ///
  /// Returns whether a chat message was written during this call.
  Future<bool> setShareStageWinInChat(SessionState session, bool value) async {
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
    if (!value) return false;
    final stage = latestUnsharedCompletedStage(progress);
    if (stage == null) return false;
    return (await shareStageWinToLounge(session, stage)).posted;
  }

  Future<void> submitTask({
    required SessionState session,
    required JourneyTaskState task,
    String? submissionText,
    String? attachedFileUrl,
    String? calculatorChoiceTrackValue,
    String? externalConfirmationRef,
  }) async {
    final progress = session.journey ?? await ensureSeeded(session);
    if (progress.statusFor(task.def.stageId) ==
        JourneyStageUiStatus.comingSoon) {
      throw StateError('stage_coming_soon');
    }

    if (task.def.kind == JourneyTaskKind.advisorCheckpoint) {
      throw StateError('use_advisor_checkpoint_flow');
    }

    // Why: detect re-finish of an already verified step for upstream impact.
    final priorStatus = task.status;
    final priorSubmission = task.submissionText;

    if (submissionText != null) task.submissionText = submissionText;
    if (attachedFileUrl != null) task.attachedFileUrl = attachedFileUrl;
    if (externalConfirmationRef != null) {
      task.externalConfirmationRef = externalConfirmationRef.trim();
    }

    if (task.def.kind == JourneyTaskKind.calculator &&
        task.def.setsTrackKey != null) {
      final value = calculatorChoiceTrackValue ?? task.def.setsTrackValue ?? '';
      if (value.isNotEmpty) {
        progress.selectedTracks[task.def.setsTrackKey!] = value;
      }
    }

    final uid = session.profile.uid ?? _auth.currentUser?.uid;

    // Why: client may write submitted draft fields; Verified is Functions-owned.
    task.status = JourneyTaskStatus.submitted;
    if (uid != null) {
      await _tasksRef(uid).doc(task.id).set({
        'submissionText': task.submissionText,
        'attachedFileUrl': task.attachedFileUrl,
        if (task.externalConfirmationRef.trim().isNotEmpty)
          'externalConfirmationRef': task.externalConfirmationRef.trim(),
        'status': journeyTaskStatusFirestore(JourneyTaskStatus.submitted),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    final finalized = await _finalizeTaskRemote(
      session: session,
      task: task,
      selfAttested: false,
    );
    _applyFinalizeToTask(task, finalized);

    final passed = task.status == JourneyTaskStatus.verified;
    if (passed) {
      task.completedAt ??= DateTime.now();
      _awardBadge(progress, task.def.badgeOnVerify);
      _stampArrivedIfConfirmTask(progress, task);
      if (uid != null) {
        await _closeActMilestoneForVerifiedTask(uid, task.id);
      }
    }

    _refreshStageProgressLocal(progress);
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);

    if (task.def.kind == JourneyTaskKind.calculator) {
      await _mergeMissingTrackTasks(session, progress);
    }

    if (passed) {
      await _cascadeAfterUpstreamRevisit(
        session: session,
        progress: progress,
        task: task,
        priorStatus: priorStatus,
        priorSubmission: priorSubmission,
      );
      await _clearImpactIdIfResolved(session, progress, task);
      await _maybeCompleteStage(session, progress, task.def.stageId);
      if (task.def.kind != JourneyTaskKind.learn) {
        unawaited(_harvestInsight(session, task, backfill: false));
      }
      unawaited(_maybeAwardLifetimeMedals(session, progress));
    }
    unawaited(_syncWorkspaceQuietly(session));
    session.applyJourneyProgress(progress);
  }

  /// Veteran / skipped-stage self-report — no Axis A medal weight (JRN-001).
  Future<void> selfAttestTask({
    required SessionState session,
    required JourneyTaskState task,
  }) async {
    if (!FeatureFlags.journeySelfAttest) {
      throw StateError('self_attest_disabled');
    }
    final progress = session.journey ?? await ensureSeeded(session);
    final finalized = await _finalizeTaskRemote(
      session: session,
      task: task,
      selfAttested: true,
    );
    _applyFinalizeToTask(task, finalized);
    _refreshStageProgressLocal(progress);
    await _persistJourneyMeta(session, progress);
    await _maybeCompleteStage(session, progress, task.def.stageId);
    session.applyJourneyProgress(progress);
    unawaited(_syncWorkspaceQuietly(session));
  }

  /// Between Stages return / shown instrumentation (P0).
  Future<void> recordBetweenStagesEvent(
    SessionState session, {
    required String eventType,
    String? status,
  }) async {
    final progress = session.journey;
    if (progress == null) return;
    // Why: shell/OTP races can mount Journey briefly without Auth — skip the
    // callable instead of flooding unauthenticated errors in the debug console.
    if (_auth.currentUser == null) return;
    try {
      final callable = _functions.httpsCallable(
        'recordJourneyFunnelEvent',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
      );
      await callable.call(<String, dynamic>{
        'eventType': eventType,
        'stageId': progress.activeStageId,
        'pathway': session.pathway?.name,
        'corridor': session.corridor.name,
        if (status != null) 'status': status,
      });
    } catch (e) {
      debugPrint('between_stages_event_skip: $e');
    }
  }

  /// Reinstall / app-open reconcile for mirrored ACT notices.
  Future<void> reconcileScheduledNotices(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    final enabled = session.profile.notificationsEnabled != false;
    await JourneyScheduledNotices().reconcileOnDevice(
      uid,
      notificationsEnabled: enabled,
    );
  }

  /// Overview-only parent doc read (stageProgress without task fan-out).
  Future<Map<String, StageProgressSnapshot>> loadStageProgressOnly(
    String uid,
  ) async {
    final snap = await _journeyRef(uid).get();
    final data = snap.data() ?? {};
    final raw = data['stageProgress'];
    if (raw is! Map) return {};
    return {
      for (final e in raw.entries)
        '${e.key}': StageProgressSnapshot.fromFirestore(
          e.value is Map ? Map<String, dynamic>.from(e.value as Map) : null,
        ),
    };
  }

  void _refreshStageProgressLocal(JourneyProgress progress) {
    progress.stageProgress
      ..clear()
      ..addAll(computeStageProgressMap(progress));
  }

  void _applyFinalizeToTask(
    JourneyTaskState task,
    Map<String, dynamic> data,
  ) {
    final status = _parseStatus('${data['status'] ?? ''}');
    task.status = status;
    task.aiAuditFeedback = scrubJourneyAiAuditFeedback(
      '${data['feedback'] ?? task.aiAuditFeedback}',
    );
    task.proofTier = parseProofTier('${data['proofTier'] ?? ''}');
    final rev = data['revision'];
    if (rev is Map) {
      task.revisionSeverity =
          parseRevisionSeverity('${rev['severity'] ?? ''}');
      task.revisionReason = '${rev['reason'] ?? ''}';
    } else {
      task.revisionSeverity = null;
      task.revisionReason = null;
    }
    if (status == JourneyTaskStatus.verified ||
        status == JourneyTaskStatus.selfAttested) {
      task.completedAt ??= DateTime.now();
    }
  }

  Future<Map<String, dynamic>> _finalizeTaskRemote({
    required SessionState session,
    required JourneyTaskState task,
    required bool selfAttested,
  }) async {
    try {
      final callable = _functions.httpsCallable(
        'finalizeJourneyTaskSubmission',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 60)),
      );
      final result = await callable.call(<String, dynamic>{
        'taskId': task.id,
        'title': task.def.title,
        'kind': task.def.kind.name,
        'stageId': task.def.stageId,
        'pathway': session.pathway?.name,
        'corridor': session.corridor.name,
        'submissionText': task.submissionText,
        'attachedFileUrl': task.attachedFileUrl,
        'externalConfirmationRef': task.externalConfirmationRef,
        'selfAttested': selfAttested,
      });
      return Map<String, dynamic>.from(result.data as Map);
    } catch (e) {
      debugPrint('finalizeJourneyTask_fallback: $e');
      // Why: offline must not promote Verified in Firestore — keep submitted
      // locally with clear feedback; cloud finalize on next online submit.
      if (selfAttested) {
        return {
          'status': 'submitted',
          'feedback':
              'Self-attest needs a connection. Stay online and try again.',
          'proofTier': 'self_attested',
        };
      }
      if (task.def.kind == JourneyTaskKind.learn) {
        // Learn ack is low-stakes; allow local verified only when Function fails
        // — rules block the write, so persist as submitted and mark local.
        return {
          'status': 'verified',
          'feedback':
              'Briefing acknowledged locally. Cloud sync will confirm shortly.',
          'proofTier': 'tier0',
        };
      }
      final thin = task.submissionText.trim().length < 12 &&
          task.attachedFileUrl.isEmpty &&
          task.def.kind != JourneyTaskKind.calculator;
      if (thin) {
        return {
          'status': 'needs_revision',
          'feedback':
              'Add more detail or an attachment, then submit again for verification.',
          'proofTier': 'tier1',
          'revision': {'severity': 'cosmetic', 'reason': 'thin'},
        };
      }
      return {
        'status': 'submitted',
        'feedback':
            'Submission saved. Cloud verification unavailable — submit again when online.',
        'proofTier': 'tier1',
      };
    }
  }

  Future<void> _maybeAwardLifetimeMedals(
    SessionState session,
    JourneyProgress progress,
  ) async {
    final now = DateTime.now();
    var changed = false;
    final arrived = progress.arrivedAt;
    if (arrived != null &&
        now.difference(arrived).inDays >= 90 &&
        !progress.badges.contains('First 90 Days')) {
      _awardBadge(progress, 'First 90 Days');
      if (!progress.lifetimeMedalMoments.contains('First 90 Days')) {
        progress.lifetimeMedalMoments.add('First 90 Days');
      }
      changed = true;
      unawaited(
        recordBetweenStagesEvent(
          session,
          eventType: 'lifetime_medal',
          status: 'First 90 Days',
        ),
      );
    }
    // Why: 1 Year clocks from first Journey activity (earliest completedAt).
    DateTime? earliest;
    for (final t in progress.tasks) {
      final at = t.completedAt;
      if (at == null) continue;
      if (earliest == null || at.isBefore(earliest)) earliest = at;
    }
    if (earliest != null &&
        now.difference(earliest).inDays >= 365 &&
        !progress.badges.contains('1 Year on Journey')) {
      _awardBadge(progress, '1 Year on Journey');
      if (!progress.lifetimeMedalMoments.contains('1 Year on Journey')) {
        progress.lifetimeMedalMoments.add('1 Year on Journey');
      }
      changed = true;
      unawaited(
        recordBetweenStagesEvent(
          session,
          eventType: 'lifetime_medal',
          status: '1 Year on Journey',
        ),
      );
    }
    if (!changed) return;
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
    await syncHonourBadgesToProfile(session, progress);
  }

  /// Persist Overview vs Guided path preference on the journey parent doc.
  Future<void> setExperienceMode(
    SessionState session,
    JourneyExperienceMode mode,
  ) async {
    final progress = session.journey ?? await ensureSeeded(session);
    if (progress.experienceMode == mode) return;
    progress.experienceMode = mode;
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
  }

  /// JRN-002: mark one-time Chapters bootstrap complete (never unset).
  Future<void> setChaptersBootstrapped(SessionState session) async {
    final progress = session.journey ?? await ensureSeeded(session);
    if (progress.chaptersBootstrapped) return;
    progress.chaptersBootstrapped = true;
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
  }

  /// JRN-002: persist task-anchored Chapters cursor.
  Future<void> setChaptersCursor(
    SessionState session, {
    required String stageId,
    String? lastCompletedTaskId,
  }) async {
    final progress = session.journey ?? await ensureSeeded(session);
    progress.chaptersCursor = {
      'stageId': stageId,
      if (lastCompletedTaskId != null) 'lastCompletedTaskId': lastCompletedTaskId,
    };
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
  }

  /// Chapters funnel events → existing `recordJourneyFunnelEvent` pipe.
  Future<void> recordChapterFunnelEvent(
    SessionState session, {
    required String eventType,
    String? status,
    String? taskId,
  }) async {
    final progress = session.journey;
    if (progress == null) return;
    if (_auth.currentUser == null) return;
    try {
      final callable = _functions.httpsCallable(
        'recordJourneyFunnelEvent',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 20)),
      );
      await callable.call(<String, dynamic>{
        'eventType': eventType,
        'stageId': progress.activeStageId,
        'pathway': session.pathway?.name,
        'corridor': session.corridor.name,
        if (status != null) 'status': status,
        if (taskId != null) 'taskId': taskId,
      });
    } catch (e) {
      debugPrint('chapter_funnel_event_skip: $e');
    }
  }

  /// Member dismissed the Journey impact banner.
  Future<void> dismissImpactAdvisory(SessionState session) async {
    final progress = session.journey;
    if (progress == null) return;
    progress.clearImpactAdvisory();
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
  }

  /// When a previously verified step is re-finished with a meaningful change,
  /// mark later overlapping / edged verified steps for revision and store advice.
  Future<JourneyImpactPlan?> _cascadeAfterUpstreamRevisit({
    required SessionState session,
    required JourneyProgress progress,
    required JourneyTaskState task,
    required JourneyTaskStatus priorStatus,
    required String priorSubmission,
  }) async {
    if (priorStatus != JourneyTaskStatus.verified) return null;

    final isLearn = task.def.kind == JourneyTaskKind.learn;
    final textChanged =
        submissionMeaningfullyChanged(priorSubmission, task.submissionText);
    // Learn re-finish has no draft text — still run edges/fields. Submit only
    // when the answer text actually changed.
    if (!isLearn && !textChanged) return null;

    final plan = planUpstreamImpact(
      sourceTaskId: task.id,
      progress: progress,
      forceSourceFields: true,
    );
    if (plan.isEmpty) return null;

    applyUpstreamImpactPlan(progress, plan);
    for (final id in plan.affectedTaskIds) {
      JourneyTaskState? affected;
      for (final t in progress.tasks) {
        if (t.id == id) {
          affected = t;
          break;
        }
      }
      if (affected != null) {
        await _saveTask(session, progress, affected);
      }
    }
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
    return plan;
  }

  Future<void> _clearImpactIdIfResolved(
    SessionState session,
    JourneyProgress progress,
    JourneyTaskState task,
  ) async {
    if (task.status != JourneyTaskStatus.verified) return;
    if (!progress.lastImpactTaskIds.contains(task.id)) return;
    progress.lastImpactTaskIds.remove(task.id);
    if (progress.lastImpactTaskIds.isEmpty) {
      progress.clearImpactAdvisory();
    } else {
      // Refresh summary titles for remaining ids.
      final titles = <String>[];
      for (final id in progress.lastImpactTaskIds) {
        for (final t in progress.tasks) {
          if (t.id == id) {
            titles.add(t.def.title);
            break;
          }
        }
      }
      progress.lastImpactAdvisory =
          'Please revisit ${titles.length} step${titles.length == 1 ? '' : 's'} '
          'so they match your latest answers: ${titles.join('; ')}.';
      progress.lastImpactCompanionAdvisory =
          'Member still needs to revisit, in order:\n'
          '${[
            for (var i = 0; i < progress.lastImpactTaskIds.length; i++)
              '${i + 1}. ${titles[i]} (Journey → ${progress.lastImpactTaskIds[i]})',
          ].join('\n')}';
    }
    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
  }

  /// Best-effort Workspace rebuild after Journey status changes (never blocks UI).
  Future<void> _syncWorkspaceQuietly(SessionState session) async {
    try {
      final ws = WorkspaceService();
      await ws.rebuildCalendar();
      await ws.ensureMonthAndMirrorJourney(session);
    } catch (e) {
      debugPrint('workspace_sync_after_journey: $e');
      try {
        await WorkspaceService().ensureMonthAndMirrorJourney(session);
      } catch (e2) {
        debugPrint('workspace_mirror_after_journey: $e2');
      }
    }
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
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid != null) {
      await _tasksRef(uid).doc(task.id).set({
        'submissionText': task.submissionText,
        'status': journeyTaskStatusFirestore(JourneyTaskStatus.submitted),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    final finalized = await _finalizeTaskRemote(
      session: session,
      task: task,
      selfAttested: false,
    );
    _applyFinalizeToTask(task, finalized);
    _refreshStageProgressLocal(progress);
    await _persistJourneyMeta(session, progress);
    if (task.status == JourneyTaskStatus.verified) {
      _awardBadge(progress, task.def.badgeOnVerify);
      if (uid != null) {
        await _closeActMilestoneForVerifiedTask(uid, task.id);
      }
      await _maybeResolveSkippedStage(session, progress, task.def.stageId);
      unawaited(_harvestInsight(session, task, backfill: true));
    }
    session.applyJourneyProgress(progress);
    unawaited(_syncWorkspaceQuietly(session));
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
    await syncHonourBadgesToProfile(session, progress);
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

  /// Why: Stage 3 ends with confirm-arrived (GB or NG) — stamp arrival there so
  /// Stage 4 unlocks from curriculum completion, not a separate Overview CTA.
  void _stampArrivedIfConfirmTask(
    JourneyProgress progress,
    JourneyTaskState task,
  ) {
    if (task.id != 's3-confirm-arrived' &&
        task.id != 's3-ng-dest-confirm-arrived') {
      return;
    }
    progress.arrivedAt ??= DateTime.now();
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
    task.aiAuditFeedback = 'Advisor checkpoint recorded. Continue with your Plan booking or advisor session.';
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

  /// Invite someone onto the platform to view this journey's live dossier.
  Future<DossierShare> inviteDossierViewer({
    required SessionState session,
    required String email,
    required DossierShareRole role,
  }) async {
    final normalized = normalizeInviteEmail(email);
    if (normalized.isEmpty || !normalized.contains('@')) {
      throw StateError('invalid_email');
    }
    final ownerUid = session.profile.uid ?? _auth.currentUser?.uid ?? 'local';
    final ownerEmail = normalizeInviteEmail(session.profile.email);
    if (ownerEmail.isNotEmpty && ownerEmail == normalized) {
      throw StateError('cannot_invite_self');
    }

    final existing = await listOutgoingShares(session);
    final prior = existing.where((s) => s.inviteeEmail == normalized).toList();
    if (prior.isNotEmpty) return prior.first;

    final share = DossierShare(
      id: _uuid.v4(),
      ownerUid: ownerUid,
      inviteeEmail: normalized,
      role: role,
      token: _uuid.v4(),
      status: 'pending',
      createdAt: DateTime.now().toUtc(),
      ownerLabel: session.profile.fullLegalName.isNotEmpty
          ? session.profile.fullLegalName
          : (ownerEmail.isNotEmpty ? ownerEmail : 'gudgide member'),
    );

    if (ownerUid == 'local' || _auth.currentUser == null) {
      _localShares.add(share);
      return share;
    }

    final payload = {
      ...share.toFirestore(),
      'createdAt': FieldValue.serverTimestamp(),
    };
    final batch = _db.batch();
    batch.set(_sharesRef(ownerUid).doc(share.id), payload);
    batch.set(_inviteRef(share.id), payload);
    batch.set(_inviteIndexRef(ownerUid, normalized), {
      ...payload,
      'shareId': share.id,
    });
    await batch.commit();
    return share;
  }

  Future<List<DossierShare>> listOutgoingShares(SessionState session) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) {
      return _localShares
          .where((s) => s.ownerUid == 'local' || s.ownerUid.isEmpty)
          .toList();
    }
    try {
      final snap = await _sharesRef(uid).get();
      return snap.docs
          .map((d) => DossierShare.fromFirestore(d.id, d.data()))
          .toList()
        ..sort((a, b) {
          final at = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          final bt = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
          return bt.compareTo(at);
        });
    } catch (e) {
      debugPrint('listOutgoingShares failed: $e');
      return _localShares.where((s) => s.ownerUid == uid).toList();
    }
  }

  Future<List<DossierShare>> listIncomingShares(SessionState session) async {
    final email = normalizeInviteEmail(
      session.profile.email.isNotEmpty
          ? session.profile.email
          : (_auth.currentUser?.email ?? ''),
    );
    if (email.isEmpty) {
      return _localShares.where((s) => s.inviteeEmail.isNotEmpty).toList();
    }
    try {
      final snap = await _db
          .collection('dossierInviteIndex')
          .where('inviteeEmail', isEqualTo: email)
          .get();
      return snap.docs.map((d) {
        final data = d.data();
        final shareId = '${data['shareId'] ?? d.id}';
        return DossierShare.fromFirestore(shareId, data);
      }).toList();
    } catch (e) {
      debugPrint('listIncomingShares failed: $e');
      return _localShares.where((s) => s.inviteeEmail == email).toList();
    }
  }

  Future<void> revokeDossierShare({
    required SessionState session,
    required DossierShare share,
  }) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null || uid == 'local') {
      _localShares.removeWhere((s) => s.id == share.id);
      return;
    }
    final batch = _db.batch();
    batch.delete(_sharesRef(uid).doc(share.id));
    batch.delete(_inviteRef(share.id));
    batch.delete(_inviteIndexRef(uid, share.inviteeEmail));
    await batch.commit();
    _localShares.removeWhere((s) => s.id == share.id);
  }

  Future<DossierShare?> resolveDossierShare(String shareId) async {
    final local = _localShares.where((s) => s.id == shareId).toList();
    if (local.isNotEmpty) return local.first;
    try {
      final snap = await _inviteRef(shareId).get();
      if (!snap.exists) return null;
      return DossierShare.fromFirestore(snap.id, snap.data()!);
    } catch (e) {
      debugPrint('resolveDossierShare failed: $e');
      return null;
    }
  }

  /// Read-only Journey progress for an invited viewer (does not mutate session).
  Future<JourneyProgress> loadSharedProgress(String ownerUid) async {
    if (ownerUid == 'local') {
      throw StateError('shared_dossier_unavailable_offline');
    }
    final snap = await _journeyRef(ownerUid).get();
    if (!snap.exists) {
      throw StateError('journey_not_found');
    }
    final data = snap.data()!;
    final pathway = _pathwayFrom('${data['pathway']}');
    final corridor = '${data['corridor']}' == Corridor.uk.name
        ? Corridor.uk
        : Corridor.nigeria;
    final scratch = SessionState()
      ..pathway = pathway
      ..corridor = corridor
      ..readinessStage = data['readinessStage'] as String?
      ..journeyEntryStageId = data['entryStageId'] as String?;
    return _loadProgress(ownerUid, scratch, data);
  }

  MigrationPathway? _pathwayFrom(String raw) {
    for (final v in MigrationPathway.values) {
      if (v.name == raw) return v;
    }
    return null;
  }

  JourneyProgress _buildFromCatalog(SessionState session) {
    final defs = JourneyCatalog.tasksFor(
      pathway: session.pathway,
      corridor: session.corridor,
      destinationCountry: session.destinationCountry,
    );
    final isPlus = isPlusMember(session.profile, roles: session.roles);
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
    // Why: Stages 6–7 are education-only — stay locked until Stage 5 completes
    // (or user pinned into them later). Not product Coming soon anymore.

    if (entryNum >= 4) {
      progress.arrivedAt = DateTime.now();
    }

    for (final def in defs) {
      final stageStatus = progress.statusFor(def.stageId);
      final initial =
          journeyTaskOpenForPlan(
            stageStatus: stageStatus,
            stageId: def.stageId,
            isPlus: isPlus,
          )
          ? JourneyTaskStatus.available
          : JourneyTaskStatus.locked;
      progress.tasks.add(
        JourneyTaskState(id: def.id, def: def, status: initial),
      );
    }
    return progress;
  }

  Future<void> _writeSeed(
    String uid,
    SessionState session,
    JourneyProgress progress,
  ) async {
    final batch = _db.batch();
    // Why: _journeyDocMap may emit FieldValue.delete() for arrivedAt; that
    // sentinel is only legal on update/merge set — plain set aborts on iOS.
    batch.set(
      _journeyRef(uid),
      _journeyDocMap(session, progress),
      SetOptions(merge: true),
    );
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
      'destinationCountry':
          effectiveDestinationCountry(session.destinationCountry),
      'readinessStage': session.readinessStage ?? progress.readinessStage,
      'activeStageId': progress.activeStageId,
      'stageStatus': {
        for (final e in progress.stageStatus.entries)
          e.key: journeyStageStatusFirestore(e.value),
      },
      'selectedTracks': progress.selectedTracks,
      'targetRelocationLabel': progress.targetRelocationLabel,
      if (progress.targetArrivalAt != null)
        'targetArrivalAt': Timestamp.fromDate(progress.targetArrivalAt!),
      'badges': progress.badges,
      'shareStageWinInChat': progress.shareStageWinInChat,
      'sharedStageWinIds': progress.sharedStageWinIds,
      'entryStageId': progress.entryStageId ?? session.journeyEntryStageId,
      if (progress.lastRerouteSummary != null &&
          progress.lastRerouteSummary!.trim().isNotEmpty)
        'lastRerouteSummary': progress.lastRerouteSummary,
      // Why: merge must clear stale impact banners when the member dismisses
      // or finishes every listed step.
      'lastImpactAdvisory':
          (progress.lastImpactAdvisory ?? '').trim().isNotEmpty
              ? progress.lastImpactAdvisory
              : FieldValue.delete(),
      'lastImpactCompanionAdvisory':
          (progress.lastImpactCompanionAdvisory ?? '').trim().isNotEmpty
              ? progress.lastImpactCompanionAdvisory
              : FieldValue.delete(),
      'lastImpactTaskIds': progress.lastImpactTaskIds,
      'stageProgress': stageProgressToFirestore(
        progress.stageProgress.isEmpty
            ? computeStageProgressMap(progress)
            : progress.stageProgress,
      ),
      if (progress.lifetimeMedalMoments.isNotEmpty)
        'lifetimeMedalMoments': progress.lifetimeMedalMoments,
      'experienceMode':
          journeyExperienceModeFirestore(progress.experienceMode),
      'chaptersBootstrapped': progress.chaptersBootstrapped,
      if (progress.chaptersCursor != null)
        'chaptersCursor': progress.chaptersCursor
      else
        'chaptersCursor': FieldValue.delete(),
      // Why: merge must clear stale arrivedAt when repair nulls it (leftover pin).
      'arrivedAt': progress.arrivedAt != null
          ? Timestamp.fromDate(progress.arrivedAt!)
          : FieldValue.delete(),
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
    progress.activeStageId =
        '${data['activeStageId'] ?? progress.activeStageId}';
    progress.targetRelocationLabel = data['targetRelocationLabel'] as String?;
    progress.targetArrivalAt = _parseTime(data['targetArrivalAt']);
    progress.shareStageWinInChat = data['shareStageWinInChat'] == true;
    progress.arrivedAt = _parseTime(data['arrivedAt']);
    final rerouteSummary = '${data['lastRerouteSummary'] ?? ''}'.trim();
    if (rerouteSummary.isNotEmpty) {
      progress.lastRerouteSummary = rerouteSummary;
    }
    final impactAdvisory = '${data['lastImpactAdvisory'] ?? ''}'.trim();
    if (impactAdvisory.isNotEmpty) {
      progress.lastImpactAdvisory = impactAdvisory;
    }
    final impactCompanion =
        '${data['lastImpactCompanionAdvisory'] ?? ''}'.trim();
    if (impactCompanion.isNotEmpty) {
      progress.lastImpactCompanionAdvisory = impactCompanion;
    }
    if (data['lastImpactTaskIds'] is List) {
      progress.lastImpactTaskIds
        ..clear()
        ..addAll((data['lastImpactTaskIds'] as List).map((e) => '$e'));
    }
    if (data['badges'] is List) {
      progress.badges
        ..clear()
        ..addAll((data['badges'] as List).map((e) => '$e'));
    }
    if (data['sharedStageWinIds'] is List) {
      progress.sharedStageWinIds
        ..clear()
        ..addAll((data['sharedStageWinIds'] as List).map((e) => '$e'));
    }
    if (data['selectedTracks'] is Map) {
      progress.selectedTracks
        ..clear()
        ..addAll(
          (data['selectedTracks'] as Map).map((k, v) => MapEntry('$k', '$v')),
        );
    }
    if (data['stageStatus'] is Map) {
      for (final e in (data['stageStatus'] as Map).entries) {
        progress.stageStatus['${e.key}'] = parseStageStatus('${e.value}');
      }
    }

    if (data['stageProgress'] is Map) {
      progress.stageProgress
        ..clear()
        ..addAll({
          for (final e in (data['stageProgress'] as Map).entries)
            '${e.key}': StageProgressSnapshot.fromFirestore(
              e.value is Map
                  ? Map<String, dynamic>.from(e.value as Map)
                  : null,
            ),
        });
    }
    if (data['lifetimeMedalMoments'] is List) {
      progress.lifetimeMedalMoments
        ..clear()
        ..addAll(
          (data['lifetimeMedalMoments'] as List).map((e) => '$e'),
        );
    }
    progress.experienceMode =
        parseJourneyExperienceMode('${data['experienceMode'] ?? ''}');
    progress.chaptersBootstrapped = data['chaptersBootstrapped'] == true;
    if (data['chaptersCursor'] is Map) {
      progress.chaptersCursor =
          Map<String, dynamic>.from(data['chaptersCursor'] as Map);
    } else {
      progress.chaptersCursor = null;
    }

    // Rebuild task list with track filters after loading tracks.
    final defs = JourneyCatalog.tasksFor(
      pathway: session.pathway,
      corridor: session.corridor,
      destinationCountry: session.destinationCountry,
      selectedTracks: progress.selectedTracks,
    );
    final isPlus = isPlusMember(session.profile, roles: session.roles);
    progress.tasks
      ..clear()
      ..addAll(
        defs.map((d) {
          final open = journeyTaskOpenForPlan(
            stageStatus: progress.statusFor(d.stageId),
            stageId: d.stageId,
            isPlus: isPlus,
          );
          return JourneyTaskState(
            id: d.id,
            def: d,
            status: open
                ? JourneyTaskStatus.available
                : JourneyTaskStatus.locked,
          );
        }),
      );

    final taskSnaps = await _tasksRef(uid).get();
    final byId = {for (final d in taskSnaps.docs) d.id: d.data()};
    for (final task in progress.tasks) {
      final raw = byId[task.id];
      if (raw == null) continue;
      final hydrated = JourneyTaskState.fromFirestore(raw, task.def);
      task.status = hydrated.status;
      task.submissionText = hydrated.submissionText;
      task.attachedFileUrl = hydrated.attachedFileUrl;
      final rawAudit = hydrated.aiAuditFeedback;
      final scrubbedAudit = scrubJourneyAiAuditFeedback(rawAudit);
      task.aiAuditFeedback = scrubbedAudit;
      task.completedAt = hydrated.completedAt;
      task.proofTier = hydrated.proofTier;
      task.revisionSeverity = hydrated.revisionSeverity;
      task.revisionReason = hydrated.revisionReason;
      task.externalConfirmationRef = hydrated.externalConfirmationRef;
      task.companionHostStarted = hydrated.companionHostStarted;
      task.companionHistory
        ..clear()
        ..addAll(hydrated.companionHistory);
      // Why: persist cleared Path A verify boilerplate so sheets stay clean.
      if (scrubbedAudit != rawAudit.trim()) {
        unawaited(
          _tasksRef(uid).doc(task.id).set(
            {'aiAuditFeedback': scrubbedAudit},
            SetOptions(merge: true),
          ),
        );
      }
      // Why: older seeds locked skipped stages; reopen for veteran backfill.
      final shouldBeOpen = journeyTaskOpenForPlan(
        stageStatus: progress.statusFor(task.def.stageId),
        stageId: task.def.stageId,
        isPlus: isPlus,
      );
      if (shouldBeOpen && task.status == JourneyTaskStatus.locked) {
        task.status = JourneyTaskStatus.available;
      }
    }

    // Why: Phase 1 split retired s3-landing-plan / s3-citizen-landing-plan —
    // promote verified legacy rows onto flights + cash so members are not stranded.
    if (_legacyLandingPlanVerified(byId)) {
      for (final id in const ['s3-flights-book', 's3-landing-cash']) {
        JourneyTaskState? task;
        for (final t in progress.tasks) {
          if (t.id == id) {
            task = t;
            break;
          }
        }
        if (task == null || task.status == JourneyTaskStatus.verified) {
          continue;
        }
        task.status = JourneyTaskStatus.verified;
        task.completedAt ??= DateTime.now();
        if (task.aiAuditFeedback.isEmpty) {
          task.aiAuditFeedback = 'Promoted from legacy landing-plan step.';
        }
        await _tasksRef(uid).doc(id).set({
          'status': journeyTaskStatusFirestore(JourneyTaskStatus.verified),
          'completedAt': Timestamp.fromDate(task.completedAt!),
          'aiAuditFeedback': task.aiAuditFeedback,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    }

    // Why: new catalogue tasks must land in Firestore + reopen Completed stages
    // before UI paints — otherwise members only see in-memory gaps.
    await _mergeMissingTrackTasks(
      session,
      progress,
      persistMeta: false,
    );

    // Why: demote fake Completed pills (and clear stale arrivedAt) before UI paints.
    final wasLocked = {
      for (final task in progress.tasks)
        if (task.status == JourneyTaskStatus.locked) task.id,
    };
    if (repairJourneyStageStatuses(progress, isPlus: isPlus)) {
      await _journeyRef(uid).set({
        'stageStatus': {
          for (final e in progress.stageStatus.entries)
            e.key: journeyStageStatusFirestore(e.value),
        },
        'activeStageId': progress.activeStageId,
        'arrivedAt': progress.arrivedAt != null
            ? Timestamp.fromDate(progress.arrivedAt!)
            : FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      final batch = _db.batch();
      var writes = 0;
      for (final task in progress.tasks) {
        if (!wasLocked.contains(task.id)) continue;
        if (task.status != JourneyTaskStatus.available) continue;
        batch.set(_tasksRef(uid).doc(task.id), {
          'status': journeyTaskStatusFirestore(task.status),
        }, SetOptions(merge: true));
        writes++;
      }
      if (writes > 0) await batch.commit();
    }

    // Why: verified TB/VAC (etc.) must not stay provisional — companion bridges
    // reopen book-TB reminders on later Stage 3 steps otherwise.
    await _repairClosedActMilestonesForVerifiedTasks(uid, progress);
    await _scrubLegacyLandingPlanCalendar(uid);

    return progress;
  }

  Future<void> _mergeMissingTrackTasks(
    SessionState session,
    JourneyProgress progress, {
    bool persistMeta = true,
  }) async {
    final defs = JourneyCatalog.tasksFor(
      pathway: session.pathway,
      corridor: session.corridor,
      destinationCountry: session.destinationCountry,
      selectedTracks: progress.selectedTracks,
    );
    final existing = {for (final t in progress.tasks) t.id};
    for (final def in defs) {
      if (existing.contains(def.id)) continue;
      final open = journeyTaskOpenForPlan(
        stageStatus: progress.statusFor(def.stageId),
        stageId: def.stageId,
        isPlus: isPlusMember(session.profile, roles: session.roles),
      );
      progress.tasks.add(
        JourneyTaskState(
          id: def.id,
          def: def,
          status: open ? JourneyTaskStatus.available : JourneyTaskStatus.locked,
        ),
      );
    }
    if (persistMeta) {
      await _persistJourneyMeta(session, progress);
    }
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    final batch = _db.batch();
    var writes = 0;
    for (final task in progress.tasks) {
      if (!existing.contains(task.id)) {
        batch.set(_tasksRef(uid).doc(task.id), {
          ...task.toFirestore(),
          'status': journeyTaskStatusFirestore(task.status),
        });
        writes++;
      }
    }
    if (writes > 0) await batch.commit();
  }

  Future<void> _saveTask(
    SessionState session,
    JourneyProgress progress,
    JourneyTaskState task,
  ) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid != null) {
      // Why: never promote verified/self_attested from the client — rules deny.
      final payload = {
        ...task.toFirestore(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (task.status == JourneyTaskStatus.verified ||
          task.status == JourneyTaskStatus.selfAttested) {
        payload.remove('status');
      } else {
        payload['status'] = journeyTaskStatusFirestore(task.status);
      }
      await _tasksRef(uid).doc(task.id).set(
            payload,
            SetOptions(merge: true),
          );
      _refreshStageProgressLocal(progress);
      await _persistJourneyMeta(session, progress);
    }
    session.applyJourneyProgress(progress);
  }

  /// Persist unfinished Your answer / Notes without submitting the task.
  ///
  /// Why: members lose mid-edit form text when they close the sheet or leave
  /// the app; companion collaboration already treats this as shared draft
  /// state, so it must survive process death until they clear or submit.
  Future<void> saveSubmissionDraft({
    required SessionState session,
    required JourneyTaskState task,
    required String submissionText,
  }) async {
    task.submissionText = submissionText;
    final progress = session.journey;
    if (progress != null) {
      session.applyJourneyProgress(progress);
    }

    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _tasksRef(uid).doc(task.id).set({
      'submissionText': submissionText,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Persist the per-task Journey companion thread (capped).
  Future<void> saveCompanionHistory({
    required SessionState session,
    required JourneyTaskState task,
    required List<Map<String, String>> history,
  }) async {
    final turns = <JourneyCompanionTurn>[];
    for (final row in history) {
      final turn = JourneyCompanionTurn.fromHistoryMap(row);
      final role = turn.role.trim();
      final text = turn.text.trim();
      if (text.isEmpty) continue;
      if (role != 'user' && role != 'model') continue;
      turns.add(
        JourneyCompanionTurn(
          role: role,
          text: text,
          at: DateTime.now().toUtc(),
          citations: turn.citations,
        ),
      );
    }
    if (turns.length > kJourneyCompanionHistoryMaxTurns) {
      turns.removeRange(0, turns.length - kJourneyCompanionHistoryMaxTurns);
    }
    task.companionHistory
      ..clear()
      ..addAll(turns);

    final progress = session.journey;
    if (progress != null) {
      session.applyJourneyProgress(progress);
    }

    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _tasksRef(uid).doc(task.id).set({
      'companionHistory': [
        for (final turn in task.companionHistory) turn.toFirestore(),
      ],
      'companionHostStarted': task.companionHostStarted,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _persistJourneyMeta(
    SessionState session,
    JourneyProgress progress,
  ) async {
    final uid = session.profile.uid ?? _auth.currentUser?.uid;
    if (uid == null) return;
    await _journeyRef(uid)
        .set(_journeyDocMap(session, progress), SetOptions(merge: true));
  }

  Future<void> _maybeCompleteStage(
    SessionState session,
    JourneyProgress progress,
    String stageId,
  ) async {
    final stage = JourneyCatalog.stageById(stageId);
    if (stage.comingSoon) return;
    // Why: re-finishing a briefing (companion reopen) must not demote the next
    // stage back to active or repost the community stage win.
    if (progress.statusFor(stageId) == JourneyStageUiStatus.completed) return;

    final tasks = progress.tasksForStage(stageId);
    if (tasks.isEmpty) return;
    final allDone = tasks.every(
      (t) =>
          t.status == JourneyTaskStatus.verified ||
          t.status == JourneyTaskStatus.selfAttested,
    );
    if (!allDone) return;

    progress.stageStatus[stageId] = JourneyStageUiStatus.completed;
    // Why: self-attest must not move Axis A stage medals (JRN-001).
    final anySelf = tasks.any(
      (t) =>
          t.status == JourneyTaskStatus.selfAttested ||
          t.proofTier == JourneyProofTier.selfAttested,
    );
    if (!anySelf) {
      final badge = 'Stage ${stage.number} complete';
      _awardBadge(progress, badge);
    }

    // Unlock next non-coming-soon stage. Stage 3 ends with confirm-arrived
    // (stamps arrivedAt); Stage 4 opens when Stage 3 is fully verified.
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
      } else {
        progress.stageStatus[next.id] = JourneyStageUiStatus.active;
        progress.activeStageId = next.id;
        // Why: a Free member's Stage 2 tasks stay locked; the rules reject any
        // other status for them, so unlocking here would break stage completion.
        final isPlus = isPlusMember(session.profile, roles: session.roles);
        for (final t in progress.tasksForStage(next.id)) {
          final unlocked = journeyStageUnlockedFor(
            stageId: next.id,
            isPlus: isPlus,
          );
          if (t.status == JourneyTaskStatus.locked && unlocked) {
            t.status = JourneyTaskStatus.available;
          }
        }
      }
    }

    await _persistJourneyMeta(session, progress);
    session.applyJourneyProgress(progress);
    await syncHonourBadgesToProfile(session, progress);

    if (progress.shareStageWinInChat) {
      await shareStageWinToLounge(session, stage);
    }
  }

  /// Posts a stage-complete milestone root to the matching Journey room
  /// (best-effort).
  ///
  /// Why: stage wins belong with peers in that phase (Launchpad / Arrival /
  /// Wealth). Free members fall back to Private AI because community rooms
  /// are Plus to open/post. Successful posts are recorded in
  /// [JourneyProgress.sharedStageWinIds].
  Future<StageWinShareResult> shareStageWinToLounge(
    SessionState session,
    JourneyStageDef stage,
  ) async {
    if (!session.canJoinCommunityChat) {
      return StageWinShareResult.notPosted;
    }
    final progress = session.journey;
    if (progress == null || !progress.journeyCredibilityReady) {
      return StageWinShareResult.notPosted;
    }
    if (progress.wasStageWinShared(stage.id)) {
      return StageWinShareResult(posted: true);
    }

    var roomId = stageWinRoomIdFor(
      corridor: session.corridor,
      stageNumber: stage.number,
      isPlus: isPlusMember(session.profile, roles: session.roles),
    );
    if (roomId == kPrivateAiChatId) {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) {
        return StageWinShareResult.notPosted;
      }
      roomId = privateAiRoomIdFor(uid);
    }
    final text =
        'Milestone: completed Journey stage ${stage.number} — ${stage.title}. '
        'Badge of honour unlocked.';
    try {
      final message = await _communityChat.sendMessage(
        roomId: roomId,
        text: text,
        session: session,
        messageKind: kMessageKindMilestone,
        contentId: stage.id,
      );
      if (!progress.sharedStageWinIds.contains(stage.id)) {
        progress.sharedStageWinIds.add(stage.id);
      }
      await _persistJourneyMeta(session, progress);
      session.applyJourneyProgress(progress);
      return StageWinShareResult(
        posted: true,
        roomId: roomId,
        messageId: message.id,
      );
    } catch (e, st) {
      // Why: stage complete already succeeded; share is best-effort so a
      // chat write failure must not roll back the medal.
      debugPrint('stage win share failed room=$roomId: $e\n$st');
      return StageWinShareResult.notPosted;
    }
  }

  void _awardBadge(JourneyProgress progress, String? badge) {
    if (badge == null || badge.isEmpty) return;
    if (!progress.badges.contains(badge)) progress.badges.add(badge);
  }

  /// Publishes shelf medals to `users/{uid}.pinnedBadgeIds` (Badges of honour).
  ///
  /// Why: member cards read the public profile projection; without this sync
  /// visitors only saw manually pinned chips. Field name kept for compatibility.
  Future<void> syncHonourBadgesToProfile(
    SessionState session,
    JourneyProgress progress,
  ) async {
    final next = honourBadgeIds(
      journeyBadges: progress.badges,
      reputationBadgeIds: session.profile.reputationBadgeIds,
    );
    final prev = session.profile.pinnedBadgeIds;
    if (prev.length == next.length) {
      var same = true;
      for (var i = 0; i < next.length; i++) {
        if (prev[i] != next[i]) {
          same = false;
          break;
        }
      }
      if (same) return;
    }
    session.patchProfile((cur) => cur.copyWith(pinnedBadgeIds: next));
    try {
      await AuthService().persistPinnedBadgeIds(session);
    } catch (e) {
      debugPrint('honour_badges_sync_failed: $e');
    }
  }

  /// True when a retired combined landing-plan Firestore task was verified.
  bool _legacyLandingPlanVerified(Map<String, Map<String, dynamic>> byId) {
    for (final id in const ['s3-landing-plan', 's3-citizen-landing-plan']) {
      final raw = byId[id];
      if (raw == null) continue;
      if (_parseStatus(raw['status'] as String?) == JourneyTaskStatus.verified) {
        return true;
      }
    }
    return false;
  }

  JourneyTaskStatus _parseStatus(String? raw) {
    if (raw == 'needs_revision') return JourneyTaskStatus.needsRevision;
    if (raw == 'self_attested') return JourneyTaskStatus.selfAttested;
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

/// Highest-number completed stage whose win is not yet in [sharedStageWinIds].
///
/// Why: turning share on after a finish must celebrate that win without
/// re-posting every historical stage.
JourneyStageDef? latestUnsharedCompletedStage(JourneyProgress progress) {
  JourneyStageDef? best;
  for (final stage in JourneyCatalog.stages) {
    if (progress.statusFor(stage.id) != JourneyStageUiStatus.completed) {
      continue;
    }
    if (progress.wasStageWinShared(stage.id)) continue;
    if (best == null || stage.number > best.number) best = stage;
  }
  return best;
}
