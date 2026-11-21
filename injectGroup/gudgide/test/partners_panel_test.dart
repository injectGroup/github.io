import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/admin/partners_panel.dart';
import 'package:gudgide/services/partner_service.dart';

import 'support/fake_partner_client.dart';

Partner _partner(String id, String status, [Map<String, dynamic> extra = const {}]) =>
    Partner.fromMap(id, {
      'name': id,
      'status': status,
      'category': 'immigration_adviser',
      'relationship': 'partner',
      ...extra,
    });

Future<void> _pump(
  WidgetTester tester,
  FakePartnerClient client, {
  bool isSuperAdmin = false,
}) async {
  tester.view.physicalSize = const Size(900, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: PartnersPanel(client: client, isSuperAdmin: isSuperAdmin),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('lists partners by stage with counts and an add button', (tester) async {
    final client = FakePartnerClient([
      _partner('Gateway', 'negotiating'),
      _partner('RVS', 'prospect'),
      _partner('Kalayaan', 'prospect'),
    ]);
    await _pump(tester, client);

    expect(find.text('Partners'), findsOneWidget);
    expect(find.text('Add partner'), findsOneWidget);
    expect(find.text('All (3)'), findsOneWidget);
    expect(find.text('Prospect (2)'), findsOneWidget);
    expect(find.text('Negotiating (1)'), findsOneWidget);
    expect(find.text('Gateway'), findsOneWidget);
    expect(find.text('RVS'), findsOneWidget);
  });

  testWidgets('tapping a stage filters the list', (tester) async {
    final client = FakePartnerClient([
      _partner('Gateway', 'negotiating'),
      _partner('RVS', 'prospect'),
    ]);
    await _pump(tester, client);

    await tester.tap(find.text('Negotiating (1)'));
    await tester.pump();
    expect(find.text('Gateway'), findsOneWidget);
    expect(find.text('RVS'), findsNothing);

    await tester.tap(find.text('All (2)'));
    await tester.pump();
    expect(find.text('RVS'), findsOneWidget);
  });

  testWidgets('an overdue follow-up is flagged and listed first', (tester) async {
    final overdue = Timestamp.fromDate(DateTime.utc(2020, 1, 1));
    final client = FakePartnerClient([
      _partner('Aardvark', 'contacted'),
      _partner('Zed', 'contacted', {'nextAction': 'Chase MoU', 'nextActionAt': overdue}),
    ]);
    await _pump(tester, client);

    expect(find.textContaining('follow up'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Zed')).dy,
      lessThan(tester.getTopLeft(find.text('Aardvark')).dy),
    );
  });

  testWidgets('says so when there are no partners', (tester) async {
    await _pump(tester, FakePartnerClient(const []));
    expect(find.textContaining('No partners yet'), findsOneWidget);
  });

  testWidgets('staff on a negotiating partner can move it on but not activate', (tester) async {
    final client = FakePartnerClient([_partner('Gateway', 'agreed')]);
    await _pump(tester, client);
    await tester.tap(find.text('Gateway'));
    await tester.pumpAndSettle();

    expect(find.text('Integrating'), findsWidgets);
    expect(find.text('Active'), findsNothing);
    expect(find.text('A super admin makes partners live.'), findsOneWidget);
  });

  testWidgets('a super admin sees Active and the activation checklist', (tester) async {
    final client = FakePartnerClient([
      _partner('Gateway', 'agreed', {
        'activationChecklist': [
          {'key': 'contact', 'label': 'At least one contact with an email', 'ok': true},
          {'key': 'dataVerified', 'label': 'Organisation details checked', 'ok': false},
        ],
      }),
    ]);
    await _pump(tester, client, isSuperAdmin: true);
    await tester.tap(find.text('Gateway'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Active'), findsOneWidget);
    expect(find.text('Before this partner can go live'), findsOneWidget);
    expect(find.text('Organisation details checked'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is AppIcon && w.icon == GudgideIcon.checkCircle,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is AppIcon && w.icon == GudgideIcon.radioOff,
      ),
      findsOneWidget,
    );
  });

  testWidgets('moving a partner asks first, then calls the server with the note', (tester) async {
    final client = FakePartnerClient([_partner('Gateway', 'prospect')]);
    await _pump(tester, client);
    await tester.tap(find.text('Gateway'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, 'Contacted'));
    await tester.pumpAndSettle();
    expect(client.statusCalls, isEmpty);

    await tester.enterText(find.byType(TextField).last, 'Emailed Ada');
    await tester.tap(find.text('Move to Contacted'));
    await tester.pumpAndSettle();
    expect(client.statusCalls, [('Gateway', 'contacted', 'Emailed Ada')]);
  });

  testWidgets('a refused move shows the server message and the missing items', (tester) async {
    final client = FakePartnerClient([_partner('Gateway', 'agreed')])
      ..statusResult = const PartnerActionResult(
        ok: false,
        message: 'Activation checklist is incomplete:\n• Contact',
      );
    await _pump(tester, client, isSuperAdmin: true);
    await tester.tap(find.text('Gateway'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Move to Active'));
    await tester.pumpAndSettle();

    expect(find.text('Could not move to Active'), findsOneWidget);
    expect(find.textContaining('Activation checklist is incomplete'), findsOneWidget);
  });

  testWidgets('a request is previewed first, then sent to the chosen saved contact', (tester) async {
    final client = FakePartnerClient([
      _partner('Gateway', 'prospect', {
        'contacts': [
          {'name': 'Ada', 'email': 'ada@gateway.example'},
        ],
      }),
    ]);
    await _pump(tester, client);
    await tester.tap(find.text('Gateway'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Send partnership request'));
    await tester.pumpAndSettle();
    expect(client.requestCalls.single.$4, isTrue, reason: 'preview call comes first');
    expect(find.text('Standard message'), findsOneWidget);

    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(client.requestCalls.last.$1, 'Gateway');
    expect(client.requestCalls.last.$2, 'ada@gateway.example');
    expect(client.requestCalls.last.$3, 'Standard message');
    expect(client.requestCalls.last.$4, isFalse);
  });

  testWidgets('the send button is hidden when no contact has an email', (tester) async {
    final client = FakePartnerClient([_partner('Gateway', 'prospect')]);
    await _pump(tester, client);
    await tester.tap(find.text('Gateway'));
    await tester.pumpAndSettle();
    expect(find.text('Send partnership request'), findsNothing);
  });

  testWidgets('competitors are marked reference-only and cannot be mailed or activated', (tester) async {
    final client = FakePartnerClient([
      _partner('Veesa', 'prospect', {
        'relationship': 'competitor',
        'contacts': [
          {'email': 'x@veesa.example'},
        ],
      }),
    ]);
    await _pump(tester, client, isSuperAdmin: true);
    await tester.tap(find.text('Veesa'));
    await tester.pumpAndSettle();

    expect(find.textContaining('reference only'), findsOneWidget);
    expect(find.text('Send partnership request'), findsNothing);
    expect(find.text('Before this partner can go live'), findsNothing);
  });

  testWidgets('a note is saved through the server', (tester) async {
    final client = FakePartnerClient([_partner('Gateway', 'prospect')]);
    await _pump(tester, client);
    await tester.tap(find.text('Gateway'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Add a note'), 'Called Ada');
    await tester.tap(find.byTooltip('Save note'));
    await tester.pumpAndSettle();
    expect(client.noteCalls, [('Gateway', 'Called Ada')]);
  });
}
