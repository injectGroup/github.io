import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/between_stages.dart';
import 'package:gudgide/features/journey/guided/guided_path_ring.dart';
import 'package:gudgide/features/journey/guided/guided_session.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/journey/task_workspace_sheet.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Guided path v2 — Path + Host continuous scene (no Open-step interstitial).
class JourneyGuidedShell extends StatefulWidget {
  const JourneyGuidedShell({
    super.key,
    required this.session,
    required this.journeyService,
    this.relocationMilestones,
  });

  final SessionState session;
  final JourneyService journeyService;
  final Map<String, dynamic>? relocationMilestones;

  static Future<void> open(
    BuildContext context, {
    required SessionState session,
    required JourneyService journeyService,
    Map<String, dynamic>? relocationMilestones,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => JourneyGuidedShell(
          session: session,
          journeyService: journeyService,
          relocationMilestones: relocationMilestones,
        ),
      ),
    );
  }

  @override
  State<JourneyGuidedShell> createState() => _JourneyGuidedShellState();
}

class _JourneyGuidedShellState extends State<JourneyGuidedShell> {
  late List<GuidedBeat> _beats;
  var _index = 0;
  String? _celebrationTitle;
  var _embedEpoch = 0;
  var _stepCompletedHandled = false;

  SessionState get session => widget.session;

  @override
  void initState() {
    super.initState();
    _rebuildBeats(includeIntro: true);
  }

  bool get _isPlus =>
      isPlusMember(session.profile, roles: session.roles);

  void _rebuildBeats({required bool includeIntro}) {
    final progress = session.journey;
    if (progress == null) {
      _beats = const [];
      return;
    }
    _beats = buildGuidedBeats(
      progress: progress,
      isPlus: _isPlus,
      relocationMilestones: widget.relocationMilestones,
      includeIntro: includeIntro,
    );
    if (_index >= _beats.length) {
      _index = _beats.isEmpty ? 0 : _beats.length - 1;
    }
  }

  GuidedBeat? get _current =>
      _beats.isEmpty || _index < 0 || _index >= _beats.length
          ? null
          : _beats[_index];

  GuidedPathProgress? get _pathProgress {
    final progress = session.journey;
    if (progress == null) return null;
    return guidedPathProgressFor(progress);
  }

  Future<void> _switchToOverview() async {
    await widget.journeyService.setExperienceMode(
      session,
      JourneyExperienceMode.overview,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _goBackBeat() {
    if (_celebrationTitle != null) {
      setState(() => _celebrationTitle = null);
      return;
    }
    if (_index <= 0) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      _index -= 1;
      _stepCompletedHandled = false;
      _embedEpoch++;
    });
  }

  void _goNextBeat() {
    if (_index + 1 >= _beats.length) return;
    setState(() {
      _index += 1;
      _stepCompletedHandled = false;
      _embedEpoch++;
    });
  }

  void _advanceAfterCelebration() {
    setState(() {
      _celebrationTitle = null;
      _rebuildBeats(includeIntro: false);
      final nextTask = _beats.indexWhere((b) => b is GuidedTaskBeat);
      if (nextTask >= 0) {
        _index = nextTask;
      } else {
        final end = _beats.indexWhere(
          (b) => b is GuidedBetweenStagesBeat || b is GuidedStageClearBeat,
        );
        _index = end >= 0 ? end : (_beats.isEmpty ? 0 : _beats.length - 1);
      }
      _stepCompletedHandled = false;
      _embedEpoch++;
    });
  }

  void _onEmbeddedStepCompleted(bool ok) {
    if (!ok || _stepCompletedHandled) return;
    _stepCompletedHandled = true;
    final beat = _current;
    final title = beat is GuidedTaskBeat ? beat.title : 'Step';
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!reduceMotion) {
      unawaited(AppHaptics.success());
    }
    setState(() => _celebrationTitle = title);
  }

  void _onEmbeddedClose() {
    // Why: sheet close without verify — stay on this beat; remount so draft
    // state can reload. Map escape lives in chrome.
    if (_celebrationTitle != null) return;
    setState(() {
      _stepCompletedHandled = false;
      _embedEpoch++;
    });
  }

  JourneyTaskState? _taskFor(GuidedTaskBeat beat) {
    final progress = session.journey;
    if (progress == null) return null;
    for (final t in progress.tasks) {
      if (t.id == beat.taskId) return t;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final path = _pathProgress;
    final celebrating = _celebrationTitle != null;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _goBackBeat,
                    icon: const AppIcon(GudgideIcon.back),
                    tooltip: GudgideVoiceChrome.back,
                  ),
                  Expanded(
                    child: path == null
                        ? const SizedBox.shrink()
                        : GuidedPathRing(
                            progress: path,
                            reduceMotion: reduceMotion,
                          ),
                  ),
                  IconButton(
                    onPressed: _switchToOverview,
                    icon: const AppIcon(
                      GudgideIcon.navJourney,
                      forceSvg: true,
                    ),
                    tooltip: GudgideJourneyVoice.mapTooltip,
                  ),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: celebrating
                    ? _CelebrationBeat(
                        key: const ValueKey('celebrate'),
                        taskTitle: _celebrationTitle!,
                        reduceMotion: reduceMotion,
                        onContinue: _advanceAfterCelebration,
                      )
                    : KeyedSubtree(
                        key: ValueKey('beat-$_index-$_embedEpoch'),
                        child: _buildBeat(context, _current),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBeat(BuildContext context, GuidedBeat? beat) {
    if (beat == null) {
      return Center(
        child: TextButton(
          onPressed: _switchToOverview,
          child: const Text(GudgideJourneyVoice.switchToOverview),
        ),
      );
    }

    return switch (beat) {
      GuidedIntroBeat() => _HostBeat(
          title: GudgideJourneyVoice.guidedIntroTitle,
          body: GudgideJourneyVoice.guidedIntroBody,
          primaryLabel: GudgideJourneyVoice.guidedIntroContinue,
          onPrimary: _goNextBeat,
          emphasize: true,
        ),
      GuidedStageDoorBeat(:final title, :final body) => _HostBeat(
          title: title,
          body: body,
          primaryLabel: GudgideJourneyVoice.stageDoorContinue,
          onPrimary: _goNextBeat,
        ),
      GuidedTaskBeat() => _EmbeddedTaskBeat(
          session: session,
          journeyService: widget.journeyService,
          task: _taskFor(beat),
          embedEpoch: _embedEpoch,
          onEmbeddedClose: _onEmbeddedClose,
          onEmbeddedStepCompleted: _onEmbeddedStepCompleted,
        ),
      GuidedCelebrationBeat(:final taskTitle) => _CelebrationBeat(
          taskTitle: taskTitle,
          reduceMotion: MediaQuery.disableAnimationsOf(context),
          onContinue: _advanceAfterCelebration,
        ),
      GuidedPlusLockedBeat() => _HostBeat(
          title: GudgideJourneyVoice.plusLockedTitle,
          body: GudgideJourneyVoice.plusLockedBody,
          primaryLabel: GudgideJourneyVoice.plusLockedCta,
          onPrimary: () => PlanScreen.open(context, session),
          secondaryLabel: GudgideJourneyVoice.switchToOverview,
          onSecondary: _switchToOverview,
        ),
      GuidedComingSoonBeat() => _HostBeat(
          title: GudgideJourneyVoice.comingSoonTitle,
          body: GudgideJourneyVoice.comingSoonBody,
          primaryLabel: GudgideJourneyVoice.switchToOverview,
          onPrimary: _switchToOverview,
        ),
      GuidedBetweenStagesBeat() => _BetweenStagesBeat(
          session: session,
          journeyService: widget.journeyService,
          relocationMilestones: widget.relocationMilestones,
          onOverview: _switchToOverview,
        ),
      GuidedStageClearBeat() => _HostBeat(
          title: GudgideJourneyVoice.stageClearTitle,
          body: GudgideJourneyVoice.stageClearBody,
          primaryLabel: GudgideJourneyVoice.switchToOverview,
          onPrimary: _switchToOverview,
        ),
    };
  }
}

class _EmbeddedTaskBeat extends StatelessWidget {
  const _EmbeddedTaskBeat({
    required this.session,
    required this.journeyService,
    required this.task,
    required this.embedEpoch,
    required this.onEmbeddedClose,
    required this.onEmbeddedStepCompleted,
  });

  final SessionState session;
  final JourneyService journeyService;
  final JourneyTaskState? task;
  final int embedEpoch;
  final VoidCallback onEmbeddedClose;
  final ValueChanged<bool> onEmbeddedStepCompleted;

  @override
  Widget build(BuildContext context) {
    if (task == null) {
      return const Center(child: Text('This step is no longer open.'));
    }
    final progress = session.journey;
    final status = progress?.statusFor(task!.def.stageId);
    final isBackfill = status == JourneyStageUiStatus.skippedUnverified &&
        task!.def.kind != JourneyTaskKind.learn;

    // Why: companion is the beat — no Open-step host card.
    return SizedBox.expand(
      child: TaskWorkspaceSheet(
        key: ValueKey('embed-${task!.id}-$embedEpoch'),
        session: session,
        task: task!,
        journeyService: journeyService,
        isBackfill: isBackfill,
        embedded: true,
        hideSheetHeader: true,
        onEmbeddedClose: onEmbeddedClose,
        onEmbeddedStepCompleted: onEmbeddedStepCompleted,
      ),
    );
  }
}

class _CelebrationBeat extends StatelessWidget {
  const _CelebrationBeat({
    super.key,
    required this.taskTitle,
    required this.reduceMotion,
    required this.onContinue,
  });

  final String taskTitle;
  final bool reduceMotion;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(flex: 2),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduceMotion ? 1 : 0.86, end: 1),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 420),
            curve: Curves.easeOutBack,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Column(
              children: [
                AppIcon(
                  GudgideIcon.checkCircle,
                  size: 64,
                  color: scheme.primary,
                ),
                const SizedBox(height: 16),
                Text(
                  GudgideJourneyVoice.celebrationTitle,
                  textAlign: TextAlign.center,
                  style: GudGideChromeText.pageTitle(context),
                ),
                const SizedBox(height: 8),
                Text(
                  taskTitle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  GudgideJourneyVoice.celebrationBody,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
              ],
            ),
          ),
          const Spacer(flex: 3),
          FilledButton(
            onPressed: onContinue,
            child: const Text(GudgideJourneyVoice.celebrationContinue),
          ),
        ],
      ),
    );
  }
}

class _HostBeat extends StatelessWidget {
  const _HostBeat({
    required this.title,
    required this.body,
    required this.primaryLabel,
    required this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
    this.emphasize = false,
  });

  final String title;
  final String body;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(flex: 1),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduceMotion ? 1 : 0.92, end: 1),
            duration: reduceMotion
                ? Duration.zero
                : Duration(milliseconds: emphasize ? 480 : 320),
            curve: Curves.easeOutCubic,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Column(
              children: [
                BotAvatar(
                  shape: BotShape.circle,
                  size: emphasize ? 72 : 56,
                  animate: !reduceMotion,
                ),
                const SizedBox(height: 20),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GudGideChromeText.pageTitle(context),
                ),
                const SizedBox(height: 12),
                Text(
                  body,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge,
                ),
              ],
            ),
          ),
          const Spacer(flex: 2),
          FilledButton(
            onPressed: onPrimary,
            child: Text(primaryLabel),
          ),
          if (secondaryLabel != null && onSecondary != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onSecondary,
              child: Text(secondaryLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _BetweenStagesBeat extends StatelessWidget {
  const _BetweenStagesBeat({
    required this.session,
    required this.journeyService,
    required this.onOverview,
    this.relocationMilestones,
  });

  final SessionState session;
  final JourneyService journeyService;
  final Map<String, dynamic>? relocationMilestones;
  final VoidCallback onOverview;

  @override
  Widget build(BuildContext context) {
    final progress = session.journey;
    if (progress == null) {
      return const SizedBox.shrink();
    }
    final state = buildBetweenStagesState(
      progress: progress,
      relocationMilestones: relocationMilestones,
    );
    final theme = Theme.of(context);
    String? daysLine;
    if (state.daysUntilAct != null) {
      daysLine = state.daysUntilAct! >= 0
          ? GudgideJourneyVoice.betweenStagesDaysAhead.replaceFirst(
              '{days}',
              '${state.daysUntilAct}',
            )
          : GudgideJourneyVoice.betweenStagesDaysPast;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const BotAvatar(shape: BotShape.circle, size: 56),
          const SizedBox(height: 16),
          Text(
            GudgideJourneyVoice.betweenStagesTitle,
            style: GudGideChromeText.pageTitle(context),
          ),
          const SizedBox(height: 12),
          Text(
            GudgideJourneyVoice.betweenStagesBody,
            style: theme.textTheme.bodyLarge,
          ),
          if (state.openAct != null) ...[
            const SizedBox(height: 16),
            Text(
              '${GudgideJourneyVoice.betweenStagesOpenActPrefix} ${state.openAct!.label}',
              style: theme.textTheme.titleSmall,
            ),
            if (state.openAct!.targetWindow != null)
              Text(
                state.openAct!.targetWindow!,
                style: theme.textTheme.bodySmall,
              ),
            if (daysLine != null)
              Text(daysLine, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                unawaited(
                  journeyService.recordBetweenStagesEvent(
                    session,
                    eventType: 'between_stages_return',
                    status: state.openAct!.milestoneKey,
                  ),
                );
                TopNoticeMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      GudgideJourneyVoice.betweenStagesWorkspaceHint,
                    ),
                  ),
                );
              },
              child: const Text(
                GudgideJourneyVoice.betweenStagesReviewReminder,
              ),
            ),
          ],
          if (state.prepare != null) ...[
            const SizedBox(height: 16),
            Text(
              '${GudgideJourneyVoice.betweenStagesPreparePrefix} ${state.prepare!.title}',
              style: theme.textTheme.titleSmall,
            ),
            Text(
              GudgideJourneyVoice.betweenStagesPrepareHint,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () async {
                final progressNow = session.journey;
                if (progressNow == null) return;
                JourneyTaskState? task;
                for (final t in progressNow.tasks) {
                  if (t.id == state.prepare!.taskId) {
                    task = t;
                    break;
                  }
                }
                if (task == null) return;
                await TaskWorkspaceSheet.openFullscreen(
                  context,
                  session: session,
                  task: task,
                  journeyService: journeyService,
                );
              },
              child: const Text(GudgideJourneyVoice.betweenStagesPrepareCta),
            ),
          ],
          if ((state.peerTeaser ?? '').isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(state.peerTeaser!, style: theme.textTheme.bodySmall),
          ],
          const Spacer(),
          FilledButton(
            onPressed: onOverview,
            child: const Text(GudgideJourneyVoice.switchToOverview),
          ),
        ],
      ),
    );
  }
}
