import 'package:gudgide/services/keyword_taxonomy.dart';

enum ClusterStatus { monitoring, readyToBuild, inProgress, shipped }

extension ClusterStatusLabel on ClusterStatus {
  String get label => switch (this) {
        ClusterStatus.monitoring => 'Monitoring',
        ClusterStatus.readyToBuild => 'Ready to Build',
        ClusterStatus.inProgress => 'In Progress',
        ClusterStatus.shipped => 'Shipped',
      };
}

class ProblemCluster {
  const ProblemCluster({
    required this.id,
    required this.title,
    required this.subCategoryId,
    required this.uniqueUserIds,
    required this.status,
    this.spikePercent,
    this.sampleQuotes = const [],
    this.corridorBreakdown = const {},
    this.yuzuTaskId,
    this.roadmapNote,
    this.shippedRelease,
  });

  final String id;
  final String title;
  final String subCategoryId;
  final Set<String> uniqueUserIds;
  final ClusterStatus status;
  final int? spikePercent;
  final List<String> sampleQuotes;
  final Map<String, int> corridorBreakdown;

  /// Developer Build Solution loop — linked Yuzu implementation card.
  final String? yuzuTaskId;
  final String? roadmapNote;
  final String? shippedRelease;

  int get uniqueCount => uniqueUserIds.length;

  double get progressTowardBuild =>
      (uniqueCount / KeywordTaxonomy.buildSolutionThreshold).clamp(0.0, 1.0);

  bool get isTriggered =>
      status == ClusterStatus.readyToBuild ||
      uniqueCount >= KeywordTaxonomy.buildSolutionThreshold;

  bool get isBuildQueue =>
      status == ClusterStatus.readyToBuild ||
      status == ClusterStatus.inProgress ||
      isTriggered;

  ProblemCluster copyWith({
    Set<String>? uniqueUserIds,
    ClusterStatus? status,
    int? spikePercent,
    List<String>? sampleQuotes,
    Map<String, int>? corridorBreakdown,
    String? yuzuTaskId,
    String? roadmapNote,
    String? shippedRelease,
  }) {
    return ProblemCluster(
      id: id,
      title: title,
      subCategoryId: subCategoryId,
      uniqueUserIds: uniqueUserIds ?? this.uniqueUserIds,
      status: status ?? this.status,
      spikePercent: spikePercent ?? this.spikePercent,
      sampleQuotes: sampleQuotes ?? this.sampleQuotes,
      corridorBreakdown: corridorBreakdown ?? this.corridorBreakdown,
      yuzuTaskId: yuzuTaskId ?? this.yuzuTaskId,
      roadmapNote: roadmapNote ?? this.roadmapNote,
      shippedRelease: shippedRelease ?? this.shippedRelease,
    );
  }
}

class ServiceGapRank {
  const ServiceGapRank({required this.label, required this.count});

  final String label;
  final int count;
}

class SafetyQueueItem {
  const SafetyQueueItem({
    required this.id,
    required this.reason,
    required this.snippet,
    required this.at,
  });

  final String id;
  final String reason;
  final String snippet;
  final DateTime at;
}

class KeywordAnalyticsSnapshot {
  const KeywordAnalyticsSnapshot({
    required this.clusters,
    required this.safetyQueue,
    required this.serviceGaps,
    required this.activeSolutionTriggers,
    required this.communityHealthScore,
    required this.aiResolutionRate,
    required this.safetyInterventions,
    required this.heatmap,
  });

  final List<ProblemCluster> clusters;
  final List<SafetyQueueItem> safetyQueue;
  final List<ServiceGapRank> serviceGaps;
  final int activeSolutionTriggers;
  final double communityHealthScore;
  final double? aiResolutionRate;
  final int safetyInterventions;

  /// Rows = problem subcategory short labels; cols = lifecycle stages.
  final Map<String, Map<String, int>> heatmap;

  List<ProblemCluster> get triggered =>
      clusters.where((c) => c.isTriggered).toList();

  List<ProblemCluster> get emerging => clusters
      .where(
        (c) =>
            !c.isTriggered &&
            c.status == ClusterStatus.monitoring &&
            c.uniqueCount > 0,
      )
      .toList()
    ..sort((a, b) => b.uniqueCount.compareTo(a.uniqueCount));
}

/// Pure unique-user counter for the 20-mention Build Solution rule.
class ProblemClusterEngine {
  ProblemClusterEngine({
    this.threshold = KeywordTaxonomy.buildSolutionThreshold,
  });

  final int threshold;
  final Map<String, ProblemCluster> _clusters = {};

  Map<String, ProblemCluster> get clusters => Map.unmodifiable(_clusters);

  /// Records a hit. Returns true when this call newly fires Build Solution.
  bool recordHit({
    required String clusterId,
    required String title,
    required String subCategoryId,
    required String userId,
    String? quote,
    String corridor = 'UK',
  }) {
    final existing = _clusters[clusterId];
    if (existing == null) {
      final created = ProblemCluster(
        id: clusterId,
        title: title,
        subCategoryId: subCategoryId,
        uniqueUserIds: {userId},
        status: ClusterStatus.monitoring,
        sampleQuotes: quote == null ? const [] : [quote],
        corridorBreakdown: {corridor: 1},
      );
      _clusters[clusterId] = created;
      return false;
    }

    if (existing.uniqueUserIds.contains(userId)) {
      return false;
    }

    final nextUsers = {...existing.uniqueUserIds, userId};
    final nextCorridors = Map<String, int>.from(existing.corridorBreakdown);
    nextCorridors[corridor] = (nextCorridors[corridor] ?? 0) + 1;
    final quotes = [...existing.sampleQuotes];
    if (quote != null && quotes.length < 5) quotes.add(quote);

    var status = existing.status;
    var fired = false;
    if (nextUsers.length >= threshold &&
        status == ClusterStatus.monitoring) {
      status = ClusterStatus.readyToBuild;
      fired = true;
    }

    _clusters[clusterId] = existing.copyWith(
      uniqueUserIds: nextUsers,
      status: status,
      sampleQuotes: quotes,
      corridorBreakdown: nextCorridors,
    );
    return fired;
  }

  void markInProgress(String clusterId) {
    final c = _clusters[clusterId];
    if (c == null) return;
    _clusters[clusterId] = c.copyWith(status: ClusterStatus.inProgress);
  }
}

/// Demo / empty-state snapshot so the admin panel is scannable before live hits.
abstract final class KeywordAnalyticsDemo {
  static const lifecycleStages = [
    'Planning',
    'Arrival',
    'Year 1',
    'Settled',
  ];

  static KeywordAnalyticsSnapshot snapshot() {
    final engine = ProblemClusterEngine();
    // Triggered: proof of address (24 unique users)
    for (var i = 0; i < 24; i++) {
      engine.recordHit(
        clusterId: 'problem.banking:proof-of-address',
        title: 'UK Proof of Address for First Bank Account',
        subCategoryId: 'problem.banking',
        userId: 'u-bank-$i',
        quote: i < 3
            ? 'I cannot open a bank account without proof of address.'
            : null,
        corridor: i % 5 == 0 ? 'NG' : 'UK',
      );
    }
    // Emerging clusters
    for (var i = 0; i < 17; i++) {
      engine.recordHit(
        clusterId: 'problem.employment:credential-recognition',
        title: 'Credential recognition for nurses',
        subCategoryId: 'problem.employment',
        userId: 'u-job-$i',
        quote: i == 0 ? 'NMC will not recognise my degree yet.' : null,
      );
    }
    for (var i = 0; i < 12; i++) {
      engine.recordHit(
        clusterId: 'problem.housing:guarantor',
        title: 'UK rental guarantor for newcomers',
        subCategoryId: 'problem.housing',
        userId: 'u-house-$i',
      );
    }
    for (var i = 0; i < 8; i++) {
      engine.recordHit(
        clusterId: 'problem.immigration:visa-delay',
        title: 'Visa decision delays',
        subCategoryId: 'problem.immigration',
        userId: 'u-visa-$i',
      );
    }

    final clusters = engine.clusters.values.toList()
      ..sort((a, b) => b.uniqueCount.compareTo(a.uniqueCount));
    final withSpike = [
      for (final c in clusters)
        c.id == 'problem.banking:proof-of-address'
            ? c.copyWith(spikePercent: 140)
            : c,
    ];

    return KeywordAnalyticsSnapshot(
      clusters: withSpike,
      safetyQueue: [
        SafetyQueueItem(
          id: 'sq1',
          reason: 'Financial scam phrase',
          snippet: '…send via Zelle for a better black market rate…',
          at: DateTime.now().subtract(const Duration(minutes: 12)),
        ),
        SafetyQueueItem(
          id: 'sq2',
          reason: 'Personal details shared',
          snippet: '…my NIN is ···· (details removed)…',
          at: DateTime.now().subtract(const Duration(hours: 1)),
        ),
        SafetyQueueItem(
          id: 'sq3',
          reason: 'Housing scam',
          snippet: '…pay deposit before viewing via Western Union…',
          at: DateTime.now().subtract(const Duration(hours: 3)),
        ),
      ],
      serviceGaps: const [
        ServiceGapRank(label: 'Immigration lawyers', count: 42),
        ServiceGapRank(label: 'Tax accountants', count: 31),
        ServiceGapRank(label: 'Cargo shipping', count: 19),
        ServiceGapRank(label: 'Notaries', count: 11),
      ],
      activeSolutionTriggers:
          withSpike.where((c) => c.isTriggered).length,
      communityHealthScore: 0.94,
      aiResolutionRate: 0.78,
      safetyInterventions: 12,
      heatmap: {
        'Housing': {'Planning': 2, 'Arrival': 14, 'Year 1': 9, 'Settled': 3},
        'Jobs': {'Planning': 5, 'Arrival': 11, 'Year 1': 17, 'Settled': 6},
        'Finance': {'Planning': 4, 'Arrival': 18, 'Year 1': 12, 'Settled': 8},
        'Legal': {'Planning': 16, 'Arrival': 10, 'Year 1': 7, 'Settled': 4},
        'Health': {'Planning': 1, 'Arrival': 8, 'Year 1': 5, 'Settled': 2},
        'Family': {'Planning': 3, 'Arrival': 4, 'Year 1': 6, 'Settled': 9},
      },
    );
  }
}
