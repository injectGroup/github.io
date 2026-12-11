import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/core/typography.dart';
import 'package:material_ui/material_ui.dart';

double _contrastRatio(Color a, Color b) {
  final l1 = a.computeLuminance();
  final l2 = b.computeLuminance();
  final lighter = l1 > l2 ? l1 : l2;
  final darker = l1 > l2 ? l2 : l1;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  test('gudgide brand tokens match the design reference', () {
    expect(GudGideColors.primary, const Color(0xFF7B5800));
    expect(GudGideColors.secondary, const Color(0xFF6C5C3F));
    expect(GudGideColors.tertiary, const Color(0xFF4C6545));
    expect(GudGideColors.cream, const Color(0xFFF7F0E7));
    expect(GudGideColors.secondaryBackground, const Color(0xFF1E1B16));
    expect(GudGideColors.goldBright, const Color(0xFFB48307));
    expect(GudGideColors.error, const Color(0xFFBA1A1A));
  });

  test('general bot is gold in light and dark', () {
    expect(GudGideTheme.botFill(Brightness.light), GudGideColors.primary);
    expect(GudGideTheme.botFill(Brightness.dark), GudGideColors.goldBright);
  });

  test('agency bot uses theme info blue family', () {
    expect(GudGideColors.info, const Color(0xFF003049));
    expect(GudGideColors.infoBright, const Color(0xFF3F83A6));
    expect(GudGideTheme.agencyBotFill(Brightness.light), GudGideColors.info);
    expect(
      GudGideTheme.agencyBotFill(Brightness.dark),
      GudGideColors.infoBright,
    );
  });

  test('ThemeController cycles system → light → dark', () {
    final c = ThemeController();
    expect(c.mode, ThemeMode.system);
    c.cycle();
    expect(c.mode, ThemeMode.light);
    c.cycle();
    expect(c.mode, ThemeMode.dark);
    c.cycle();
    expect(c.mode, ThemeMode.system);
  });

  test('light and dark schemes fill brand roles (no Material purple defaults)', () {
    final light = GudGideTheme.lightScheme;
    final dark = GudGideTheme.darkScheme;

    expect(light.primary, GudGideColors.primary);
    expect(light.secondaryContainer, GudGideColors.secondaryContainerLight);
    expect(light.inverseSurface, GudGideColors.secondaryBackground);
    expect(light.surfaceTint, GudGideColors.primary);

    expect(dark.primary, GudGideColors.goldBright);
    expect(dark.secondaryContainer, GudGideColors.secondaryContainerDark);
    expect(dark.onSurfaceVariant, GudGideColors.darkMutedText);
    expect(dark.inversePrimary, GudGideColors.primary);
    expect(dark.surfaceTint, GudGideColors.goldBright);
  });

  test('chat bubble colors match avatar roles in both themes', () {
    final light = GudGideTheme.lightChat;
    final dark = GudGideTheme.darkChat;
    expect(light.aiBubble, GudGideColors.primary);
    expect(light.onAiBubble, GudGideColors.primaryBackground);
    expect(light.agencyBubble, GudGideColors.info);
    expect(light.onAgencyBubble, GudGideColors.primaryBackground);
    expect(light.userBubble, GudGideColors.primaryBackground);
    expect(light.onUserBubble, GudGideColors.primaryText);
    expect(dark.aiBubble, GudGideColors.goldBright);
    expect(dark.onAiBubble, GudGideColors.primaryBackground);
    expect(dark.agencyBubble, GudGideColors.infoBright);
    expect(dark.onAgencyBubble, GudGideColors.primaryBackground);
    expect(dark.userBubble, GudGideColors.primaryBackground);
    expect(dark.onUserBubble, GudGideColors.primaryText);
    expect(light.bubbleFor(agency: false), light.aiBubble);
    expect(light.bubbleFor(agency: true), light.agencyBubble);
  });

  test('phone-first type scale uses ~17pt body and roomy inputs', () {
    // Assert scale tokens (not ThemeData.light) — full theme pulls Google Fonts.
    expect(GudGideTypeScale.body, 17);
    expect(GudGideTypeScale.bodySmall, 15);
    expect(GudGideTypeScale.titleSmall, 15);
    expect(GudGideTypeScale.labelLarge, 15);
    expect(GudGideTypeScale.navLabel, 13);
    expect(GudGideTypeScale.appBarTitle, 22);
    expect(GudGideTypeScale.chipLabel, 15);
    expect(GudGideTypeScale.buttonVerticalPadding, 16);
    expect(
      GudGideTypeScale.inputContentPadding,
      const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    );
  });

  test('typography exposes distinct display, body, and label families', () {
    expect(
      GudGideTypography.primaryFamily(GudGideTypeRole.display),
      GudGideTypography.displayGoogleName,
    );
    expect(
      GudGideTypography.primaryFamily(GudGideTypeRole.body),
      GudGideTypography.bodyGoogleName,
    );
    expect(
      GudGideTypography.primaryFamily(GudGideTypeRole.label),
      GudGideTypography.labelGoogleName,
    );
    expect(
      {
        GudGideTypography.displayGoogleName,
        GudGideTypography.bodyGoogleName,
        GudGideTypography.labelGoogleName,
      },
      hasLength(3),
    );
    expect(GudGideTypography.webCssFontStack, contains('Inter'));
    expect(GudGideTypography.webCssFontStack, contains('Roboto'));
    expect(GudGideTypography.webCssFontStack, contains('Outfit'));
  });

  test('brandAccent follows ColorScheme.primary per brightness', () {
    expect(GudGideTheme.brandAccent(Brightness.light), GudGideColors.primary);
    expect(
      GudGideTheme.brandAccent(Brightness.dark),
      GudGideColors.goldBright,
    );
    expect(
      GudGideTheme.brandAccent(Brightness.dark),
      GudGideTheme.darkScheme.primary,
    );
    expect(
      GudGideTheme.brandAccent(Brightness.light),
      GudGideTheme.lightScheme.primary,
    );
  });

  test('isLightFill detects white customer bubbles', () {
    expect(GudGideTheme.isLightFill(GudGideColors.primaryBackground), isTrue);
    expect(GudGideTheme.isLightFill(GudGideColors.secondaryBackground), isFalse);
  });

  test('dark chrome text blend is stronger than light for card contrast', () {
    expect(GudGideChromeText.blendAlpha(Brightness.light), 0.42);
    expect(GudGideChromeText.blendAlpha(Brightness.dark), 0.88);

    // Why: assert the resolved dark chrome vs card fill clears ~WCAG AA body.
    final onVariant = GudGideTheme.darkScheme.onSurfaceVariant;
    final surface = GudGideTheme.darkScheme.surface;
    final card = GudGideTheme.darkScheme.surfaceContainerLowest;
    final chrome = Color.alphaBlend(
      onVariant.withValues(alpha: GudGideChromeText.blendAlpha(Brightness.dark)),
      surface,
    );
    expect(
      _contrastRatio(chrome, card),
      greaterThanOrEqualTo(4.5),
    );
    // Why: selected nav accent must clear darkSurface (light brown failed).
    expect(
      _contrastRatio(
        GudGideTheme.brandAccent(Brightness.dark),
        GudGideColors.darkSurface,
      ),
      greaterThanOrEqualTo(3.0),
    );
  });

  test('sheet header Back/Close contrast clears AA in light and dark', () {
    // Why: AppSheetHeader uses surfaceContainerHighest strip + onSurface glyphs
    // (and IconButton fill = surface). Gray glass previously washed dark mode.
    final dark = GudGideTheme.darkScheme;
    final light = GudGideTheme.lightScheme;
    expect(
      _contrastRatio(dark.onSurface, dark.surfaceContainerHighest),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(dark.onSurface, dark.surface),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(light.onSurface, light.surfaceContainerHighest),
      greaterThanOrEqualTo(4.5),
    );
    expect(
      _contrastRatio(dark.onSurfaceVariant, dark.surfaceContainerHighest),
      greaterThanOrEqualTo(4.5),
    );
  });

  testWidgets('forceLightSurface re-pairs onSurface under dark ambient theme',
      (tester) async {
    late Color onSurface;
    late Brightness brightness;
    await tester.pumpWidget(
      MaterialApp(
        theme: GudGideTheme.dark(),
        home: Builder(
          builder: (context) {
            return GudGideTheme.forceLightSurface(
              context: context,
              child: Builder(
                builder: (inner) {
                  final scheme = Theme.of(inner).colorScheme;
                  onSurface = scheme.onSurface;
                  brightness = Theme.of(inner).brightness;
                  return const SizedBox.shrink();
                },
              ),
            );
          },
        ),
      ),
    );
    expect(brightness, Brightness.light);
    expect(onSurface, GudGideColors.primaryText);
  });

  test('fallbacks include platform-similar native faces', () {
    final bodyFallbacks =
        GudGideTypography.fallbacksFor(GudGideTypeRole.body);
    final displayFallbacks =
        GudGideTypography.fallbacksFor(GudGideTypeRole.display);

    switch (defaultTargetPlatform) {
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        expect(bodyFallbacks, contains('.SF Pro Text'));
        expect(displayFallbacks, contains('.SF Pro Display'));
      case TargetPlatform.android:
      case TargetPlatform.fuchsia:
        expect(bodyFallbacks, contains('Roboto'));
        expect(bodyFallbacks, contains('Noto Sans'));
      case TargetPlatform.windows:
        expect(bodyFallbacks, contains('Segoe UI'));
      case TargetPlatform.linux:
        expect(bodyFallbacks, contains('Roboto'));
    }
  });
}
