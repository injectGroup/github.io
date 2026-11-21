import 'package:cloud_firestore/cloud_firestore.dart';

/// Staff browser for anonymised `journeyInsights` rows.
class JourneyInsightsService {
  JourneyInsightsService({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  Stream<List<JourneyInsightRow>> watchRecent({int limit = 40}) {
    return _db
        .collection('journeyInsights')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snap) => snap.docs.map(JourneyInsightRow.fromDoc).toList(),
        );
  }
}

class JourneyInsightRow {
  const JourneyInsightRow({
    required this.id,
    required this.title,
    required this.summary,
    this.corridor = '',
    this.pathway = '',
    this.createdAt,
  });

  final String id;
  final String title;
  final String summary;
  final String corridor;
  final String pathway;
  final DateTime? createdAt;

  factory JourneyInsightRow.fromDoc(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final created = data['createdAt'];
    return JourneyInsightRow(
      id: doc.id,
      title: '${data['title'] ?? data['theme'] ?? 'Insight'}',
      summary: '${data['summary'] ?? data['text'] ?? data['insight'] ?? ''}',
      corridor: '${data['corridor'] ?? ''}',
      pathway: '${data['pathway'] ?? ''}',
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}
