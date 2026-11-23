import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/launch/brand_cold_start_screen.dart';
import 'package:gudgide/core/constants.dart';

void main() {
  testWidgets('hands-clasp cold start completes and shows wordmark', (tester) async {
    var done = false;
    await tester.pumpWidget(
      MaterialApp(
        home: BrandColdStartScreen(onComplete: () => done = true),
      ),
    );
    await tester.pump();
    expect(find.text(GudGideLegal.brand), findsOneWidget);
    expect(find.byType(Image), findsWidgets);
    await tester.pump(const Duration(milliseconds: 1700));
    await tester.pump();
    expect(done, isTrue);
  });

  testWidgets('reduced motion jumps to settle and completes', (tester) async {
    var done = false;
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: BrandColdStartScreen(onComplete: () => done = true),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(); // post-frame complete notify
    expect(done, isTrue);
    expect(find.text(GudGideLegal.brand), findsOneWidget);
  });
}
