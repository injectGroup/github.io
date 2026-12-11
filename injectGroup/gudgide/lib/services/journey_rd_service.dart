import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';

/// Staff client for JRN-001 Journey R&D board (`journeyRd/board` + metrics).
class JourneyRdService {
  JourneyRdService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  static const minUniqueUsersDefault = 20;

  Stream<JourneyRdBoardSnapshot?> watchBoard() {
    return _db.collection('journeyRd').doc('board').snapshots().asyncMap(
      (boardSnap) async {
        final metricsSnap =
            await _db.collection('journeyRd').doc('metrics').get();
        if (!boardSnap.exists && !metricsSnap.exists) return null;
        return JourneyRdBoardSnapshot.fromDocs(
          boardSnap.data(),
          metricsSnap.data(),
        );
      },
    );
  }

  Future<JourneyRdBoardSnapshot> ensureAndRead() async {
    final callable = _functions.httpsCallable('readJourneyRdBoard');
    final result = await callable.call(<String, dynamic>{});
    final data = Map<String, dynamic>.from(result.data as Map? ?? {});
    return JourneyRdBoardSnapshot.fromCallable(data);
  }

  Future<({bool ok, String? message})> refreshMetrics() async {
    try {
      final callable = _functions.httpsCallable('refreshJourneyRdMetricsNow');
      final result = await callable.call(<String, dynamic>{});
      final data = Map<String, dynamic>.from(result.data as Map? ?? {});
      final gathering = data['gatheringActive'] == true;
      final unique = data['uniqueJourneyUsers'];
      final remaining = data['remainingToThreshold'];
      if (gathering) {
        return (
          ok: true,
          message:
              'Metrics refreshed · $unique Journey members · binge-wait ${data['bingeWaitCount'] ?? '—'}',
        );
      }
      return (
        ok: true,
        message:
            'Rollup saved · gathering paused — need $remaining more members (min $minUniqueUsersDefault).',
      );
    } on FirebaseFunctionsException catch (e) {
      return (ok: false, message: e.message ?? e.code);
    } catch (e) {
      return (ok: false, message: '$e');
    }
  }

  Future<({bool ok, String? message})> updateItem({
    required String kind,
    required String id,
    String? status,
    String? staffNote,
  }) async {
    try {
      final callable = _functions.httpsCallable('updateJourneyRdItem');
      final result = await callable.call(<String, dynamic>{
        'kind': kind,
        'id': id,
        'status': ?status,
        'staffNote': ?staffNote,
      });
      final data = Map<String, dynamic>.from(result.data as Map? ?? {});
      if (data['ok'] == true) {
        return (ok: true, message: 'Saved');
      }
      return (ok: false, message: '${data['error'] ?? 'Update failed'}');
    } on FirebaseFunctionsException catch (e) {
      return (ok: false, message: e.message ?? e.code);
    } catch (e) {
      return (ok: false, message: '$e');
    }
  }
}

class JourneyRdBoardSnapshot {
  const JourneyRdBoardSnapshot({
    required this.documentId,
    required this.title,
    required this.minUniqueUsers,
    required this.phases,
    required this.risks,
    required this.metrics,
  });

  final String documentId;
  final String title;
  final int minUniqueUsers;
  final List<JourneyRdPhase> phases;
  final List<JourneyRdRisk> risks;
  final JourneyRdMetrics metrics;

  factory JourneyRdBoardSnapshot.fromDocs(
    Map<String, dynamic>? board,
    Map<String, dynamic>? metrics,
  ) {
    final b = board ?? const <String, dynamic>{};
    final m = metrics ?? const <String, dynamic>{};
    return JourneyRdBoardSnapshot(
      documentId: '${b['documentId'] ?? 'JRN-001'}',
      title: '${b['title'] ?? 'Journey Path — Phased R&D roadmap'}',
      minUniqueUsers: _asInt(b['minUniqueUsers'], 20),
      phases: _phases(b['phases']),
      risks: _risks(b['risks']),
      metrics: JourneyRdMetrics.fromMap(m),
    );
  }

  factory JourneyRdBoardSnapshot.fromCallable(Map<String, dynamic> data) {
    final metricsRaw = data['metrics'];
    return JourneyRdBoardSnapshot(
      documentId: '${data['documentId'] ?? 'JRN-001'}',
      title: '${data['title'] ?? 'Journey Path — Phased R&D roadmap'}',
      minUniqueUsers: _asInt(data['minUniqueUsers'], 20),
      phases: _phases(data['phases']),
      risks: _risks(data['risks']),
      metrics: JourneyRdMetrics.fromMap(
        metricsRaw is Map
            ? Map<String, dynamic>.from(metricsRaw)
            : const <String, dynamic>{},
      ),
    );
  }

  static List<JourneyRdPhase> _phases(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => JourneyRdPhase.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  static List<JourneyRdRisk> _risks(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => JourneyRdRisk.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }
}

class JourneyRdPhase {
  const JourneyRdPhase({
    required this.id,
    required this.number,
    required this.title,
    required this.windowWeeks,
    required this.goal,
    required this.build,
    required this.successCriterion,
    required this.killCriterion,
    required this.status,
    this.staffNote = '',
  });

  final String id;
  final int number;
  final String title;
  final String windowWeeks;
  final String goal;
  final String build;
  final String successCriterion;
  final String killCriterion;
  final String status;
  final String staffNote;

  factory JourneyRdPhase.fromMap(Map<String, dynamic> m) {
    return JourneyRdPhase(
      id: '${m['id'] ?? ''}',
      number: _asInt(m['number'], 0),
      title: '${m['title'] ?? ''}',
      windowWeeks: '${m['windowWeeks'] ?? ''}',
      goal: '${m['goal'] ?? ''}',
      build: '${m['build'] ?? ''}',
      successCriterion: '${m['successCriterion'] ?? ''}',
      killCriterion: '${m['killCriterion'] ?? ''}',
      status: '${m['status'] ?? 'todo'}',
      staffNote: '${m['staffNote'] ?? ''}',
    );
  }
}

class JourneyRdRisk {
  const JourneyRdRisk({
    required this.id,
    required this.title,
    required this.whyExistential,
    required this.validation,
    required this.killCriterion,
    required this.status,
    this.staffNote = '',
    this.relatedPhaseId = '',
  });

  final String id;
  final String title;
  final String whyExistential;
  final String validation;
  final String killCriterion;
  final String status;
  final String staffNote;
  final String relatedPhaseId;

  factory JourneyRdRisk.fromMap(Map<String, dynamic> m) {
    return JourneyRdRisk(
      id: '${m['id'] ?? ''}',
      title: '${m['title'] ?? ''}',
      whyExistential: '${m['whyExistential'] ?? ''}',
      validation: '${m['validation'] ?? ''}',
      killCriterion: '${m['killCriterion'] ?? ''}',
      status: '${m['status'] ?? 'open'}',
      staffNote: '${m['staffNote'] ?? ''}',
      relatedPhaseId: '${m['relatedPhaseId'] ?? ''}',
    );
  }
}

class JourneyRdMetrics {
  const JourneyRdMetrics({
    required this.uniqueJourneyUsers,
    required this.minUniqueUsers,
    required this.gatheringActive,
    required this.remainingToThreshold,
    required this.thresholdProgress,
    required this.metricsSuppressed,
    this.suppressReason,
    this.bingeWaitCount,
    this.bingeWaitShare,
    this.stageActiveMix = const {},
    this.withArrivedAt = 0,
    this.skippedUnverifiedUsers = 0,
    this.needsRevisionApprox,
  });

  final int uniqueJourneyUsers;
  final int minUniqueUsers;
  final bool gatheringActive;
  final int remainingToThreshold;
  final double thresholdProgress;
  final bool metricsSuppressed;
  final String? suppressReason;
  final int? bingeWaitCount;
  final double? bingeWaitShare;
  final Map<String, int> stageActiveMix;
  final int withArrivedAt;
  final int skippedUnverifiedUsers;
  final int? needsRevisionApprox;

  factory JourneyRdMetrics.fromMap(Map<String, dynamic> m) {
    final binge = m['bingeWaitEstimate'];
    final bingeMap = binge is Map ? Map<String, dynamic>.from(binge) : null;
    final mixRaw = m['stageActiveMix'];
    final mix = <String, int>{};
    if (mixRaw is Map) {
      for (final e in mixRaw.entries) {
        mix['${e.key}'] = _asInt(e.value, 0);
      }
    }
    final gathering = m['gatheringActive'] == true;
    final suppressedFlag = m['metricsSuppressed'];
    return JourneyRdMetrics(
      uniqueJourneyUsers: _asInt(m['uniqueJourneyUsers'], 0),
      minUniqueUsers: _asInt(m['minUniqueUsers'], 20),
      gatheringActive: gathering,
      remainingToThreshold: _asInt(m['remainingToThreshold'], 20),
      thresholdProgress: _asDouble(m['thresholdProgress'], 0),
      metricsSuppressed: suppressedFlag == true || !gathering,
      suppressReason: m['suppressReason']?.toString(),
      bingeWaitCount:
          bingeMap == null ? null : _asInt(bingeMap['count'], 0),
      bingeWaitShare: bingeMap == null
          ? null
          : _asDouble(bingeMap['shareOfUnique'], 0),
      stageActiveMix: mix,
      withArrivedAt: _asInt(m['withArrivedAt'], 0),
      skippedUnverifiedUsers: _asInt(m['skippedUnverifiedUsers'], 0),
      needsRevisionApprox: m['needsRevisionApprox'] == null
          ? null
          : _asInt(m['needsRevisionApprox'], 0),
    );
  }
}

int _asInt(Object? v, int fallback) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  return int.tryParse('$v') ?? fallback;
}

double _asDouble(Object? v, double fallback) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  return double.tryParse('$v') ?? fallback;
}
