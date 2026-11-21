import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/moderation.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

/// Outcome of the pre-send caution gate.
enum MessageCautionOutcome {
  /// Member closed the sheet or chose Edit — keep the draft in the composer.
  edit,

  /// Member accepted the risk and wants to continue the send path.
  sendAnyway,
}

/// Red caution sheet shown before a risky community message is sent.
///
/// Why: same modal-bottom-sheet pattern as [MemberCardSheet] / profile cards in
/// chat, but error-coloured so the review / strike / ban risk is unmistakable.
class MessageCautionSheet extends StatelessWidget {
  const MessageCautionSheet({
    super.key,
    required this.caution,
    required this.draft,
  });

  final MessageCaution caution;
  final String draft;

  static Future<MessageCautionOutcome> open(
    BuildContext context, {
    required MessageCaution caution,
    required String draft,
  }) async {
    final result = await showModalBottomSheet<MessageCautionOutcome>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final height = MediaQuery.sizeOf(ctx).height;
        return SizedBox(
          height: height * 0.78,
          child: MessageCautionSheet(caution: caution, draft: draft),
        );
      },
    );
    return result ?? MessageCautionOutcome.edit;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final errorFill = scheme.errorContainer;
    final onErrorFill = scheme.onErrorContainer;

    return Material(
      color: errorFill,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: scheme.surface,
            child: AppSheetHeader(
              title: 'Message warning',
              subtitle: 'Review before you send',
              onBack: () =>
                  Navigator.of(context).pop(MessageCautionOutcome.edit),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 22,
                      backgroundColor: scheme.error,
                      foregroundColor: scheme.onError,
                      child: const AppIcon(GudgideIcon.warning, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            caution.title,
                            style: textTheme.titleMedium?.copyWith(
                              color: onErrorFill,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            caution.summary,
                            style: textTheme.bodyMedium?.copyWith(
                              color: onErrorFill.withValues(alpha: 0.92),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Community rules',
                  style: textTheme.titleSmall?.copyWith(
                    color: onErrorFill,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                for (final bullet in caution.ruleBullets) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: AppIcon(
                            GudgideIcon.shield,
                            size: 16,
                            color: scheme.error,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            bullet,
                            style: textTheme.bodyMedium?.copyWith(
                              color: onErrorFill,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Your message',
                  style: textTheme.titleSmall?.copyWith(
                    color: onErrorFill,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.error.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: scheme.error.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Text(
                    draft,
                    style: textTheme.bodyMedium?.copyWith(
                      color: onErrorFill,
                      height: 1.35,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  caution.blocksAfterAcknowledge
                      ? 'Sending anyway will still be blocked. Edit to avoid a strike.'
                      : 'If you send anyway, your message will appear in a red bubble and may still be reviewed.',
                  style: textTheme.bodySmall?.copyWith(
                    color: onErrorFill.withValues(alpha: 0.85),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              keyboardAwareGap(context),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.surface,
                    foregroundColor: GudGideColors.error,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () =>
                      Navigator.of(context).pop(MessageCautionOutcome.edit),
                  child: const Text('Edit message'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: scheme.error,
                    side: BorderSide(color: scheme.error, width: 1.5),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  onPressed: () => Navigator.of(
                    context,
                  ).pop(MessageCautionOutcome.sendAnyway),
                  child: Text(
                    caution.blocksAfterAcknowledge
                        ? 'Send anyway (still blocked)'
                        : 'Send anyway',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
