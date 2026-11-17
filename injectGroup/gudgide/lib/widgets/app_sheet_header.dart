import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';

/// Explicit Back/Close row for modal bottom sheets.
///
/// Why: drag handles alone are easy to miss on phone and web — members need a
/// clear control that pops back to Journey, Workspace, or Profile.
/// Glass icon buttons use native UIGlassEffect on iOS 26+ (frosted elsewhere).
class AppSheetHeader extends StatelessWidget {
  const AppSheetHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
  });

  final String title;
  final String? subtitle;

  /// Defaults to [Navigator.maybePop] when omitted.
  final VoidCallback? onBack;

  static const _glass = LiquidGlassStyle(
    nativeInterfaceStyle: LiquidGlassInterfaceStyle.theme,
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dismiss = onBack ?? () => Navigator.of(context).maybePop();

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Row(
        children: [
          LiquidGlassIconButton(
            size: 40,
            iconSize: 20,
            style: _glass,
            semanticLabel: 'Back',
            onPressed: dismiss,
            icon: AppIcon(GudgideIcon.back, color: scheme.onSurface),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (subtitle != null && subtitle!.trim().isNotEmpty)
                  Text(
                    subtitle!,
                    style: textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          LiquidGlassIconButton(
            size: 40,
            iconSize: 20,
            style: _glass,
            semanticLabel: 'Close',
            onPressed: dismiss,
            icon: AppIcon(GudgideIcon.close, color: scheme.onSurface),
          ),
        ],
      ),
    );
  }
}
