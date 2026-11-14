import 'package:flutter/material.dart';

/// Titled foreground section card for primary tab shells (Profile, Journey, Discover).
///
/// Why: Keep one chrome recipe so shell screens stay legible and do not drift
/// back to a flat unsectioned stream. See `docs/design/shell-section-cards.md`.
class AppSectionCard extends StatelessWidget {
  const AppSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.bottomPadding = 8,
  });

  final String title;
  final Widget child;

  /// Inner bottom inset. Profile rows with ListTiles use 8; denser blocks may use 14.
  final double bottomPadding;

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
          padding: EdgeInsets.fromLTRB(16, 14, 16, bottomPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              child,
            ],
          ),
        ),
      ),
    );
  }
}
