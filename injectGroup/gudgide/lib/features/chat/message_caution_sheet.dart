import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/services/moderation.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

/// Outcome of the pre-send caution gate.
enum MessageCautionOutcome {
  /// Member closed the panel or chose Edit — keep the draft in the composer.
  edit,

  /// Member accepted the risk and wants to continue the send path.
  sendAnyway,
}

/// Embeddable caution body — expand under the composer instead of a nested modal.
class MessageCautionPanel extends StatelessWidget {
  const MessageCautionPanel({
    super.key,
    required this.caution,
    required this.draft,
    required this.onOutcome,
  });

  final MessageCaution caution;
  final String draft;
  final ValueChanged<MessageCautionOutcome> onOutcome;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final errorFill = scheme.errorContainer;
    final onErrorFill = scheme.onErrorContainer;

    return Material(
      color: errorFill,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                  child: const AppIcon(GudgideIcon.warning, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        caution.title,
                        style: textTheme.titleSmall?.copyWith(
                          color: onErrorFill,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        caution.summary,
                        style: textTheme.bodySmall?.copyWith(
                          color: onErrorFill.withValues(alpha: 0.92),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final bullet in caution.ruleBullets.take(3))
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AppIcon(
                      GudgideIcon.shield,
                      size: 14,
                      color: scheme.error,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        bullet,
                        style: textTheme.bodySmall?.copyWith(
                          color: onErrorFill,
                          height: 1.3,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.error.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.error.withValues(alpha: 0.55),
                ),
              ),
              child: Text(
                draft,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: onErrorFill,
                  height: 1.3,
                ),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.surface,
                foregroundColor: GudGideColors.error,
              ),
              onPressed: () => onOutcome(MessageCautionOutcome.edit),
              child: const Text('Edit message'),
            ),
            const SizedBox(height: 6),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error, width: 1.5),
              ),
              onPressed: () => onOutcome(MessageCautionOutcome.sendAnyway),
              child: Text(
                caution.blocksAfterAcknowledge
                    ? 'Send anyway (still blocked)'
                    : 'Send anyway',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Red caution sheet shown before a risky community message is sent.
///
/// Prefer [MessageCautionPanel] expanded under the composer.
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
    final errorFill = scheme.errorContainer;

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
                MessageCautionPanel(
                  caution: caution,
                  draft: draft,
                  onOutcome: (outcome) => Navigator.of(context).pop(outcome),
                ),
              ],
            ),
          ),
          SizedBox(height: keyboardAwareGap(context)),
        ],
      ),
    );
  }
}
