import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/input_validators.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

void main() {
  testWidgets('error shows after leaving the field, success while typing',
      (tester) async {
    final controller = TextEditingController();
    final other = TextEditingController();
    addTearDown(controller.dispose);
    addTearDown(other.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              ValidatedTextField(
                controller: controller,
                label: 'Email',
                validator: InputValidators.email,
              ),
              TextField(controller: other),
            ],
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField).first, 'nope');
    await tester.pump();
    expect(find.textContaining('email'), findsNothing,
        reason: 'no red while the user is still typing');

    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    expect(find.byType(TextField), findsNWidgets(2));
    final error = tester
        .widget<TextField>(find.byType(TextField).first)
        .decoration!
        .errorText;
    expect(error, isNotNull);

    await tester.enterText(find.byType(TextField).first, 'ada@example.com');
    await tester.pump();
    final fixed = tester
        .widget<TextField>(find.byType(TextField).first)
        .decoration!;
    expect(fixed.errorText, isNull);
  });
}
