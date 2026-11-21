import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/ai_consent.dart';
import 'package:gudgide/services/ai_consent_store.dart';
import 'package:gudgide/services/rag_client.dart';
import 'package:gudgide/widgets/ai_consent_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('ensureAiConsent returns true when consent is already on file',
      (tester) async {
    final granted = AiConsentRecord(
      granted: true,
      version: aiConsentVersion,
      decidedAt: DateTime.utc(2026, 11, 19),
      synced: true,
    );
    SharedPreferences.setMockInitialValues({
      'ai_consent_record_v1': jsonEncode(granted.toJson()),
    });

    late bool result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                result = await ensureAiConsent(
                  context: context,
                  rag: RagClient(),
                );
              },
              child: const Text('Ask'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(find.text('AI guide permission'), findsNothing);
  });

  testWidgets('ensureAiConsent shows Agree dialog and persists yes',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final rag = RagClient();

    late bool result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                result = await ensureAiConsent(context: context, rag: rag);
              },
              child: const Text('Ask'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();

    expect(find.text('AI guide permission'), findsOneWidget);
    expect(find.textContaining('I need your agreement'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'I agree'));
    await tester.pumpAndSettle();

    expect(result, isTrue);
    expect(await rag.aiConsentGranted(), isTrue);
  });

  testWidgets('ensureAiConsent returns false when member declines',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final rag = RagClient();

    late bool result;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: ElevatedButton(
              onPressed: () async {
                result = await ensureAiConsent(context: context, rag: rag);
              },
              child: const Text('Ask'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Ask'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'I don’t agree'));
    await tester.pumpAndSettle();

    expect(result, isFalse);
    expect(await rag.aiConsentGranted(), isFalse);
  });
}
