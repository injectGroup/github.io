import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/keyword_analytics.dart';
import 'package:gudgide/services/keyword_taxonomy.dart';

void main() {
  group('KeywordTaxonomy.match', () {
    test('tags banking proof-of-address problems', () {
      final hits = KeywordTaxonomy.match(
        'I need proof of address to open a bank account',
      );
      expect(hits.any((h) => h.subCategoryId == 'problem.banking'), isTrue);
    });

    test('tags safety scam phrases for immediate alert categories', () {
      final hits = KeywordTaxonomy.match(
        'Send via Zelle for a better black market rate',
      );
      expect(hits.any((h) => h.bucket == KeywordBucket.safety), isTrue);
      final sub = KeywordTaxonomy.byId(
        hits.firstWhere((h) => h.bucket == KeywordBucket.safety).subCategoryId,
      );
      expect(sub?.immediateAlert, isTrue);
    });

    test('returns empty for unrelated chatter', () {
      expect(KeywordTaxonomy.match('hello everyone'), isEmpty);
    });
  });

  group('ProblemClusterEngine', () {
    test('counts unique users not message volume', () {
      final engine = ProblemClusterEngine(threshold: 20);
      for (var i = 0; i < 25; i++) {
        engine.recordHit(
          clusterId: 'problem.housing:landlord',
          title: 'Landlord issues',
          subCategoryId: 'problem.housing',
          userId: 'same-user',
        );
      }
      final c = engine.clusters['problem.housing:landlord']!;
      expect(c.uniqueCount, 1);
      expect(c.isTriggered, isFalse);
    });

    test('fires Build Solution at 20 unique users', () {
      final engine = ProblemClusterEngine(threshold: 20);
      var fired = false;
      for (var i = 0; i < 19; i++) {
        final didFire = engine.recordHit(
          clusterId: 'problem.banking:proof-of-address',
          title: 'Proof of address',
          subCategoryId: 'problem.banking',
          userId: 'u$i',
        );
        expect(didFire, isFalse);
      }
      fired = engine.recordHit(
        clusterId: 'problem.banking:proof-of-address',
        title: 'Proof of address',
        subCategoryId: 'problem.banking',
        userId: 'u19',
      );
      expect(fired, isTrue);
      final c = engine.clusters['problem.banking:proof-of-address']!;
      expect(c.uniqueCount, 20);
      expect(c.status, ClusterStatus.readyToBuild);
      expect(c.isTriggered, isTrue);
    });

    test('demo snapshot includes a triggered cluster', () {
      final snap = KeywordAnalyticsDemo.snapshot();
      expect(snap.activeSolutionTriggers, greaterThanOrEqualTo(1));
      expect(snap.triggered, isNotEmpty);
      expect(snap.emerging, isNotEmpty);
    });
  });
}
