import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/icons/gudgide_icons.dart';

/// Gudgide UI icon.
///
/// Prefer 3D clay PNG when available (`assets/icons/ui3d/`) so chrome matches
/// the brand reference. Fall back to tintable monochrome SVG.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.icon, {
    super.key,
    this.size = 24,
    this.color,
    this.filled = false,
    this.semanticLabel,
    this.forceSvg = false,
  });

  final GudgideIcon icon;
  final double size;
  final Color? color;
  final bool filled;
  final String? semanticLabel;

  /// Force monochrome SVG (e.g. when a parent must tint).
  final bool forceSvg;

  static const Set<GudgideIcon> _clayPng = {
    GudgideIcon.navChat,
    GudgideIcon.navDiscover,
    GudgideIcon.navJourney,
    GudgideIcon.navWorkspace,
    GudgideIcon.navProfile,
    GudgideIcon.navAdmin,
    GudgideIcon.user,
    GudgideIcon.send,
    GudgideIcon.search,
    GudgideIcon.settings,
    GudgideIcon.aiSparkle,
  };

  String? _clayFileName() {
    if (forceSvg || !_clayPng.contains(icon)) return null;
    return switch (icon) {
      GudgideIcon.navChat => 'gg_nav_chat',
      GudgideIcon.navDiscover => 'gg_nav_discover',
      GudgideIcon.navJourney => 'gg_nav_journey',
      GudgideIcon.navWorkspace => 'gg_nav_workspace',
      GudgideIcon.navProfile => 'gg_nav_profile',
      GudgideIcon.navAdmin => 'gg_nav_admin',
      // Why: empty-photo / person slots use the African clay bust, not flat silhouette.
      GudgideIcon.user => 'gg_default_profile',
      GudgideIcon.send => 'gg_send',
      GudgideIcon.search => 'gg_search',
      GudgideIcon.settings => 'gg_settings',
      GudgideIcon.aiSparkle => 'gg_ai_sparkle',
      _ => null,
    };
  }

  String? _clayPath(BuildContext context) {
    final file = _clayFileName();
    if (file == null) return null;
    // ai_sparkle lives in brand pack
    if (icon == GudgideIcon.aiSparkle) {
      return 'assets/icons/brand/png/2x/$file.png';
    }
    // Why: always-2x looked soft on 3x phones (Pro Max); pick by DPR.
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final folder = dpr >= 2.75 ? '3x' : dpr >= 1.5 ? '2x' : '1x';
    return 'assets/icons/ui3d/png/$folder/$file.png';
  }

  @override
  Widget build(BuildContext context) {
    final clay = _clayPath(context);
    if (clay != null) {
      // Why: 3D clay assets are pre-colored; do not ColorFilter-tint them.
      final px = (size * MediaQuery.devicePixelRatioOf(context)).round();
      return Image.asset(
        clay,
        width: size,
        height: size,
        cacheWidth: px,
        cacheHeight: px,
        filterQuality: FilterQuality.high,
        semanticLabel: semanticLabel,
        errorBuilder: (context, error, stackTrace) => _svg(context),
      );
    }
    return _svg(context);
  }

  Widget _svg(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final resolvedColor =
        color ?? iconTheme.color ?? DefaultTextStyle.of(context).style.color;
    return SvgPicture.asset(
      icon.assetPath(filled: filled),
      width: size,
      height: size,
      colorFilter: resolvedColor == null
          ? null
          : ColorFilter.mode(resolvedColor, BlendMode.srcIn),
      semanticsLabel: semanticLabel,
    );
  }
}

/// Pre-colored brand / feature icon (PNG). Does not apply theme tint.
class AppBrandIcon extends StatelessWidget {
  const AppBrandIcon(
    this.icon, {
    super.key,
    this.size = 48,
    this.semanticLabel,
  });

  final GudgideBrandIcon icon;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      icon.assetPath,
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: semanticLabel,
      errorBuilder: (context, error, stackTrace) {
        return SvgPicture.asset(
          icon.flatSvgPath,
          width: size,
          height: size,
          semanticsLabel: semanticLabel,
        );
      },
    );
  }
}
