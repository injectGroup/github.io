import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

Future<({double gap, bool open})> _probe(
  WidgetTester tester, {
  required double keyboardHeight,
  double resting = 16,
}) async {
  late double gap;
  late bool open;
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(viewInsets: EdgeInsets.only(bottom: keyboardHeight)),
      child: Builder(
        builder: (context) {
          gap = keyboardAwareGap(context, resting: resting);
          open = isKeyboardOpen(context);
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  return (gap: gap, open: open);
}

void main() {
  testWidgets('keeps the resting gap while the keyboard is closed', (
    tester,
  ) async {
    final result = await _probe(tester, keyboardHeight: 0, resting: 24);
    expect(result.open, isFalse);
    expect(result.gap, 24);
  });

  testWidgets('drops to a small gap once the keyboard is open', (
    tester,
  ) async {
    final result = await _probe(tester, keyboardHeight: 300, resting: 24);
    expect(result.open, isTrue);
    expect(result.gap, 4);
  });
}
