import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/deletion_survey.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/settings/delete_account_screen.dart';
import 'package:gudgide/services/auth_service.dart';

/// Captures the survey; avoids touching Firebase.
class _FakeAuth implements AuthService {
  DeletionSurvey? lastSurvey;

  @override
  Future<Map<String, dynamic>> requestAccountDeletion({
    required SessionState session,
    required String password,
    DeletionSurvey? survey,
  }) async {
    lastSurvey = survey;
    return {'ok': true};
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

SessionState _session({String phoneUk = ''}) {
  final session = SessionState()..corridor = Corridor.uk;
  session.patchProfile(
    (p) => p.copyWith(email: 'ada@example.com', phoneUk: phoneUk),
  );
  return session;
}

Future<void> _pump(
  WidgetTester tester,
  SessionState session,
  _FakeAuth auth,
) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: DeleteAccountScreen(session: session, auth: auth)),
  );
}

FilledButton _confirmButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

void main() {
  testWidgets('delete stays disabled until a reason is chosen', (tester) async {
    await _pump(tester, _session(phoneUk: '+447700900123'), _FakeAuth());

    await tester.enterText(find.byType(TextField).last, 'password123');
    await tester.pump();
    expect(_confirmButton(tester).onPressed, isNull);

    await tester.tap(find.text('It costs too much'));
    await tester.pump();
    expect(_confirmButton(tester).onPressed, isNotNull);
  });

  testWidgets('a number on file is not asked for again, only its tail shown',
      (tester) async {
    await _pump(tester, _session(phoneUk: '+447700900123'), _FakeAuth());

    expect(find.textContaining('number ending 123'), findsOneWidget);
    expect(find.text('Phone number (+44)'), findsNothing);
  });

  testWidgets('no number on file asks for one before a call can be promised',
      (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, _session(), auth);

    await tester.tap(find.text('I got what I needed'));
    await tester.enterText(find.byType(TextField).last, 'password123');
    await tester.pump();
    expect(find.text('Phone number (+44)'), findsOneWidget);
    expect(_confirmButton(tester).onPressed, isNull,
        reason: 'call chosen but no number yet');

    // Field order: detail, phone, password.
    await tester.enterText(find.byType(TextField).at(1), '7700900123');
    await tester.pump();
    expect(_confirmButton(tester).onPressed, isNotNull);

    await tester.ensureVisible(find.text('Delete my account'));
    await tester.tap(find.text('Delete my account'));
    await tester.pumpAndSettle();

    final survey = auth.lastSurvey!;
    expect(survey.reason, DeletionReason.gotWhatINeeded);
    expect(survey.contactPreference, DeletionContactPreference.phone);
    expect(survey.phone, '+447700900123');
  });

  testWidgets('choosing email needs no phone number', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, _session(), auth);

    await tester.tap(find.text('It was hard to use'));
    await tester.pump();
    await tester.ensureVisible(find.text('Email me'));
    await tester.tap(find.text('Email me'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).last, 'password123');
    await tester.pump();

    expect(find.text('Phone number (+44)'), findsNothing);
    expect(_confirmButton(tester).onPressed, isNotNull);

    await tester.ensureVisible(find.text('Delete my account'));
    await tester.tap(find.text('Delete my account'));
    await tester.pumpAndSettle();

    expect(auth.lastSurvey!.contactPreference, DeletionContactPreference.email);
    expect(auth.lastSurvey!.phone, isEmpty);
    expect(auth.lastSurvey!.hasComplaint, isFalse);
  });

  testWidgets('complaint checkbox marks the deletion survey', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, _session(phoneUk: '+447700900123'), auth);

    await tester.tap(find.text('I had a poor support experience'));
    await tester.pump();
    await tester.ensureVisible(find.text('This includes a complaint'));
    await tester.tap(find.text('This includes a complaint'));
    await tester.enterText(find.byType(TextField).last, 'password123');
    await tester.pump();

    await tester.ensureVisible(find.text('Delete my account'));
    await tester.tap(find.text('Delete my account'));
    await tester.pumpAndSettle();

    expect(auth.lastSurvey!.hasComplaint, isTrue);
    expect(auth.lastSurvey!.reason, DeletionReason.poorSupport);
  });
}
