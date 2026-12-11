import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Explicit Back/Close row for modal bottom sheets.
///
/// Why: drag handles alone are easy to miss on phone and web — members need a
/// clear control that pops back to Journey, Workspace, or Profile.
///
/// Why solid (not liquid glass): frosted glass in dark mode reads as mid-gray
/// with washed cream icons/title — below a usable contrast bar. Scheme
/// `surfaceContainerHighest` + `onSurface` keeps AA-clear Back/Close chrome.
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
    final iconColor = scheme.onSurface;
    final buttonStyle = IconButton.styleFrom(
      foregroundColor: iconColor,
      backgroundColor: scheme.surface,
      disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
      child: Material(
        color: scheme.surfaceContainerHighest,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: scheme.outline.withValues(alpha: 0.35),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Back',
                onPressed: dismiss,
                style: buttonStyle,
                icon: AppIcon(GudgideIcon.back, color: iconColor),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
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
                style: buttonStyle,
                icon: AppIcon(GudgideIcon.close, color: iconColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
