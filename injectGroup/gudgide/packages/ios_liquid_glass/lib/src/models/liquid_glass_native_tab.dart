import 'package:flutter/foundation.dart';

/// A single tab definition for the native iOS `UITabBarController` overlay
/// (see `LiquidGlassNativeTabShell`).
///
/// Unlike [LiquidGlassNavItem], the icon is rendered by UIKit, not Flutter.
/// Two icon sources are supported:
///
/// - **SF Symbols** — [systemImage] / [selectedSystemImage] names, e.g.
///   `'house'` / `'house.fill'`. Zero setup.
/// - **Custom PNG bytes** — [iconPngBytes] / [selectedIconPngBytes], for apps
///   with their own icon set. Rasterize your asset (SVG, font glyph,
///   anything) to a PNG at the size given by
///   `LiquidGlassTheme.nativeTabIconSize` and pass the bytes; they take
///   precedence over the SF Symbol names. Pre-tinted bytes are rendered
///   verbatim (`alwaysOriginal`).
@immutable
class LiquidGlassNativeTab {
  const LiquidGlassNativeTab({
    required this.title,
    this.systemImage,
    this.selectedSystemImage,
    this.iconPngBytes,
    this.selectedIconPngBytes,
    this.badge,
  }) : assert(
         systemImage != null || iconPngBytes != null,
         'Provide either an SF Symbol name or PNG icon bytes',
       );

  final String title;

  /// SF Symbol name for the unselected state, e.g. `'house'`.
  final String? systemImage;

  /// SF Symbol name for the selected state, e.g. `'house.fill'`. Falls back
  /// to [systemImage] when null.
  final String? selectedSystemImage;

  /// PNG-encoded icon for the unselected state. Takes precedence over
  /// [systemImage].
  final Uint8List? iconPngBytes;

  /// PNG-encoded icon for the selected state. Falls back to [iconPngBytes]
  /// when null.
  final Uint8List? selectedIconPngBytes;

  /// Badge shown on the tab (`UITabBarItem.badgeValue`), e.g. `'3'` or
  /// `'99+'`. Null hides the badge. Update it after install by calling
  /// `LiquidGlassNativeTabShell.configureTabs` with new tabs.
  final String? badge;

  Map<String, Object?> toChannelMap() => {
    'title': title,
    'systemImage': systemImage,
    'selectedSystemImage': selectedSystemImage ?? systemImage,
    'icon': iconPngBytes,
    'selectedIcon': selectedIconPngBytes ?? iconPngBytes,
    'badge': badge,
  };
}
