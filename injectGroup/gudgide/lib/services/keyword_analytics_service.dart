import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/services/keyword_analytics.dart';
import 'package:gudgide/services/keyword_taxonomy.dart';
import 'package:gudgide/services/moderation_flags_service.dart';

/// Live keyword analytics from Firestore with demo fallback when empty.
class KeywordAnalyticsService {
  KeywordAnalyticsService({
    FirebaseFirestore? firestore,
    FirebaseFunctions? functions,
  })  : _db = firestore ?? FirebaseFirestore.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFirestore _db;
  final FirebaseFunctions _functions;

  Stream<KeywordAnalyticsSnapshot> watchSnapshot() {
    return _db.collection('problemClusters').limit(80).snapshots().asyncMap(
      (clusterSnap) async {
        final clusters = clusterSnap.docs
            .map(_clusterFromDoc)
            .whereType<ProblemCluster>()
            .toList();

        final flagsSnap = await _db
            .collection('moderationFlags')
            .where('status', isEqualTo: 'open')
            .limit(20)
            .get();
        final safetyQueue = flagsSnap.docs.map((d) {
          final data = d.data();
          final created = data['createdAt'];
          return SafetyQueueItem(
            id: d.id,
            reason: '${data['reason'] ?? 'flag'}',
            snippet: '${data['text'] ?? ''}',
            at: created is Timestamp ? created.toDate() : DateTime.now(),
          );
        }).toList();

        if (clusters.isEmpty && safetyQueue.isEmpty) {
          return KeywordAnalyticsDemo.snapshot();
        }

        final serviceGaps = <ServiceGapRank>[];
        for (final c in clusters) {
          if (c.subCategoryId.startsWith('opportunity.')) {
            serviceGaps.add(
              ServiceGapRank(label: c.title, count: c.uniqueCount),
            );
          }
        }
        serviceGaps.sort((a, b) => b.count.compareTo(a.count));

        final triggered = clusters.where((c) => c.isTriggered).length;
        final heatmap = <String, Map<String, int>>{};
        for (final c in clusters) {
          final sub = KeywordTaxonomy.byId(c.subCategoryId);
          final row = sub?.label ?? c.subCategoryId;
          heatmap.putIfAbsent(row, () => {'Planning': 0, 'Arrival': 0, 'Year 1': 0, 'Settled': 0});
          final cell = heatmap[row]!;
          final share = (c.uniqueCount / 4).ceil().clamp(0, c.uniqueCount);
          cell['Planning'] = (cell['Planning'] ?? 0) + share;
          cell['Arrival'] = (cell['Arrival'] ?? 0) + (c.uniqueCount - share);
        }

        return KeywordAnalyticsSnapshot(
          clusters: clusters,
          safetyQueue: safetyQueue,
          serviceGaps: serviceGaps.take(8).toList(),
          activeSolutionTriggers: triggered,
          communityHealthScore: safetyQueue.isEmpty ? 0.92 : 0.78,
          aiResolutionRate: null,
          safetyInterventions: safetyQueue.length,
          heatmap: heatmap,
        );
      },
    );
  }

  Future<AdminOpsResult> setClusterStatus({
    required String clusterId,
    required String status,
    String? yuzuTaskId,
    String? roadmapNote,
    String? shippedRelease,
  }) async {
    try {
      final response =
          await _functions.httpsCallable('setClusterStatus').call({
        'clusterId': clusterId,
        'status': status,
        if (yuzuTaskId != null && yuzuTaskId.trim().isNotEmpty)
          'yuzuTaskId': yuzuTaskId.trim(),
        if (roadmapNote != null && roadmapNote.trim().isNotEmpty)
          'roadmapNote': roadmapNote.trim(),
        if (shippedRelease != null && shippedRelease.trim().isNotEmpty)
          'shippedRelease': shippedRelease.trim(),
      });
      final data = Map<String, dynamic>.from(response.data as Map? ?? {});
      return AdminOpsResult(ok: data['ok'] == true);
    } on FirebaseFunctionsException catch (e) {
      return AdminOpsResult(ok: false, message: e.message ?? e.code);
    } catch (e) {
      return AdminOpsResult(ok: false, message: '$e');
    }
  }

  Future<AdminOpsResult> resolveSafetyFlag({
    required String flagId,
    required String status,
    String staffNote = '',
  }) {
    return ModerationFlagsService(
      firestore: _db,
      functions: _functions,
    ).updateStatus(flagId: flagId, status: status, staffNote: staffNote);
  }

  ProblemCluster? _clusterFromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    try {
      final data = doc.data();
      final statusRaw = '${data['status'] ?? 'monitoring'}';
      final status = switch (statusRaw) {
        'ready_to_build' => ClusterStatus.readyToBuild,
        'in_progress' => ClusterStatus.inProgress,
        'shipped' => ClusterStatus.shipped,
        _ => ClusterStatus.monitoring,
      };
      final users = data['uniqueUserIds'] is List
          ? (data['uniqueUserIds'] as List).map((e) => '$e').toSet()
          : <String>{};
      final count = (data['uniqueCount'] as num?)?.toInt() ?? users.length;
      while (users.length < count) {
        users.add('u${users.length}');
      }
      final quotes = data['sampleQuotes'] is List
          ? (data['sampleQuotes'] as List).whereType<String>().toList()
          : const <String>[];
      final corridor = data['corridorBreakdown'] is Map
          ? Map<String, int>.from(
              (data['corridorBreakdown'] as Map).map(
                (k, v) => MapEntry('$k', (v as num?)?.toInt() ?? 0),
              ),
            )
          : const <String, int>{};
      return ProblemCluster(
        id: doc.id,
        title: '${data['title'] ?? doc.id}',
        subCategoryId: '${data['subCategory'] ?? ''}',
        uniqueUserIds: users,
        status: status,
        spikePercent: (data['spikePct'] as num?)?.toInt(),
        sampleQuotes: quotes,
        corridorBreakdown: corridor,
        yuzuTaskId: data['yuzuTaskId']?.toString(),
        roadmapNote: data['roadmapNote']?.toString(),
        shippedRelease: data['shippedRelease']?.toString(),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('cluster parse failed: $e');
      return null;
    }
  }
}
