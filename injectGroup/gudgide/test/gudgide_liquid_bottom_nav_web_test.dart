import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';
import 'package:gudgide/widgets/gudgide_liquid_bottom_nav.dart';

void main() {
  testWidgets(
    'web/Skia path paints a frosted BackdropFilter selection pill',
    (tester) async {
      // Why: Flutter web always reports false; widget tests use Skia unless
      // Impeller is forced — skip when this host can run the Impeller path.
      if (ui.ImageFilter.isShaderFilterSupported) {
        return;
      }

      await tester.pumpWidget(
        MaterialApp(
          home: LiquidGlassThemeScope(
            theme: const LiquidGlassTheme(
              barHorizontalMargin: 16,
              barOuterPaddingBottom: 12,
              barHeight: 64,
            ),
            child: Scaffold(
              body: GudgideLiquidBottomNav(
                items: const [
                  LiquidGlassNavItem(
                    label: 'Chat',
                    icon: Icon(Icons.chat_bubble_outline),
                  ),
                  LiquidGlassNavItem(
                    label: 'Journey',
                    icon: Icon(Icons.flag_outlined),
                  ),
                  LiquidGlassNavItem(
                    label: 'Workspace',
                    icon: Icon(Icons.calendar_today_outlined),
                  ),
                ],
                currentIndex: 1,
                onIndexChanged: (_) {},
                theme: const LiquidGlassTheme(
                  barHorizontalMargin: 16,
                  barOuterPaddingBottom: 12,
                  barHeight: 64,
                  activeColor: Color(0xFF8B6914),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Bar lens + selection capsule both use BackdropFilter frosted glass.
      expect(find.byType(BackdropFilter), findsAtLeastNWidgets(2));
      expect(find.text('Journey'), findsOneWidget);
      expect(find.text('Workspace'), findsOneWidget);

      // Selection pill is a stadium capsule inside the bar — not a disk and
      // not a tall portrait oval that breaks the dock silhouette.
      final pill = tester.getSize(
        find
            .descendant(
              of: find.byType(GudgideLiquidBottomNav),
              matching: find.byType(ClipRRect),
            )
            .last,
      );
      expect(pill.width, greaterThan(0));
      expect(pill.height, greaterThan(0));
      expect(pill.width / pill.height, lessThan(1.35));
      expect(pill.height / pill.width, lessThan(1.35));
    },
  );
}
