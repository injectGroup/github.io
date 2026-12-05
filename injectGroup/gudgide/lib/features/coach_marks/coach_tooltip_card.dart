import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/coach_marks/coach_tour_steps.dart';

/// Floating coach card — title, body, progress dots, Back / Skip / Next|Done.
class CoachTooltipCard extends StatelessWidget {
  const CoachTooltipCard({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.stepCount,
    required this.onBack,
    required this.onNext,
    required this.onSkip,
  });

  final CoachTourStep step;
  final int stepIndex;
  final int stepCount;
  final VoidCallback? onBack;
  final VoidCallback onNext;
  final VoidCallback onSkip;

  bool get _isLast => stepIndex >= stepCount - 1;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final titleRow = Row(
      children: [
        Expanded(
          child: Text(
            step.title,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
        ),
        TextButton(
          onPressed: onSkip,
          style: TextButton.styleFrom(
            foregroundColor: GudGideChromeText.color(context),
            visualDensity: VisualDensity.compact,
          ),
          child: const Text(GudgideVoiceChrome.skip),
        ),
      ],
    );

    final bodyBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          step.body,
          style: textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        if (step.features.isNotEmpty) ...[
          const SizedBox(height: 12),
          ...step.features.map(
            (feature) => Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: GudGideColors.goldBright,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      child: const SizedBox(width: 6, height: 6),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      feature,
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );

    final actionsRow = Row(
      children: [
        // Why: eight progress dots + Back/Got it can exceed a narrow card by
        // a sub-pixel and trip a RIGHT overflow; keep actions fixed, scroll dots.
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _ProgressDots(
              count: stepCount,
              index: stepIndex,
              active: scheme.primary,
              idle: scheme.outlineVariant,
            ),
          ),
        ),
        if (onBack != null)
          TextButton(
            onPressed: onBack,
            child: const Text(GudgideVoiceChrome.back),
          ),
        const SizedBox(width: 4),
        FilledButton(
          onPressed: onNext,
          child: Text(
            _isLast ? GudgideVoiceChrome.done : GudgideVoiceChrome.next,
          ),
        ),
      ],
    );

    // Why: parent [ConstrainedBox] may leave a tight maxHeight above the hole.
    // Flexible(loose) shrink-wraps when short and scrolls the body when tall so
    // the action row never RenderFlex-overflows (was BOTTOM OVERFLOWED BY 7px).
    return Material(
      color: scheme.surfaceContainerHigh,
      elevation: 6,
      shadowColor: scheme.shadow.withValues(alpha: 0.28),
      surfaceTintColor: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            titleRow,
            const SizedBox(height: 6),
            Flexible(
              fit: FlexFit.loose,
              child: SingleChildScrollView(child: bodyBlock),
            ),
            const SizedBox(height: 14),
            actionsRow,
          ],
        ),
      ),
    );
  }
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({
    required this.count,
    required this.index,
    required this.active,
    required this.idle,
  });

  final int count;
  final int index;
  final Color active;
  final Color idle;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(count, (i) {
        final on = i == index;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.only(right: 5),
          width: on ? 16 : 7,
          height: 7,
          decoration: BoxDecoration(
            color: on ? active : idle,
            borderRadius: BorderRadius.circular(4),
          ),
        );
      }),
    );
  }
}
