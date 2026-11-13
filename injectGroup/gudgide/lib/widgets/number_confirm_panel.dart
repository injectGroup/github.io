import 'package:flutter/material.dart';

/// Simulated check for phone / NIN / passport (no real external API yet).
enum NumberConfirmPhase { idle, verifying, confirmed, failed }

/// Loading → confirmed success strip used on number editors.
class NumberConfirmPanel extends StatelessWidget {
  const NumberConfirmPanel({
    super.key,
    required this.phase,
    required this.subjectLabel,
  });

  final NumberConfirmPhase phase;
  final String subjectLabel;

  @override
  Widget build(BuildContext context) {
    if (phase == NumberConfirmPhase.idle) {
      return const SizedBox.shrink();
    }

    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final Color bg;
    final Color fg;
    final Widget leading;
    final String message;

    switch (phase) {
      case NumberConfirmPhase.verifying:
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
        message = 'Checking your $subjectLabel…';
      case NumberConfirmPhase.confirmed:
        bg = scheme.primaryContainer.withValues(alpha: 0.55);
        fg = scheme.onPrimaryContainer;
        leading = Icon(Icons.verified, color: scheme.primary, size: 24);
        message = '$subjectLabel confirmed';
      case NumberConfirmPhase.failed:
        bg = scheme.errorContainer;
        fg = scheme.onErrorContainer;
        leading = Icon(Icons.error_outline, color: scheme.error, size: 24);
        message = 'Couldn’t confirm $subjectLabel';
      case NumberConfirmPhase.idle:
        return const SizedBox.shrink();
    }

    return AnimatedOpacity(
      opacity: 1,
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 280),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: textTheme.titleSmall?.copyWith(color: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Runs persist, then a short pretend-verify delay, then confirmed.
Future<NumberConfirmPhase> runSimulatedNumberConfirm({
  required Future<void> Function() persist,
  required bool Function() isMounted,
  required void Function(NumberConfirmPhase phase) onPhase,
  Duration verifyDelay = const Duration(milliseconds: 1600),
}) async {
  onPhase(NumberConfirmPhase.verifying);
  try {
    await persist();
    if (!isMounted()) return NumberConfirmPhase.verifying;
    await Future<void>.delayed(verifyDelay);
    if (!isMounted()) return NumberConfirmPhase.verifying;
    onPhase(NumberConfirmPhase.confirmed);
    return NumberConfirmPhase.confirmed;
  } catch (_) {
    if (isMounted()) onPhase(NumberConfirmPhase.failed);
    return NumberConfirmPhase.failed;
  }
}
