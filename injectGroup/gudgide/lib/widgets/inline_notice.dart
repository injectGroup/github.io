import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/inline_notice_manager.dart';

/// Renders the active notice for [slotId] — place this under the related field.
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
    return ListenableBuilder(
      listenable: mgr,
      builder: (context, _) {
        final notice = mgr.noticeFor(slotId);
        if (notice == null) return const SizedBox.shrink();
        return Padding(
          padding: padding,
          child: InlineNoticeBanner(
            notice: notice,
            onClose: () => mgr.clear(slotId),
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
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    late final Color bg;
    late final Color fg;
    late final Widget leading;

    switch (notice.kind) {
      case InlineNoticeKind.success:
        bg = scheme.primaryContainer.withValues(alpha: 0.55);
        fg = scheme.onPrimaryContainer;
        leading = AppIcon(GudgideIcon.verified, filled: true, size: 22, color: scheme.primary);
      case InlineNoticeKind.error:
        bg = scheme.errorContainer;
        fg = scheme.onErrorContainer;
        leading = AppIcon(GudgideIcon.error, size: 22, color: scheme.error);
      case InlineNoticeKind.info:
        bg = scheme.surfaceContainerHighest.withValues(alpha: 0.85);
        fg = scheme.onSurface;
        leading = AppIcon(GudgideIcon.info, size: 22, color: scheme.primary);
      case InlineNoticeKind.loading:
        bg = scheme.surfaceContainerHighest.withValues(alpha: 0.7);
        fg = scheme.onSurface;
        leading = SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: scheme.primary,
          ),
        );
    }

    return AnimatedOpacity(
      opacity: 1,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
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
                icon: AppIcon(GudgideIcon.close, size: 20, color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
