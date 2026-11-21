import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/icons/gudgide_icon_data.dart';

void main() {
  testWidgets('GudgideIcons font resolves', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Icon(GudgideIcons.home, size: 48, color: Colors.black),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final icon = tester.widget<Icon>(find.byIcon(GudgideIcons.home));
    expect(icon.icon!.fontFamily, 'GudgideIcons');
    // Render and ensure no exception
    expect(find.byType(Icon), findsOneWidget);
  });
}
