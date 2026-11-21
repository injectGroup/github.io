import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/admin/deletion_requests_panel.dart';

Map<String, dynamic> _row({
  String preference = 'phone',
  String phone = '+447700900123',
  DateTime? due,
  bool hasComplaint = false,
}) =>
    {
      'fullLegalName': 'Ada Lovelace',
      'email': 'ada@example.com',
      'phone': phone,
      'contactPreference': preference,
      'reasonLabel': 'It costs too much',
      'reasonDetail': 'Out of budget',
      'hasComplaint': hasComplaint,
      'priority': hasComplaint ? 'high' : 'normal',
      'requestedAt': Timestamp.fromDate(DateTime.utc(2026, 11, 20)),
      'dueAt': Timestamp.fromDate(due ?? DateTime.utc(2026, 12, 20)),
    };

void main() {
  test('a member who chose a call with a number is called', () {
    final entry = DeletionRequestEntry.fromMap('R1', _row());
    expect(entry.prefersPhone, isTrue);
    expect(entry.contactAction, 'Call +447700900123');
  });

  test('a member who chose email, or gave no number, is emailed', () {
    expect(
      DeletionRequestEntry.fromMap('R1', _row(preference: 'email'))
          .contactAction,
      'Email ada@example.com',
    );
    expect(
      DeletionRequestEntry.fromMap('R1', _row(phone: '')).contactAction,
      'Email ada@example.com',
    );
  });

  test('soonest deletion sorts first, undated last', () {
    final soon = DeletionRequestEntry.fromMap(
        'soon', _row(due: DateTime.utc(2026, 12, 1)));
    final late = DeletionRequestEntry.fromMap(
        'late', _row(due: DateTime.utc(2026, 12, 25)));
    final undated = DeletionRequestEntry.fromMap('none', {});
    final sorted = [undated, late, soon]..sort(DeletionRequestEntry.byUrgency);
    expect(sorted.map((e) => e.id), ['soon', 'late', 'none']);
  });

  test('legacy high priority without complaint stays normal orange', () {
    final entry = DeletionRequestEntry.fromMap('legacy', {
      ..._row(),
      'priority': 'high',
      'hasComplaint': false,
    });
    expect(entry.isComplaintPriority, isFalse);
    expect(entry.priority, 'normal');
  });

  test('complaint flag marks red priority', () {
    final entry = DeletionRequestEntry.fromMap('c1', _row(hasComplaint: true));
    expect(entry.isComplaintPriority, isTrue);
    expect(entry.priority, 'high');
  });

  testWidgets('panel lists open requests with action, reason and dates',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeletionRequestsPanel(
            requests: Stream.value([
              DeletionRequestEntry.fromMap('FDF8D0489F1C', {
                ..._row(),
                'uid': 'uid-ada',
              }),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Priority · Account deletion requests (1)'),
        findsOneWidget);
    expect(find.text('Normal deletion · priority'), findsOneWidget);
    expect(find.text('Ada Lovelace'), findsOneWidget);
    expect(find.text('Call +447700900123'), findsOneWidget);
    expect(find.text('Why: It costs too much'), findsOneWidget);
    expect(find.textContaining('deletes 2026-12-20'), findsOneWidget);
    expect(find.text('Mark contacted'), findsOneWidget);
    expect(find.text('Dismiss'), findsOneWidget);
    expect(find.text('Erase now'), findsOneWidget);
    expect(find.text('Convinced to stay'), findsNothing);
  });

  testWidgets('contacted row offers convinced to stay instead of mark contacted',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeletionRequestsPanel(
            requests: Stream.value([
              DeletionRequestEntry.fromMap('FDF8D0489F1C', {
                ..._row(),
                'uid': 'uid-ada',
                'staffContactedAt':
                    Timestamp.fromDate(DateTime.utc(2026, 11, 21)),
              }),
            ]),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Mark contacted'), findsNothing);
    expect(find.text('Convinced to stay'), findsOneWidget);
    expect(find.text('Dismiss'), findsOneWidget);
  });

  testWidgets('panel says so when nothing is open', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DeletionRequestsPanel(requests: Stream.value(const [])),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('No open deletion requests'), findsOneWidget);
  });
}
