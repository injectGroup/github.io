import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/ai_resource_steps_store.dart';
import 'package:gudgide/widgets/ai_resource_steps.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('reopen restores reviewed checkmarks from prefs', (tester) async {
    const messageId = 'journey:task:https://www.gov.uk/student-visa';
    await AiResourceStepsStore.save(messageId, {
      'https://www.gov.uk/student-visa',
    });

    Future<void> pumpSheet() async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AiResourceSteps(
              messageId: messageId,
              citations: const [
                {
                  'title': 'Student visa',
                  'url': 'https://www.gov.uk/student-visa',
                },
                {
                  'title': 'English language',
                  'url': 'https://www.gov.uk/prove-english-language',
                },
              ],
              color: Colors.teal,
            ),
          ),
        ),
      );
      // Why: hydrate is async SharedPreferences; allow the restore frame.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    await pumpSheet();
    expect(find.text('Progress 1 of 2'), findsOneWidget);
    expect(find.text('Reviewed — tap to open again'), findsOneWidget);
    expect(find.text('Tap to open'), findsOneWidget);

    // Simulate leave: dispose the sheet, then reopen.
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pump();

    await pumpSheet();
    expect(find.text('Progress 1 of 2'), findsOneWidget);
    expect(find.text('Reviewed — tap to open again'), findsOneWidget);
  });

  testWidgets('toggling a check persists for the next open', (tester) async {
    const messageId = 'chat-msg-toggle';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiResourceSteps(
            messageId: messageId,
            citations: const [
              {
                'title': 'Housing rights',
                'url': 'https://www.gov.uk/private-renting',
              },
            ],
            color: Colors.indigo,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Tap to open'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('ai_resource_step_check_0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Reviewed — tap to open again'), findsOneWidget);
    expect(
      await AiResourceStepsStore.load(messageId),
      {'https://www.gov.uk/private-renting'},
    );
  });
}
