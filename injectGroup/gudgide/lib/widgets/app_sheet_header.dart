import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:ios_liquid_glass/ios_liquid_glass.dart';

/// Explicit Back/Close row for modal bottom sheets.
///
/// Why: drag handles alone are easy to miss on phone and web — members need a
/// clear control that pops back to Journey, Workspace, or Profile.
/// Glass is only the background strip; Gudgide [AppIcon]s stay as the glyphs.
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final dismiss = onBack ?? () => Navigator.of(context).maybePop();

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: LiquidGlassMaterial(
        borderRadius: 20,
        style: const LiquidGlassStyle(
          nativeInterfaceStyle: LiquidGlassInterfaceStyle.theme,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Back',
              onPressed: dismiss,
              icon: AppIcon(GudgideIcon.back, color: scheme.onSurface),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      // Why: glass strip can wash ambient styles — pin scheme
                      // onSurface so dark-mode thread headers stay solid.
                      color: scheme.onSurface,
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
            IconButton(
              tooltip: 'Close',
              onPressed: dismiss,
              icon: AppIcon(GudgideIcon.close, color: scheme.onSurface),
            ),
          ],
        ),
      ),
    );
  }
}
