import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/icons/gudgide_icons.dart';

/// Gudgide UI icon.
///
/// 3D clay PNGs (`assets/icons/ui3d/`) are for the liquid bottom menubar, plus
/// the chat send control ([GudgideIcon.send]). Everywhere else uses the
/// tintable monochrome pack (SVG / GudgideIcons font artwork).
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

  /// Why: clay 3D is menubar destinations + chat send (liquid-glass composer).
  static const Set<GudgideIcon> _clayPng = {
    GudgideIcon.navChat,
    GudgideIcon.navDiscover,
    GudgideIcon.navJourney,
    GudgideIcon.navWorkspace,
    GudgideIcon.navProfile,
    GudgideIcon.navAdmin,
    GudgideIcon.send,
  };

  String? _clayFileName() {
    if (forceSvg || !_clayPng.contains(icon)) return null;
    return switch (icon) {
      GudgideIcon.navChat => 'gg_nav_chat',
      GudgideIcon.navDiscover => 'gg_nav_discover',
      GudgideIcon.navJourney => 'gg_nav_journey',
      GudgideIcon.navWorkspace => 'gg_nav_workspace',
      // Why: v2 busts Image.asset cache and uses a bright-edge cutout with no
      // baked drop-shadow plate (prior African clay still shadowed on device).
      GudgideIcon.navProfile => 'gg_nav_profile_v2',
      GudgideIcon.navAdmin => 'gg_nav_admin',
      GudgideIcon.send => 'gg_send',
      _ => null,
    };
  }

  String? _clayPath(BuildContext context) {
    final file = _clayFileName();
    if (file == null) return null;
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
