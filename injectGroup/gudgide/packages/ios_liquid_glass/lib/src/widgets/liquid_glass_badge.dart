import 'package:flutter/material.dart';

/// A notification badge for glass buttons: an unread dot or a count.
///
/// Pass it as `badge:` to [LiquidGlassIconButton], [LiquidGlassButton], or
/// a `LiquidGlassAction`. The button centers it on the glass rim, draws it
/// outside the glass clip, mirrors its placement in right-to-left layouts,
/// and appends [semanticLabel] to the button's accessibility label.
class LiquidGlassBadge extends StatelessWidget {
  /// An unread dot, [size] points across.
  const LiquidGlassBadge.dot({
    this.size = 10,
    this.color,
    this.borderColor,
    this.semanticLabel,
    super.key,
  }) : count = null,
       maxCount = 0,
       textColor = null,
       textStyle = null;

  /// A count pill, [size] points tall. Shows `maxCount+` above [maxCount]
  /// and nothing at all when [count] is zero or negative.
  const LiquidGlassBadge.count(
    int this.count, {
    this.maxCount = 99,
    this.size = 18,
    this.color,
    this.textColor,
    this.textStyle,
    this.borderColor,
    this.semanticLabel,
    super.key,
  });

  /// The iOS system red used when [color] is null.
  static const Color defaultColor = Color(0xFFFF3B30);

  /// The number shown, or null for a dot.
  final int? count;

  /// Largest number shown before switching to `maxCount+`.
  final int maxCount;

  /// Dot diameter, or pill height for counts.
  final double size;

  /// Badge fill; defaults to [defaultColor].
  final Color? color;

  /// Count text color; defaults to white.
  final Color? textColor;

  /// Merged into the count text style.
  final TextStyle? textStyle;

  /// Optional ring that separates the badge from a busy backdrop.
  final Color? borderColor;

  /// Read after the button's label. Counts default to the number shown;
  /// dots default to no label, so pass a localized one (e.g. "Unread").
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final count = this.count;
    if (count != null && count <= 0) return const SizedBox.shrink();

    final fill = color ?? defaultColor;
    final border = borderColor == null
        ? null
        : Border.all(
            color: borderColor!,
            width: 1.5,
            strokeAlign: BorderSide.strokeAlignOutside,
          );

    final Widget badge;
    var label = semanticLabel;
    if (count == null) {
      badge = Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: fill,
          shape: BoxShape.circle,
          border: border,
        ),
      );
    } else {
      final text = count > maxCount ? '$maxCount+' : '$count';
      label ??= text;
      badge = ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: size,
          minHeight: size,
          maxHeight: size,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(size / 2),
            border: border,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: size * 0.28),
            // Hug the number, not whatever space surrounds the badge.
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                text,
                maxLines: 1,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                  color: textColor ?? Colors.white,
                  fontSize: size * 0.65,
                  fontWeight: FontWeight.w600,
                  height: 1,
                ).merge(textStyle),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      label: label,
      child: ExcludeSemantics(child: badge),
    );
  }
}
