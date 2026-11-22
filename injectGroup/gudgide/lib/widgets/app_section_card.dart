import 'package:flutter/material.dart';
import 'package:gudgide/core/theme.dart';

/// Titled intro on the page background (no card chrome).
///
/// Why: Explanatory copy (Discover about-text, Journey overview) should sit on
/// the scaffold background; only actionable sections use [AppSectionCard].
/// See `docs/design/shell-section-cards.md`.
class AppSectionIntro extends StatelessWidget {
  const AppSectionIntro({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: GudGideChromeText.sectionTitle(context)),
          const SizedBox(height: 4),
          DefaultTextStyle.merge(
            style: GudGideChromeText.body(context),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Titled foreground section card for actionable blocks on primary tab shells.
///
/// Why: Keep one chrome recipe for interactive sections so shell screens stay
/// legible and do not drift back to a flat unsectioned stream.
/// See `docs/design/shell-section-cards.md`.
class AppSectionCard extends StatelessWidget {
  const AppSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.bottomPadding = 8,
    this.trailing,
  });

  final String title;
  final Widget child;

  /// Inner bottom inset. Profile rows with ListTiles use 8; denser blocks may use 14.
  final double bottomPadding;

  /// Optional header action (e.g. dismiss on help cards).
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Why: ListTiles paint ink on the nearest Material — a DecoratedBox color
    // above them hid splashes and tripped Flutter's ListTile assertion.
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 14, trailing == null ? 16 : 8, bottomPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: GudGideChromeText.sectionTitle(context),
                    ),
                  ),
                  if (trailing != null) trailing!,
                ],
              ),
              const SizedBox(height: 4),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
