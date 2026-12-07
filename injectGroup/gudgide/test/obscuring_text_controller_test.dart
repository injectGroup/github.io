import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/widgets/obscuring_text_controller.dart';

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('preferSoftPasswordObscure is true on phone OS, false on desktop', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(preferSoftPasswordObscure(), isTrue);

    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(preferSoftPasswordObscure(), isTrue);

    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(preferSoftPasswordObscure(), isFalse);

    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(preferSoftPasswordObscure(), isFalse);
  });

  testWidgets('soft obscure buildTextSpan paints bullets, keeps real text',
      (tester) async {
    final controller = ObscuringTextController(text: 'Ab#1');
    controller.applySoftObscure(true);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TextField(controller: controller),
        ),
      ),
    );

    expect(controller.text, 'Ab#1');
    expect(controller.softObscure, isTrue);
    expect(tester.widget<TextField>(find.byType(TextField)).obscureText, isFalse);

    final context = tester.element(find.byType(TextField));
    final masked = controller.buildTextSpan(
      context: context,
      style: const TextStyle(),
      withComposing: false,
    );
    expect(masked.toPlainText(), '••••');

    controller.applySoftObscure(false);
    final clear = controller.buildTextSpan(
      context: context,
      style: const TextStyle(),
      withComposing: false,
    );
    expect(clear.toPlainText(), 'Ab#1');
  });
}
