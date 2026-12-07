import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/widgets/app_icon.dart';

/// Renders the active notice for [slotId] — place this under the related field.
///
/// Why: [AnimatedSize] expands and shrinks under the origin so success/error
/// does not jump the layout or vanish without a collapse.
class InlineNoticeHost extends StatelessWidget {
  const InlineNoticeHost({
    super.key,
    required this.slotId,
    this.manager,
    this.padding = const EdgeInsets.only(top: 12),
  });

  final String slotId;
  final InlineNoticeManager? manager;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final mgr = manager ?? InlineNoticeManager.instance;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 280);

    return ListenableBuilder(
      listenable: mgr,
      builder: (context, _) {
        final notice = mgr.noticeFor(slotId);
        return AnimatedSize(
          duration: duration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          clipBehavior: Clip.hardEdge,
          child: notice == null
              ? const SizedBox(width: double.infinity, height: 0)
              : Padding(
                  padding: padding,
                  child: InlineNoticeBanner(
                    notice: notice,
                    onClose: () => mgr.clear(slotId),
                  ),
                ),
        );
      },
    );
  }
}

/// Shared success / error / info / loading banner with optional Close (X).
class InlineNoticeBanner extends StatelessWidget {
  const InlineNoticeBanner({
    super.key,
    required this.notice,
    this.onClose,
  });

  final InlineNotice notice;

  /// When null, the banner stays put (no X) — used for standing gate notices.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final colors = inlineNoticeColors(scheme, notice.kind);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: colors.outline.withValues(alpha: 0.85),
          width: 1.25,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 10, onClose == null ? 12 : 4, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: _InlineNoticeLeading(kind: notice.kind, colors: colors),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                notice.message,
                style: textTheme.titleSmall?.copyWith(color: colors.foreground),
              ),
            ),
            if (onClose != null)
              IconButton(
                tooltip: 'Close',
                visualDensity: VisualDensity.compact,
                onPressed: onClose,
                icon: AppIcon(
                  GudgideIcon.close,
                  size: 18,
                  color: colors.foreground,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Colours shared by [InlineNoticeBanner] and top [SnackBar] gate notices.
@immutable
class InlineNoticeColors {
  const InlineNoticeColors({
    required this.background,
    required this.foreground,
    required this.outline,
  });

  final Color background;
  final Color foreground;
  final Color outline;
}

/// Why: Settings / Profile already use these tokens; Chat / Journey / Discover
/// gate snackbars must match so success and error stay readable on every guide.
InlineNoticeColors inlineNoticeColors(
  ColorScheme scheme,
  InlineNoticeKind kind,
) {
  switch (kind) {
    case InlineNoticeKind.success:
      return InlineNoticeColors(
        background: scheme.primaryContainer.withValues(alpha: 0.9),
        foreground: scheme.onPrimaryContainer,
        outline: scheme.primary,
      );
    case InlineNoticeKind.error:
      return InlineNoticeColors(
        background: scheme.errorContainer.withValues(alpha: 0.95),
        foreground: scheme.onErrorContainer,
        outline: scheme.error,
      );
    case InlineNoticeKind.info:
      return InlineNoticeColors(
        background: scheme.surfaceContainerHighest,
        foreground: scheme.onSurface,
        outline: scheme.outline,
      );
    case InlineNoticeKind.loading:
      return InlineNoticeColors(
        background: scheme.surfaceContainerHighest.withValues(alpha: 0.9),
        foreground: scheme.onSurface,
        outline: scheme.outlineVariant,
      );
  }
}

/// Top-notice [SnackBar] using the same success/error contrast as inline banners.
SnackBar inlineNoticeSnackBar(
  BuildContext context, {
  required String message,
  required InlineNoticeKind kind,
  Duration duration = const Duration(seconds: 7),
  SnackBarAction? action,
}) =>
    inlineNoticeSnackBarFromScheme(
      Theme.of(context).colorScheme,
      message: message,
      kind: kind,
      duration: duration,
      action: action,
    );

/// Same as [inlineNoticeSnackBar] when [ColorScheme] was captured before an await.
SnackBar inlineNoticeSnackBarFromScheme(
  ColorScheme scheme, {
  required String message,
  required InlineNoticeKind kind,
  Duration duration = const Duration(seconds: 7),
  SnackBarAction? action,
}) {
  final colors = inlineNoticeColors(scheme, kind);
  return SnackBar(
    duration: duration,
    backgroundColor: colors.background,
    content: Text(
      message,
      style: TextStyle(color: colors.foreground, fontWeight: FontWeight.w600),
    ),
    action: action == null
        ? null
        : SnackBarAction(
            label: action.label,
            textColor: action.textColor ?? colors.outline,
            onPressed: action.onPressed,
          ),
  );
}

class _InlineNoticeLeading extends StatelessWidget {
  const _InlineNoticeLeading({required this.kind, required this.colors});

  final InlineNoticeKind kind;
  final InlineNoticeColors colors;

  @override
  Widget build(BuildContext context) {
    switch (kind) {
      case InlineNoticeKind.success:
        return AppIcon(
          GudgideIcon.verified,
          filled: true,
          size: 22,
          color: colors.outline,
        );
      case InlineNoticeKind.error:
        // Why: gg_error is an X-in-circle; next to Close it looks like a second
        // dismiss control. Warning keeps the red tokens without the double-X.
        return AppIcon(GudgideIcon.warning, size: 22, color: colors.outline);
      case InlineNoticeKind.info:
        return AppIcon(GudgideIcon.info, size: 22, color: colors.outline);
      case InlineNoticeKind.loading:
        return SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: colors.outline,
          ),
        );
    }
  }
}
