import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/top_notice.dart';

enum ChapterStageRailKind { past, present, future }

/// Interactive past / present / future stage chips for the Stages story lane.
class ChapterStageRail extends StatefulWidget {
  const ChapterStageRail({
    super.key,
    required this.progress,
    required this.focusStageId,
    required this.isPlus,
    required this.onSelectStage,
  });

  final JourneyProgress progress;
  final String focusStageId;
  final bool isPlus;

  /// Tap an unlocked stage → open that stage’s steps / content.
  final ValueChanged<String> onSelectStage;

  @override
  State<ChapterStageRail> createState() => _ChapterStageRailState();
}

class _ChapterStageRailState extends State<ChapterStageRail> {
  final _scroll = ScrollController();
  late final Map<String, GlobalKey> _chipKeys = {
    for (final s in JourneyCatalog.stages) s.id: GlobalKey(),
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
  }

  @override
  void didUpdateWidget(covariant ChapterStageRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusStageId != widget.focusStageId) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToFocus());
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToFocus() {
    final ctx = _chipKeys[widget.focusStageId]?.currentContext;
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      alignment: 0.35,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  ChapterStageRailKind _kindFor(JourneyStageDef stage) {
    final focus = JourneyCatalog.stageById(widget.focusStageId);
    if (stage.number < focus.number) return ChapterStageRailKind.past;
    if (stage.number > focus.number) return ChapterStageRailKind.future;
    return ChapterStageRailKind.present;
  }

  bool _isCompleted(String stageId) =>
      widget.progress.statusFor(stageId) == JourneyStageUiStatus.completed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 52,
      child: ListView.separated(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: JourneyCatalog.stages.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final stage = JourneyCatalog.stages[index];
          final kind = _kindFor(stage);
          final completed = _isCompleted(stage.id);
          final unlocked = journeyStageUnlockedFor(
            stageId: stage.id,
            isPlus: widget.isPlus,
          );
          final status = effectiveJourneyStageStatus(
            stored: widget.progress.statusFor(stage.id),
            stageId: stage.id,
            isPlus: widget.isPlus,
          );
          final selectable = unlocked &&
              status != JourneyStageUiStatus.comingSoon &&
              status != JourneyStageUiStatus.locked;
          final short = stage.title.split(' ').take(2).join(' ');

          Color bg;
          Color fg;
          FontWeight weight = FontWeight.w500;
          switch (kind) {
            case ChapterStageRailKind.past:
              bg = scheme.primaryContainer.withValues(alpha: 0.7);
              fg = scheme.onPrimaryContainer;
            case ChapterStageRailKind.present:
              bg = scheme.primary;
              fg = scheme.onPrimary;
              weight = FontWeight.w700;
            case ChapterStageRailKind.future:
              bg = scheme.surfaceContainerHighest.withValues(alpha: 0.55);
              fg = scheme.onSurfaceVariant;
          }

          return Semantics(
            key: _chipKeys[stage.id],
            button: true,
            selected: kind == ChapterStageRailKind.present,
            label: 'Stage ${stage.number} ${stage.title}',
            child: Material(
              color: bg,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  if (selectable) {
                    widget.onSelectStage(stage.id);
                    return;
                  }
                  TopNoticeMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        !unlocked
                            ? GudgideJourneyVoice.chaptersLockedPlusBody
                            : GudgideJourneyVoice.chaptersFutureLocked,
                      ),
                    ),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (completed || kind == ChapterStageRailKind.past)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: AppIcon(
                            GudgideIcon.checkCircle,
                            size: 16,
                            color: fg,
                          ),
                        ),
                      Text(
                        '${stage.number}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              color: fg,
                              fontWeight: weight,
                            ),
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 72),
                        child: Text(
                          short,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    color: fg,
                                    fontWeight: weight,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
