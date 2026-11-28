import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/adaptive/adaptive.dart';
import 'package:gudgide/widgets/adaptive_two_pane.dart';

void main() {
  group('AdaptiveBreakpoints', () {
    test('maps compact / medium / expanded widths', () {
      expect(
        AdaptiveBreakpoints.ofWidth(390),
        AdaptiveBreakpoint.compact,
      );
      expect(
        AdaptiveBreakpoints.ofWidth(600),
        AdaptiveBreakpoint.medium,
      );
      expect(
        AdaptiveBreakpoints.ofWidth(839),
        AdaptiveBreakpoint.medium,
      );
      expect(
        AdaptiveBreakpoints.ofWidth(840),
        AdaptiveBreakpoint.expanded,
      );
    });
  });

  group('FoldingInfo', () {
    test('none when features empty', () {
      expect(FoldingInfo.fromFeatures(const []), FoldingInfo.none);
    });

    test('vertical hinge is separating', () {
      final info = FoldingInfo.fromFeatures([
        const DisplayFeature(
          bounds: Rect.fromLTWH(400, 0, 24, 800),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        ),
      ]);
      expect(info.hasSeparatingFeature, isTrue);
      expect(info.hasSeparatingVerticalHinge, isTrue);
      expect(info.hasSeparatingHorizontalHinge, isFalse);
    });

    test('half-opened horizontal fold is tabletop', () {
      final info = FoldingInfo.fromFeatures([
        const DisplayFeature(
          bounds: Rect.fromLTWH(0, 400, 800, 20),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ]);
      expect(info.isTabletop, isTrue);
      expect(info.isBook, isFalse);
    });

    test('half-opened vertical fold is book', () {
      final info = FoldingInfo.fromFeatures([
        const DisplayFeature(
          bounds: Rect.fromLTWH(400, 0, 20, 800),
          type: DisplayFeatureType.fold,
          state: DisplayFeatureState.postureHalfOpened,
        ),
      ]);
      expect(info.isBook, isTrue);
      expect(info.isTabletop, isFalse);
    });
  });

  group('AdaptiveWindow', () {
    test('rail on medium width', () {
      final w = AdaptiveWindow.from(size: const Size(700, 900));
      expect(w.useNavigationRail, isTrue);
      expect(w.useTwoPane, isFalse);
    });

    test('two pane on expanded width', () {
      final w = AdaptiveWindow.from(size: const Size(900, 700));
      expect(w.useNavigationRail, isTrue);
      expect(w.useTwoPane, isTrue);
      expect(w.isLandscapeAspect, isTrue);
    });

    test('rail on compact width with vertical hinge', () {
      final folding = FoldingInfo.fromFeatures([
        const DisplayFeature(
          bounds: Rect.fromLTWH(200, 0, 16, 800),
          type: DisplayFeatureType.hinge,
          state: DisplayFeatureState.postureFlat,
        ),
      ]);
      final w = AdaptiveWindow.from(
        size: const Size(420, 800),
        folding: folding,
      );
      expect(w.useNavigationRail, isTrue);
      expect(w.useTwoPane, isTrue);
    });
  });

  group('AdaptiveTwoPane', () {
    testWidgets('compact shows only start pane', (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(size: Size(390, 844)),
          child: MaterialApp(
            home: Scaffold(
              body: AdaptiveTwoPane(
                startPane: Text('start-only'),
                endPane: Text('end-hidden'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('start-only'), findsOneWidget);
      expect(find.text('end-hidden'), findsNothing);
    });

    testWidgets('expanded shows both panes', (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(size: Size(900, 700)),
          child: MaterialApp(
            home: Scaffold(
              body: AdaptiveTwoPane(
                startPane: Text('start-both'),
                endPane: Text('end-both'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('start-both'), findsOneWidget);
      expect(find.text('end-both'), findsOneWidget);
    });

    testWidgets('forceBoth shows end on compact', (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(size: Size(390, 844)),
          child: MaterialApp(
            home: Scaffold(
              body: AdaptiveTwoPane(
                forceBoth: true,
                startPane: Text('start-forced'),
                endPane: Text('end-forced'),
              ),
            ),
          ),
        ),
      );
      expect(find.text('start-forced'), findsOneWidget);
      expect(find.text('end-forced'), findsOneWidget);
    });
  });
}
