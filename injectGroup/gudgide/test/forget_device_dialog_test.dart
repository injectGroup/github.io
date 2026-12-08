import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/settings/forget_device_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpLauncher(
  WidgetTester tester, {
  required String email,
  required List<bool> results,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(
            await confirmForgetThisDevice(context, email: email),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('names the account and says the member stays signed in', (
    tester,
  ) async {
    await _pumpLauncher(tester, email: 'ada@example.com', results: []);

    expect(find.text('Forget this device?'), findsOneWidget);
    expect(find.textContaining('ada@example.com'), findsOneWidget);
    expect(find.textContaining('You stay signed in'), findsOneWidget);
  });

  testWidgets('falls back to generic wording when no email is known', (
    tester,
  ) async {
    await _pumpLauncher(tester, email: '  ', results: []);

    expect(find.textContaining('stop remembering this account'), findsOneWidget);
  });

  testWidgets('confirm returns true', (tester) async {
    final results = <bool>[];
    await _pumpLauncher(tester, email: 'ada@example.com', results: results);

    await tester.tap(find.widgetWithText(FilledButton, 'Forget this device'));
    await tester.pumpAndSettle();

    expect(results, [true]);
  });

  testWidgets('cancel returns false', (tester) async {
    final results = <bool>[];
    await _pumpLauncher(tester, email: 'ada@example.com', results: results);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(results, [false]);
  });

  testWidgets('tapping outside the dialog returns false', (tester) async {
    final results = <bool>[];
    await _pumpLauncher(tester, email: 'ada@example.com', results: results);

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    expect(results, [false]);
  });
}
