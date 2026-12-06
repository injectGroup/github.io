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

/// Shared success / error / info / loading banner with Close (X).
class InlineNoticeBanner extends StatelessWidget {
  const InlineNoticeBanner({
    super.key,
    required this.notice,
    required this.onClose,
  });

  final InlineNotice notice;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    late final Color bg;
    late final Color fg;
    late final Color outline;
    late final Widget leading;

    switch (notice.kind) {
      case InlineNoticeKind.success:
        bg = scheme.primaryContainer.withValues(alpha: 0.45);
        fg = scheme.onPrimaryContainer;
        outline = scheme.primary;
        leading = AppIcon(
          GudgideIcon.verified,
          filled: true,
          size: 22,
          color: scheme.primary,
        );
      case InlineNoticeKind.error:
        bg = scheme.errorContainer.withValues(alpha: 0.55);
        fg = scheme.onErrorContainer;
        outline = scheme.error;
        leading = AppIcon(GudgideIcon.error, size: 22, color: scheme.error);
      case InlineNoticeKind.info:
        bg = scheme.surfaceContainerHighest.withValues(alpha: 0.85);
        fg = scheme.onSurface;
        outline = scheme.outline;
        leading = AppIcon(GudgideIcon.info, size: 22, color: scheme.primary);
      case InlineNoticeKind.loading:
        bg = scheme.surfaceContainerHighest.withValues(alpha: 0.7);
        fg = scheme.onSurface;
        outline = scheme.outlineVariant;
        leading = SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: scheme.primary,
          ),
        );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: outline.withValues(alpha: 0.85), width: 1.25),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: leading,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                notice.message,
                style: textTheme.titleSmall?.copyWith(color: fg),
              ),
            ),
            IconButton(
              tooltip: 'Close',
              visualDensity: VisualDensity.compact,
              onPressed: onClose,
              icon: AppIcon(GudgideIcon.close, size: 18, color: fg),
            ),
          ],
        ),
      ),
    );
  }
}
