import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/chat/member_report_sheet.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/member_report_service.dart';
import 'package:gudgide/services/public_profile_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/honour_badge_tile.dart';

// The nametag is the message snapshot; deliberately different from the public
// profile so each test can tell which one the card is showing.
const _nametag = AuthorNametag(
  displayName: 'Ada (message)',
  level: 2,
  tier: ReputationTier.member,
  trustScore: 55,
  helpfulCount: 20,
  aiVerifiedCount: 2,
  topBadge: 'Visa Veteran',
);

const _publicDoc = <String, dynamic>{
  'displayName': 'Ada Okafor',
  'level': 6,
  'tier': 'silver',
  'trustScore': 82,
  'points': 130,
  'helpfulCount': 40,
  'helpedMembersEstimate': 30,
  'hoursSavedEstimate': 10,
  'aiAuditedCount': 12,
  'aiAccuracyPercent': 75,
  'pinnedBadgeIds': ['housing_sage'],
};

final _reportMessage = RoomMessage(
  id: 'm1',
  authorId: 'u-ada',
  text: 'hello',
  createdAt: DateTime.utc(2026, 1, 1),
  status: 'ok',
  clientId: 'c1',
  nametag: _nametag,
);

Future<void> _openCard(
  WidgetTester tester, {
  required Future<Map<String, dynamic>?> Function(String uid) readDoc,
  bool nametagVerified = false,
  VoidCallback? onReply,
  bool enableReport = false,
  ValueChanged<MemberReportOutcome>? onReportComplete,
}) async {
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => MemberCardSheet.open(
              context,
              authorId: 'u-ada',
              nametag: _nametag,
              profiles: PublicProfileService(readDoc: readDoc),
              nametagVerified: nametagVerified,
              onReply: onReply,
              reportMessage: enableReport ? _reportMessage : null,
              reportRoomId: enableReport ? 'uk_general' : null,
              reportBlockerUid: enableReport ? 'viewer' : null,
              reports: enableReport ? MemberReportService() : null,
              onReportComplete: onReportComplete,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the public profile of the tapped member', (tester) async {
    String? requested;
    await _openCard(
      tester,
      readDoc: (uid) async {
        requested = uid;
        return _publicDoc;
      },
    );

    expect(requested, 'u-ada');
    expect(find.text('Ada Okafor'), findsOneWidget);
    expect(find.text('Ada (message)'), findsNothing);
    expect(find.text('Level 6'), findsOneWidget);
    expect(find.text('Trust 82%'), findsOneWidget);
    expect(find.text('Silver Contributor'), findsOneWidget);
    expect(find.text('Impact'), findsOneWidget);
    expect(find.text('~10'), findsOneWidget);
    expect(find.text('75%'), findsOneWidget);
    expect(find.text('Badges of honour'), findsOneWidget);
    expect(find.byType(HonourBadgeTile), findsOneWidget);
    expect(find.bySemanticsLabel('Housing Sage'), findsOneWidget);
    // Server points drive the tier ring; honour collection beats message top badge.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('Visa Veteran'), findsNothing);
    // Owner-only chrome never appears on someone else's card.
    expect(find.text('Pinned badges'), findsNothing);
    expect(find.text('Your community card'), findsNothing);
  });

  testWidgets(
    'falls back to a verified message nametag when there is no card',
    (tester) async {
      await _openCard(
        tester,
        readDoc: (_) async => null,
        nametagVerified: true,
      );

      expect(find.text('Ada (message)'), findsOneWidget);
      expect(find.text('Level 2'), findsOneWidget);
      expect(find.text('Trust 55%'), findsOneWidget);
      expect(find.text('Badges of honour'), findsOneWidget);
      expect(find.bySemanticsLabel('Visa Veteran'), findsOneWidget);
      expect(find.text('Impact'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    },
  );

  testWidgets('an unverified nametag shows only name and photo, no claims', (
    tester,
  ) async {
    await _openCard(tester, readDoc: (_) async => null);

    expect(find.text('Ada (message)'), findsOneWidget);
    expect(find.text('Level 2'), findsNothing);
    expect(find.text('Trust 55%'), findsNothing);
    expect(find.text('Member'), findsNothing);
    expect(find.bySemanticsLabel('Visa Veteran'), findsNothing);
    expect(find.text('Impact'), findsNothing);
  });

  testWidgets('falls back to the nametag when the read is denied', (
    tester,
  ) async {
    await _openCard(
      tester,
      readDoc: (_) async => throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      ),
    );

    expect(find.text('Ada (message)'), findsOneWidget);
    expect(find.text('Impact'), findsNothing);
    expect(find.text('Trust 55%'), findsNothing);
  });

  testWidgets('Reply closes the card; Report expands in place', (tester) async {
    var replied = 0;
    await _openCard(
      tester,
      readDoc: (_) async => _publicDoc,
      onReply: () => replied += 1,
      enableReport: true,
    );

    await tester.tap(find.text('Reply'));
    await tester.pumpAndSettle();
    expect(replied, 1);
    expect(find.text('Member card'), findsNothing);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    // Why: report expands under the trigger — card stays open with the form.
    expect(find.text('Member card'), findsOneWidget);
    expect(find.text('Report this message'), findsOneWidget);
    expect(find.text('Hide report'), findsOneWidget);
  });

  testWidgets('hides actions the viewer cannot take', (tester) async {
    await _openCard(tester, readDoc: (_) async => _publicDoc);

    expect(find.text('Reply'), findsNothing);
    expect(find.text('Report'), findsNothing);
  });
}
