import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/core/typography.dart';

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
