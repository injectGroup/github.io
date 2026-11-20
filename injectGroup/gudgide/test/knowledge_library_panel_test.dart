import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/admin/knowledge_library_panel.dart';
import 'package:gudgide/services/knowledge_library_service.dart';

class _FakeLibrary extends KnowledgeLibraryService {
  _FakeLibrary({
    this.sources = const [],
    this.rules = const [],
    this.allowlist = const [],
    this.listings = 0,
  });

  final List<KnowledgeSource> sources;
  final List<KnowledgeRule> rules;
  final List<String> allowlist;
  final int listings;

  @override
  Stream<List<KnowledgeSource>> watchSources({int limit = 200}) =>
      Stream.value(sources);

  @override
  Stream<List<KnowledgeRule>> watchRules({int limit = 200}) =>
      Stream.value(rules);

  @override
  Stream<List<String>> watchAllowlist() => Stream.value(allowlist);

  @override
  Stream<int> watchDirectoryCount() => Stream.value(listings);
}

Future<void> _pump(WidgetTester tester, KnowledgeLibraryService service) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(child: KnowledgeLibraryPanel(service: service)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('chat uses this', () {
    final verified = Timestamp.fromDate(DateTime.utc(2026, 11, 1));

    test('only active, verified documents ground chat', () {
      expect(
        KnowledgeSource.fromMap('a', {'status': 'active', 'lastVerifiedAt': verified}).chatUses,
        isTrue,
      );
      expect(
        KnowledgeSource.fromMap('a', {'status': 'suspended', 'lastVerifiedAt': verified}).chatUses,
        isFalse,
      );
      expect(
        KnowledgeSource.fromMap('a', {'status': 'pending_review', 'lastVerifiedAt': verified}).chatUses,
        isFalse,
      );
      expect(KnowledgeSource.fromMap('a', {'status': 'active'}).chatUses, isFalse,
          reason: 'never verified or approved');
    });

    test('a Tier 1 source with a change waiting still grounds chat', () {
      final s = KnowledgeSource.fromMap('a', {
        'status': 'active',
        'reviewState': 'pending',
        'lastVerifiedAt': verified,
      });
      expect(s.chatUses, isTrue);
      expect(s.pendingReview, isTrue);
    });

    test('rules read the key, partner and summary', () {
      final r = KnowledgeRule.fromMap('partner_acme_fee', {
        'ruleKey': 'fee',
        'partnerId': 'acme',
        'value': '120',
        'status': 'suspended',
        'approvedBy': 'uid:1',
      });
      expect(r.title, 'fee');
      expect(r.partnerId, 'acme');
      expect(r.summary, '120');
      expect(r.chatUses, isFalse);
    });
  });

  testWidgets('shows the directory count and the AI allowlist', (tester) async {
    await _pump(
      tester,
      _FakeLibrary(listings: 2, allowlist: ['gov.uk', 'gateway.example']),
    );
    expect(find.text('Discover directory: 2 live listings.'), findsOneWidget);
    expect(find.textContaining('AI may cite 2 websites: gov.uk, gateway.example'),
        findsOneWidget);
  });

  testWidgets('says plainly when nothing is live and defaults apply', (tester) async {
    await _pump(tester, _FakeLibrary());
    expect(find.textContaining('no live listings'), findsOneWidget);
    expect(find.textContaining('built-in official websites only'), findsOneWidget);
  });

  testWidgets('lists verified rules and flags those chat is not using', (tester) async {
    await _pump(
      tester,
      _FakeLibrary(
        rules: [
          KnowledgeRule.fromMap('r1', {
            'ruleKey': 'visa_fee',
            'status': 'active',
            'approvedBy': 'uid:1',
            'summary': 'Fee is 120',
          }),
          KnowledgeRule.fromMap('r2', {'ruleKey': 'old_fee', 'status': 'suspended'}),
        ],
      ),
    );
    expect(find.text('Verified rules (2)'), findsOneWidget);
    expect(find.text('1 not in use by chat'), findsOneWidget);

    await tester.tap(find.text('Verified rules (2)'));
    await tester.pumpAndSettle();
    // The panel intro also quotes "Chat uses this", so match the row prefix.
    expect(find.textContaining('Chat uses this ·'), findsOneWidget);
    expect(find.textContaining('Chat is not using this ·'), findsOneWidget);
  });

  testWidgets('official sources show whether chat uses them', (tester) async {
    await _pump(
      tester,
      _FakeLibrary(
        sources: [
          KnowledgeSource.fromMap('s1', {
            'title': 'Skilled Worker visa',
            'status': 'active',
            'lastVerifiedAt': Timestamp.fromDate(DateTime.utc(2026, 11, 1)),
            'nextReviewDate': Timestamp.fromDate(DateTime.utc(2027, 1, 1)),
          }),
        ],
      ),
    );
    await tester.tap(find.text('Official sources (1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Chat uses this ·'), findsOneWidget);
  });
}
