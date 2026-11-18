import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/widgets/digit_code_edit_screen.dart';
import 'package:gudgide/widgets/digit_code_field.dart';

Widget _host(Widget child) => MaterialApp(home: child);

Finder _cell(int i) => find.byType(TextField).at(i);

bool _hasFocus(WidgetTester tester, int i) =>
    tester.widget<TextField>(_cell(i)).focusNode!.hasFocus;

Future<void> _type(WidgetTester tester, int i, String text) async {
  await tester.enterText(_cell(i), text);
  await tester.pump();
}

void main() {
  group('DigitCodeField', () {
    testWidgets('letters in a numeric cell are refused with a notice',
        (tester) async {
      var value = '';
      await tester.pumpWidget(
        _host(
          Scaffold(
            body: DigitCodeField(
              length: 4,
              value: value,
              onChanged: (v) => value = v,
            ),
          ),
        ),
      );

      await _type(tester, 0, 'a');
      await tester.pump();

      expect(value, isEmpty);
      expect(find.textContaining('Numbers only'), findsOneWidget);

      await _type(tester, 0, '7');
      expect(value, '7');
      expect(find.textContaining('Numbers only'), findsNothing);
    });

    testWidgets('emptying a cell moves the cursor back one cell',
        (tester) async {
      var value = '';
      await tester.pumpWidget(
        _host(
          Scaffold(
            body: DigitCodeField(
              length: 4,
              value: value,
              onChanged: (v) => value = v,
            ),
          ),
        ),
      );

      await _type(tester, 0, '1');
      await _type(tester, 1, '2');
      await _type(tester, 2, '3');
      expect(_hasFocus(tester, 3), isTrue);

      await _type(tester, 2, '');
      expect(value, '12');
      expect(_hasFocus(tester, 1), isTrue);

      await _type(tester, 1, '');
      expect(value, '1');
      expect(_hasFocus(tester, 0), isTrue);
    });
  });

  group('DigitCodeEditScreen', () {
    testWidgets('Confirm grays out after confirming until a cell is edited',
        (tester) async {
      var saves = 0;
      String? saved;
      await tester.pumpWidget(
        _host(
          DigitCodeEditScreen(
            title: 'NIN',
            subtitle: 'Your 4-digit test number',
            length: 4,
            initialValue: '',
            onSave: (v) async {
              saves++;
              saved = v;
            },
          ),
        ),
      );

      FilledButton button() => tester.widget<FilledButton>(
            find.byType(FilledButton),
          );

      // Incomplete number: nothing to confirm yet.
      expect(button().onPressed, isNull);

      for (var i = 0; i < 4; i++) {
        await _type(tester, i, '${i + 1}');
      }
      expect(button().onPressed, isNotNull);
      expect(find.text('Confirm'), findsOneWidget);

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(saves, 1);
      expect(saved, '1234');
      expect(button().onPressed, isNull);
      expect(find.text('Confirmed'), findsOneWidget);

      // Editing a cell re-arms the button.
      await _type(tester, 3, '9');
      expect(button().onPressed, isNotNull);
      expect(find.text('Confirm'), findsOneWidget);

      // Restoring the confirmed value grays it out again.
      await _type(tester, 3, '4');
      expect(button().onPressed, isNull);
    });

    testWidgets('a failed save does not gray the button', (tester) async {
      await tester.pumpWidget(
        _host(
          DigitCodeEditScreen(
            title: 'NIN',
            subtitle: 'Your 4-digit test number',
            length: 4,
            initialValue: '1234',
            onSave: (_) async => throw StateError('offline'),
          ),
        ),
      );

      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNotNull,
      );
    });
  });
}
