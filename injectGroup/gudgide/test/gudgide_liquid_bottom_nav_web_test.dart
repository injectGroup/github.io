import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';
import 'package:gudgide/widgets/gudgide_liquid_bottom_nav.dart';

void main() {
  const theme = LiquidGlassTheme(
    barHorizontalMargin: 16,
    barOuterPaddingBottom: 12,
    barHeight: 64,
    liquidBarContentHeight: 52,
    activeIndicatorHeight: 48,
    iconSize: 26,
    activeColor: Color(0xFF8B6914),
  );

  List<LiquidGlassNavItem> sixTabs() => const [
        LiquidGlassNavItem(label: 'Chat', icon: Icon(Icons.chat_bubble_outline)),
        LiquidGlassNavItem(label: 'Discover', icon: Icon(Icons.explore_outlined)),
        LiquidGlassNavItem(label: 'Journey', icon: Icon(Icons.flag_outlined)),
        LiquidGlassNavItem(
          label: 'Workspace',
          icon: Icon(Icons.calendar_today_outlined),
        ),
        LiquidGlassNavItem(label: 'Profile', icon: Icon(Icons.person_outline)),
        LiquidGlassNavItem(label: 'Admin', icon: Icon(Icons.admin_panel_settings_outlined)),
      ];

  Future<void> pumpWebNav(
    WidgetTester tester, {
    required int currentIndex,
    required List<LiquidGlassNavItem> items,
    Size surface = const Size(390, 844),
  }) async {
    await tester.binding.setSurfaceSize(surface);
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: LiquidGlassThemeScope(
          theme: theme,
          child: Scaffold(
            body: GudgideLiquidBottomNav(
              items: items,
              currentIndex: currentIndex,
              onIndexChanged: (_) {},
              theme: theme,
              pillGrowHeight: 22,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'web/Skia path paints frosted selection inside stadium (not tall brick)',
    (tester) async {
      // Why: Flutter web always reports false; widget tests use Skia unless
      // Impeller is forced — skip when this host can run the Impeller path.
      if (ui.ImageFilter.isShaderFilterSupported) {
        return;
      }

      await pumpWebNav(tester, currentIndex: 1, items: sixTabs());

      expect(find.byType(BackdropFilter), findsAtLeastNWidgets(2));
      expect(find.text('Discover'), findsOneWidget);
      expect(find.text('Journey'), findsOneWidget);

      final pillFinder = find.byKey(GudgideLiquidBottomNav.webSelectionPillKey);
      expect(pillFinder, findsOneWidget);

      final pillSize = tester.getSize(pillFinder);
      final pillRect = tester.getRect(pillFinder);
      final navRect = tester.getRect(find.byType(GudgideLiquidBottomNav));

      // Inside the 64px stadium bar — never a grow overflow past the rim.
      expect(pillSize.height, lessThanOrEqualTo(theme.barHeight));
      expect(pillSize.height, greaterThan(40));

      // Not a tall portrait brick (legacy web used width ≤ 0.78×height).
      expect(
        pillSize.height / pillSize.width,
        lessThan(1.15),
        reason: 'selection must be stadium/oval fill, not a tall brick',
      );

      // Stadium corners: short-side radius ⇒ oval, not a soft square (r≈0.32).
      // Width should fill most of a 6-tab cell on a 390-wide phone.
      final barInnerWidth = 390 - theme.barHorizontalMargin * 2 - 8;
      final cellWidth = barInnerWidth / 6;
      expect(pillSize.width, greaterThan(cellWidth * 0.7));

      // Fully inside the nav overlay horizontally (clipped capsule).
      expect(pillRect.left, greaterThanOrEqualTo(navRect.left - 0.5));
      expect(pillRect.right, lessThanOrEqualTo(navRect.right + 0.5));
    },
  );

  testWidgets(
    'web selection slides to Chat and Admin without leaving the bar band',
    (tester) async {
      if (ui.ImageFilter.isShaderFilterSupported) {
        return;
      }

      await pumpWebNav(tester, currentIndex: 0, items: sixTabs());
      final chatPill = tester.getRect(
        find.byKey(GudgideLiquidBottomNav.webSelectionPillKey),
      );
      expect(chatPill.height, lessThanOrEqualTo(theme.barHeight));

      await pumpWebNav(tester, currentIndex: 5, items: sixTabs());
      final adminPill = tester.getRect(
        find.byKey(GudgideLiquidBottomNav.webSelectionPillKey),
      );
      expect(adminPill.height, lessThanOrEqualTo(theme.barHeight));
      expect(adminPill.left, greaterThan(chatPill.left));
      expect(
        adminPill.height / adminPill.width,
        lessThan(1.15),
        reason: 'Admin end-tab must stay stadium, not tall brick',
      );
    },
  );
}
