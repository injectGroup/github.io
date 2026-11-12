import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/core/typography.dart';

void main() {
  test('GudGuide brand tokens match the design reference', () {
    expect(GudGuideColors.primary, const Color(0xFF7B5800));
    expect(GudGuideColors.secondary, const Color(0xFF6C5C3F));
    expect(GudGuideColors.tertiary, const Color(0xFF4C6545));
    expect(GudGuideColors.cream, const Color(0xFFF7F0E7));
    expect(GudGuideColors.secondaryBackground, const Color(0xFF1E1B16));
    expect(GudGuideColors.goldBright, const Color(0xFFB48307));
    expect(GudGuideColors.error, const Color(0xFFBA1A1A));
  });

  test('bot colors flip for dark contrast', () {
    expect(GudGuideTheme.botFill(Brightness.light), GudGuideColors.tertiary);
    expect(GudGuideTheme.botFill(Brightness.dark), GudGuideColors.goldBright);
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

  test('typography exposes distinct display, body, and label families', () {
    expect(
      GudGuideTypography.primaryFamily(GudGuideTypeRole.display),
      GudGuideTypography.displayGoogleName,
    );
    expect(
      GudGuideTypography.primaryFamily(GudGuideTypeRole.body),
      GudGuideTypography.bodyGoogleName,
    );
    expect(
      GudGuideTypography.primaryFamily(GudGuideTypeRole.label),
      GudGuideTypography.labelGoogleName,
    );
    expect(
      {
        GudGuideTypography.displayGoogleName,
        GudGuideTypography.bodyGoogleName,
        GudGuideTypography.labelGoogleName,
      },
      hasLength(3),
    );
    expect(GudGuideTypography.webCssFontStack, contains('Inter'));
    expect(GudGuideTypography.webCssFontStack, contains('Roboto'));
    expect(GudGuideTypography.webCssFontStack, contains('Outfit'));
  });

  test('fallbacks include platform-similar native faces', () {
    final bodyFallbacks =
        GudGuideTypography.fallbacksFor(GudGuideTypeRole.body);
    final displayFallbacks =
        GudGuideTypography.fallbacksFor(GudGuideTypeRole.display);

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
