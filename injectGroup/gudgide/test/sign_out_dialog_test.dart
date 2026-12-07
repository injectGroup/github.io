import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/settings/sign_out_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pumpLauncher(
  WidgetTester tester, {
  required List<bool> results,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => results.add(await confirmSignOut(context)),
          child: const Text('open'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('asks if the user is sure they want to sign out', (tester) async {
    await _pumpLauncher(tester, results: []);

    expect(find.text('Sign out?'), findsOneWidget);
    expect(
      find.textContaining('Are you sure you want to sign out?'),
      findsOneWidget,
    );
  });

  testWidgets('confirm returns true', (tester) async {
    final results = <bool>[];
    await _pumpLauncher(tester, results: results);

    await tester.tap(find.widgetWithText(FilledButton, 'Sign out'));
    await tester.pumpAndSettle();

    expect(results, [true]);
  });

  testWidgets('cancel returns false', (tester) async {
    final results = <bool>[];
    await _pumpLauncher(tester, results: results);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(results, [false]);
  });

  testWidgets('tapping outside the dialog returns false', (tester) async {
    final results = <bool>[];
    await _pumpLauncher(tester, results: results);

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();

    expect(results, [false]);
  });
}
