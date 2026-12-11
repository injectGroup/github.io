import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/features/journey/journey_proof.dart';
import 'package:gudgide/features/journey/journey_stage_progress.dart';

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

  /// Stage/task self-report without proof (no Axis A medal weight).
  selfAttested,
}

enum JourneyStageUiStatus {
  locked,
  active,
  completed,
  comingSoon,

  /// User jumped ahead; prior stages need optional backfill for credibility.
  skippedUnverified,
}

/// Journey tab experience preference (Overview list vs Guided path).
enum JourneyExperienceMode {
  overview,
  guided,
}

JourneyExperienceMode parseJourneyExperienceMode(String? raw) {
  switch ((raw ?? '').trim().toLowerCase()) {
    case 'guided':
      return JourneyExperienceMode.guided;
    default:
      return JourneyExperienceMode.overview;
  }
}

String journeyExperienceModeFirestore(JourneyExperienceMode m) => m.name;

/// Read-only role for someone invited to view a live Relocation dossier.
enum DossierShareRole { advisor, family, partner }

extension DossierShareRoleLabel on DossierShareRole {
  String get label => switch (this) {
        DossierShareRole.advisor => 'Advisor',
        DossierShareRole.family => 'Family',
        DossierShareRole.partner => 'Partner',
      };
}

/// One on-platform invite to view a user's Relocation dossier (read-only).
class DossierShare {
  DossierShare({
    required this.id,
    required this.ownerUid,
    required this.inviteeEmail,
    required this.role,
    required this.token,
    this.status = 'pending',
    this.createdAt,
    this.ownerLabel,
  });

  final String id;
  final String ownerUid;
  final String inviteeEmail;
  final DossierShareRole role;
  final String token;
  final String status;
  final DateTime? createdAt;

  /// Optional display name of the journey owner (incoming shares).
  final String? ownerLabel;

  Map<String, dynamic> toFirestore() => {
        'ownerUid': ownerUid,
        'inviteeEmail': inviteeEmail,
        'role': role.name,
        'token': token,
        'status': status,
        if (createdAt != null) 'createdAt': createdAt!.toUtc().toIso8601String(),
        if (ownerLabel != null && ownerLabel!.isNotEmpty) 'ownerLabel': ownerLabel,
      };

  static DossierShare fromFirestore(String id, Map<String, dynamic> data) {
    return DossierShare(
      id: id,
      ownerUid: '${data['ownerUid'] ?? ''}',
      inviteeEmail: '${data['inviteeEmail'] ?? ''}'.trim().toLowerCase(),
      role: dossierShareRoleFrom('${data['role']}'),
      token: '${data['token'] ?? ''}',
      status: '${data['status'] ?? 'pending'}',
      createdAt: _parseTime(data['createdAt']),
      ownerLabel: data['ownerLabel'] as String?,
    );
  }
}

DossierShareRole dossierShareRoleFrom(String? raw) {
  for (final v in DossierShareRole.values) {
    if (v.name == raw) return v;
  }
  return DossierShareRole.advisor;
}

class JourneyStageDef {
  const JourneyStageDef({
    required this.id,
    required this.number,
    required this.title,
    required this.summary,
    this.comingSoon = false,
    this.educationOnly = false,
  });

  final String id;
  final int number;
  final String title;
  final String summary;

  /// Fully locked product surface (unused when [educationOnly] covers Stages 6–7).
  final bool comingSoon;

  /// Interactive education only — no remittance / invest / trade product.
  final bool educationOnly;
}

/// Keys stored on `users/{uid}.relocationProfile` from Journey companion turns.
///
/// Why: each task declares a subset via [JourneyTaskDef.collectFields] so the
/// companion cannot interview the same gaps on every step.
const kRelocationProfileKeys = <String>{
  'highestQualification',
  'institution',
  'course',
  'grade',
  'jobTitle',
  'yearsExperience',
  'salaryAmount',
  'salaryCurrency',
  'targetJob',
  'englishScore',
  'professionalBody',
  'fundingSource',
  'openToOtherDestinations',
  'timelineNote',
  'otherNote',
};

class JourneyTaskDef {
  const JourneyTaskDef({
    required this.id,
    required this.stageId,
    required this.title,
    required this.kind,
    this.pathwayScope = 'all',
    this.corridorScope = 'all',
    /// Default GB so the legacy UKVI catalog stays UK-bound without tagging
    /// every row; set `all` for destination-neutral steps, `NG` for Nigeria.
    this.destinationScope = 'GB',
    this.excludedPathways = const [],
    this.trackId,
    this.trackKey,
    this.setsTrackKey,
    this.setsTrackValue,
    this.learnBody,
    this.openingAsk,
    this.openingWelcome,
    this.collectFields = const [],
    this.badgeOnVerify,
  });

  final String id;
  final String stageId;
  final String title;
  final JourneyTaskKind kind;

  /// `all` or a [MigrationPathway.name].
  final String pathwayScope;

  /// `all` or a [Corridor.name] (`nigeria` / `uk`).
  ///
  /// Why: origin-country steps (NIN, certificates, visa appointment) only apply
  /// to members whose corridor is Nigeria; pathway alone cannot express that.
  final String corridorScope;

  /// `all`, `GB`, or `NG` — relocation destination filter.
  ///
  /// Null [destinationCountry] on the member is treated as GB (legacy).
  final String destinationScope;

  /// Pathway names that never see this task (e.g. visa-only shared briefs).
  final List<String> excludedPathways;

  /// When set, task only appears if `selectedTracks[trackKey] == trackId`.
  final String? trackId;
  final String? trackKey;

  /// Calculator / diagnostic may set a track on the journey doc.
  final String? setsTrackKey;
  final String? setsTrackValue;

  final String? learnBody;

  /// Local companion opening reply-trigger for this step (preferred over
  /// kind-generic fallbacks). Process question or concrete ask only — never
  /// sheet CTA copy. Null = use kind / backfill fallback in the opening script.
  final String? openingAsk;

  /// Optional first chat bubble for a fresh (non-backfill) thread. Null = the
  /// default `Welcome to <title>.` line. Must start with "Welcome to" so
  /// reopen healing in the opening script can refresh stale copy.
  final String? openingWelcome;

  /// Relocation-profile keys this task may ask or extract (subset of
  /// [kRelocationProfileKeys]). Empty = no progressive-profile interview.
  final List<String> collectFields;

  final String? badgeOnVerify;

  bool matchesPathway(MigrationPathway? pathway) {
    if (pathway != null && excludedPathways.contains(pathway.name)) {
      return false;
    }
    if (pathwayScope == 'all') return true;
    if (pathway == null) return pathwayScope == 'other';
    return pathwayScope == pathway.name;
  }

  /// A null [corridor] means "do not filter" (tests, pathway-only callers).
  bool matchesCorridor(Corridor? corridor) {
    if (corridorScope == 'all' || corridor == null) return true;
    return corridorScope == corridor.name;
  }

  /// [destinationCountry] null/empty → GB (existing members without a field).
  bool matchesDestination(String? destinationCountry) {
    if (destinationScope == 'all') return true;
    final dest = (destinationCountry ?? '').trim().toUpperCase();
    final effective = dest.length == 2 ? dest : 'GB';
    return destinationScope == effective;
  }

  bool matchesTracks(Map<String, String> selectedTracks) {
    if (trackKey == null || trackId == null) return true;
    return selectedTracks[trackKey!] == trackId;
  }
}

/// Cap stored companion turns per task (user+model). Keeps Vertex context cheap.
const int kJourneyCompanionHistoryMaxTurns = 40;

/// One turn in the per-task Journey companion thread.
class JourneyCompanionTurn {
  const JourneyCompanionTurn({
    required this.role,
    required this.text,
    this.at,
    this.citations = const [],
    this.checklist = const [],
  });

  /// `user` or `model`.
  final String role;
  final String text;
  final DateTime? at;

  /// Official sources for the Resources — step by step sheet (model turns).
  final List<Map<String, String>> citations;

  /// Tickable bring-pack / to-do labels (model turns).
  final List<String> checklist;

  Map<String, dynamic> toFirestore() => {
        'role': role,
        'text': text,
        if (at != null) 'at': at!.toUtc().toIso8601String(),
        if (citations.isNotEmpty)
          'citations': [
            for (final c in citations)
              {
                'title': c['title'] ?? 'Source',
                'url': c['url'] ?? '',
              },
          ],
        if (checklist.isNotEmpty) 'checklist': checklist,
      };

  static JourneyCompanionTurn? tryParse(dynamic raw) {
    if (raw is! Map) return null;
    final role = '${raw['role'] ?? ''}'.trim();
    final text = '${raw['text'] ?? ''}'.trim();
    if (text.isEmpty) return null;
    if (role != 'user' && role != 'model') return null;
    return JourneyCompanionTurn(
      role: role,
      text: text,
      at: _parseTime(raw['at']),
      citations: _parseTurnCitations(raw['citations']),
      checklist: _parseTurnChecklist(raw['checklist']),
    );
  }

  /// Sheet-local history row (role/text + optional JSON citations).
  Map<String, String> toHistoryMap() {
    final row = <String, String>{
      'role': role,
      'text': text,
    };
    if (citations.isNotEmpty) {
      row['citations'] = citations
          .map((c) => '${c['title'] ?? 'Source'}\t${c['url'] ?? ''}')
          .where((line) => line.split('\t').last.trim().isNotEmpty)
          .join('\n');
    }
    if (checklist.isNotEmpty) {
      row['checklist'] = checklist.join('\n');
    }
    return row;
  }

  /// Rebuild from a sheet history map (citations as title\\turl lines).
  factory JourneyCompanionTurn.fromHistoryMap(Map<String, String> row) {
    final role = (row['role'] ?? '').trim();
    final text = (row['text'] ?? '').trim();
    final cites = <Map<String, String>>[];
    final rawCites = row['citations'] ?? '';
    if (rawCites.isNotEmpty) {
      for (final line in rawCites.split('\n')) {
        final parts = line.split('\t');
        if (parts.length < 2) continue;
        final title = parts.first.trim();
        final url = parts.sublist(1).join('\t').trim();
        if (url.isEmpty) continue;
        cites.add({
          'title': title.isEmpty ? 'Source' : title,
          'url': url,
        });
      }
    }
    final checks = <String>[];
    final rawChecks = row['checklist'] ?? '';
    if (rawChecks.isNotEmpty) {
      for (final line in rawChecks.split('\n')) {
        final item = line.trim();
        if (item.isNotEmpty) checks.add(item);
      }
    }
    return JourneyCompanionTurn(
      role: role.isEmpty ? 'model' : role,
      text: text,
      citations: cites,
      checklist: checks,
    );
  }
}

List<Map<String, String>> _parseTurnCitations(dynamic raw) {
  if (raw is! List) return const [];
  final out = <Map<String, String>>[];
  for (final item in raw) {
    if (item is! Map) continue;
    final url = '${item['url'] ?? ''}'.trim();
    if (url.isEmpty) continue;
    final title = '${item['title'] ?? 'Source'}'.trim();
    out.add({
      'title': title.isEmpty ? 'Source' : title,
      'url': url,
    });
  }
  return out;
}

List<String> _parseTurnChecklist(dynamic raw) {
  if (raw is! List) return const [];
  final out = <String>[];
  for (final item in raw) {
    final s = '$item'.trim();
    if (s.isNotEmpty) out.add(s);
  }
  return out;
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
    this.companionHostStarted = false,
    this.proofTier = JourneyProofTier.tier1,
    this.revisionSeverity,
    this.revisionReason,
    this.externalConfirmationRef = '',
    List<JourneyCompanionTurn>? companionHistory,
  }) : companionHistory = companionHistory ?? [];

  final String id;
  final JourneyTaskDef def;
  JourneyTaskStatus status;
  String submissionText;
  String attachedFileUrl;
  String aiAuditFeedback;
  DateTime? completedAt;

  /// True after the companion LLM delivered this step's first hosted question.
  ///
  /// Why: avoids re-bootstrapping from punctuation heuristics on reopen.
  bool companionHostStarted;

  /// JRN-001 proof tier when verified / self-attested.
  JourneyProofTier proofTier;

  /// Set when [status] is needsRevision.
  RevisionSeverity? revisionSeverity;
  String? revisionReason;

  /// Tier 2 booking/clinic reference when provided.
  String externalConfirmationRef;

  /// Per-task companion thread (survives refresh). Cap when appending.
  List<JourneyCompanionTurn> companionHistory;

  factory JourneyTaskState.fromFirestore(
    Map<String, dynamic> data,
    JourneyTaskDef def,
  ) {
    final rev = data['revision'];
    final revMap = rev is Map ? Map<String, dynamic>.from(rev) : null;
    return JourneyTaskState(
      id: def.id,
      def: def,
      status: _parseTaskStatus(data['status'] as String?),
      submissionText: '${data['submissionText'] ?? ''}',
      attachedFileUrl: '${data['attachedFileUrl'] ?? ''}',
      aiAuditFeedback: '${data['aiAuditFeedback'] ?? ''}',
      completedAt: _parseTime(data['completedAt']),
      companionHostStarted: data['companionHostStarted'] == true,
      proofTier: parseProofTier('${data['proofTier'] ?? ''}'),
      revisionSeverity: revMap == null
          ? null
          : parseRevisionSeverity('${revMap['severity'] ?? ''}'),
      revisionReason: revMap == null ? null : '${revMap['reason'] ?? ''}',
      externalConfirmationRef: '${data['externalConfirmationRef'] ?? ''}',
      companionHistory: _parseCompanionHistory(data['companionHistory']),
    );
  }

  Map<String, dynamic> toFirestore() => {
        'stageId': def.stageId,
        'pathwayScope': def.pathwayScope,
        'trackId': def.trackId,
        'title': def.title,
        'kind': def.kind.name,
        'status': journeyTaskStatusFirestore(status),
        'submissionText': submissionText,
        'attachedFileUrl': attachedFileUrl,
        'aiAuditFeedback': aiAuditFeedback,
        'proofTier': proofTierFirestore(proofTier),
        if (externalConfirmationRef.trim().isNotEmpty)
          'externalConfirmationRef': externalConfirmationRef.trim(),
        if (revisionSeverity != null)
          'revision': {
            'severity': revisionSeverityFirestore(revisionSeverity!),
            if ((revisionReason ?? '').trim().isNotEmpty)
              'reason': revisionReason!.trim(),
          },
        if (completedAt != null) 'completedAt': completedAt!.toIso8601String(),
        'companionHostStarted': companionHostStarted,
        'companionHistory': [
          for (final turn in companionHistory) turn.toFirestore(),
        ],
      };
}

List<JourneyCompanionTurn> _parseCompanionHistory(dynamic raw) {
  if (raw is! List) return [];
  final out = <JourneyCompanionTurn>[];
  for (final item in raw) {
    final turn = JourneyCompanionTurn.tryParse(item);
    if (turn != null) out.add(turn);
  }
  return out;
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
    this.targetArrivalAt,
    List<String>? badges,
    List<JourneyTaskState>? tasks,
    this.shareStageWinInChat = false,
    List<String>? sharedStageWinIds,
    this.entryStageId,
    this.lastRerouteSummary,
    this.lastImpactAdvisory,
    this.lastImpactCompanionAdvisory,
    List<String>? lastImpactTaskIds,
    Map<String, StageProgressSnapshot>? stageProgress,
    List<String>? lifetimeMedalMoments,
    this.experienceMode = JourneyExperienceMode.overview,
    this.chaptersBootstrapped = false,
    this.chaptersCursor,
  })  : stageStatus = stageStatus ?? {},
        selectedTracks = selectedTracks ?? {},
        badges = badges ?? [],
        tasks = tasks ?? [],
        sharedStageWinIds = sharedStageWinIds ?? [],
        lastImpactTaskIds = lastImpactTaskIds ?? [],
        stageProgress = stageProgress ?? {},
        lifetimeMedalMoments = lifetimeMedalMoments ?? [];

  MigrationPathway? pathway;
  Corridor corridor;
  String? readinessStage;
  String activeStageId;

  /// Overview list (default) or Chapters (Firestore value `guided`) flow.
  JourneyExperienceMode experienceMode;

  /// JRN-002: one-time Chapters bootstrap (B1–B2) completed.
  bool chaptersBootstrapped;

  /// JRN-002: task-anchored resume cursor `{stageId, lastCompletedTaskId}`.
  /// Stored as a plain map on the journey doc; parsed in JourneyService.
  Map<String, dynamic>? chaptersCursor;
  Map<String, JourneyStageUiStatus> stageStatus;
  Map<String, String> selectedTracks;
  DateTime? arrivedAt;
  String? targetRelocationLabel;

  /// Anchor date for Workspace backward scheduling (intake / arrival).
  DateTime? targetArrivalAt;
  List<String> badges;
  List<JourneyTaskState> tasks;

  /// Denormalized per-stage counters (JRN-001) for Overview single-doc reads.
  Map<String, StageProgressSnapshot> stageProgress;

  /// Lifetime medal ids already celebrated as identity moments (not nags).
  List<String> lifetimeMedalMoments;
  bool shareStageWinInChat;

  /// Stage ids already posted to Journey chat (dedupe re-toggle / retries).
  List<String> sharedStageWinIds;

  /// Onboarding pin: `stage-1` … `stage-5` (where the user starts).
  String? entryStageId;

  /// Last pathway-switch summary for Settings / Journey honesty.
  String? lastRerouteSummary;

  /// Member-facing summary after an upstream re-finish changed later steps.
  String? lastImpactAdvisory;

  /// Companion / prompt fuel for the same impact (ordered step list).
  String? lastImpactCompanionAdvisory;

  /// Task ids still needing a revisit after the last upstream impact.
  List<String> lastImpactTaskIds;

  bool wasStageWinShared(String stageId) => sharedStageWinIds.contains(stageId);

  /// Clears stored upstream-impact advisory (member dismissed or all re-done).
  void clearImpactAdvisory() {
    lastImpactAdvisory = null;
    lastImpactCompanionAdvisory = null;
    lastImpactTaskIds.clear();
  }

  JourneyStageUiStatus statusFor(String stageId) =>
      stageStatus[stageId] ?? JourneyStageUiStatus.locked;

  /// Why: advisor checkpoints are hidden in v1 (see [FeatureFlags.advisors]).
  /// Filtering here (not only at seed time) also covers tasks already persisted,
  /// and keeps stage completion from waiting on a task nobody can see.
  List<JourneyTaskState> tasksForStage(String stageId) => tasks
      .where(
        (t) =>
            t.def.stageId == stageId &&
            (FeatureFlags.advisors ||
                t.def.kind != JourneyTaskKind.advisorCheckpoint),
      )
      .toList();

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
    case 'self_attested':
      return JourneyTaskStatus.selfAttested;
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
      JourneyTaskStatus.selfAttested => 'self_attested',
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
