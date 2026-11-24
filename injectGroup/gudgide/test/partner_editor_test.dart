import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/admin/partner_editor_screen.dart';
import 'package:gudgide/services/partner_service.dart';

import 'support/fake_partner_client.dart';

Future<void> _pump(
  WidgetTester tester,
  FakePartnerClient client, {
  Partner? partner,
  bool isSuperAdmin = false,
}) async {
  tester.view.physicalSize = const Size(900, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: PartnerEditorScreen(
        client: client,
        isSuperAdmin: isSuperAdmin,
        partner: partner,
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('a name is required before anything is sent', (tester) async {
    final client = FakePartnerClient(const []);
    await _pump(tester, client);

    await tester.tap(find.text('Save').first);
    await tester.pump();
    expect(find.text('Enter the organisation name.'), findsOneWidget);
    expect(client.saveCalls, isEmpty);
  });

  testWidgets('adding a partner sends the typed fields without a partner id', (tester) async {
    final client = FakePartnerClient(const []);
    await _pump(tester, client);

    await tester.enterText(
      find.widgetWithText(TextField, 'Organisation name'),
      'Gateway Immigration',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Hubs'),
      'LOS, abv ,',
    );
    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();

    final call = client.saveCalls.single;
    expect(call.partnerId, isNull);
    expect(call.fields['name'], 'Gateway Immigration');
    expect(call.fields['hubs'], ['LOS', 'abv']);
    expect(call.fields['category'], 'other');
    expect(call.fields['relationship'], 'partner');
    expect(call.fields.containsKey('status'), isFalse,
        reason: 'status is moved through the pipeline, never typed');
    expect(call.dataVerified, isFalse);
  });

  testWidgets('editing keeps the id and a server refusal stays on screen', (tester) async {
    final client = FakePartnerClient(const [])
      ..saveResult = const PartnerActionResult(ok: false, message: 'name is required');
    await _pump(
      tester,
      client,
      partner: Partner.fromMap('gateway', {'name': 'Gateway', 'status': 'negotiating'}),
    );

    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    expect(client.saveCalls.single.partnerId, 'gateway');
    expect(find.text('name is required'), findsOneWidget);
    expect(find.text('Save'), findsWidgets, reason: 'screen stays open to fix it');
  });

  final live = Partner.fromMap('gateway', {
    'name': 'Gateway',
    'status': 'active',
    'publicProfile': {'enabled': true, 'blurb': 'Visa help from Lagos.'},
  });

  testWidgets('staff editing a live partner do not send its public face', (tester) async {
    final client = FakePartnerClient(const []);
    await _pump(tester, client, partner: live);
    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    expect(client.saveCalls.single.fields.containsKey('publicProfile'), isFalse);
    expect(client.saveCalls.single.fields.containsKey('aiAccess'), isFalse);
  });

  testWidgets('a super admin editing a live partner sends the public face', (tester) async {
    final client = FakePartnerClient(const []);
    await _pump(tester, client, partner: live, isSuperAdmin: true);
    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();
    expect(
      client.saveCalls.single.fields['publicProfile'],
      containsPair('enabled', true),
    );
    expect(client.saveCalls.single.fields.containsKey('aiAccess'), isTrue);
  });

  testWidgets('contacts can be added and are sent trimmed', (tester) async {
    final client = FakePartnerClient(const []);
    await _pump(tester, client);

    await tester.enterText(find.widgetWithText(TextField, 'Organisation name'), 'Gateway');
    await tester.ensureVisible(find.text('Add contact'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add contact'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Email'), ' ada@gateway.example ');
    await tester.tap(find.text('Save').first);
    await tester.pumpAndSettle();

    final contacts = client.saveCalls.single.fields['contacts'] as List;
    expect((contacts.single as Map)['email'], 'ada@gateway.example');
  });
}
