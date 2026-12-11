import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/between_stages.dart';
import 'package:gudgide/features/journey/journey_guided_flow.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/journey/task_workspace_sheet.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Full-screen Guided path: intro → stage door → tasks → wait/clear.
class JourneyGuidedFlowScreen extends StatefulWidget {
  const JourneyGuidedFlowScreen({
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
        builder: (_) => JourneyGuidedFlowScreen(
          session: session,
          journeyService: journeyService,
          relocationMilestones: relocationMilestones,
        ),
      ),
    );
  }

  @override
  State<JourneyGuidedFlowScreen> createState() =>
      _JourneyGuidedFlowScreenState();
}

class _JourneyGuidedFlowScreenState extends State<JourneyGuidedFlowScreen> {
  late List<JourneyGuidedBeat> _beats;
  var _index = 0;
  var _openingTask = false;

  SessionState get session => widget.session;

  @override
  void initState() {
    super.initState();
    _rebuildBeats(includeIntro: true);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAutoOpenTask());
  }

  bool get _isPlus =>
      isPlusMember(session.profile, roles: session.roles);

  void _rebuildBeats({required bool includeIntro}) {
    final progress = session.journey;
    if (progress == null) {
      _beats = const [];
      return;
    }
    _beats = buildJourneyGuidedBeats(
      progress: progress,
      isPlus: _isPlus,
      relocationMilestones: widget.relocationMilestones,
      includeIntro: includeIntro,
    );
    if (_index >= _beats.length) {
      _index = _beats.isEmpty ? 0 : _beats.length - 1;
    }
  }

  JourneyGuidedBeat? get _current =>
      _beats.isEmpty || _index < 0 || _index >= _beats.length
          ? null
          : _beats[_index];

  Future<void> _switchToOverview() async {
    await widget.journeyService.setExperienceMode(
      session,
      JourneyExperienceMode.overview,
    );
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  void _goBackBeat() {
    if (_index <= 0) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() => _index -= 1);
  }

  void _goNextBeat() {
    if (_index + 1 >= _beats.length) return;
    setState(() => _index += 1);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeAutoOpenTask());
  }

  Future<void> _maybeAutoOpenTask() async {
    final beat = _current;
    if (beat == null || beat.kind != JourneyGuidedBeatKind.task) return;
    if (_openingTask) return;
    await _openCurrentTask();
  }

  Future<void> _openCurrentTask() async {
    final beat = _current;
    final progress = session.journey;
    if (beat == null ||
        beat.kind != JourneyGuidedBeatKind.task ||
        beat.taskId == null ||
        progress == null ||
        _openingTask) {
      return;
    }
    JourneyTaskState? task;
    for (final t in progress.tasks) {
      if (t.id == beat.taskId) {
        task = t;
        break;
      }
    }
    if (task == null) return;

    final status = progress.statusFor(task.def.stageId);
    final isBackfill = status == JourneyStageUiStatus.skippedUnverified &&
        task.def.kind != JourneyTaskKind.learn;

    _openingTask = true;
    try {
      final done = await TaskWorkspaceSheet.openFullscreen(
        context,
        session: session,
        task: task,
        journeyService: widget.journeyService,
        isBackfill: isBackfill,
      );
      if (!mounted) return;

      JourneyTaskState? refreshed;
      final after = session.journey;
      if (after != null) {
        for (final t in after.tasks) {
          if (t.id == beat.taskId) {
            refreshed = t;
            break;
          }
        }
      }
      final completed = done == true ||
          refreshed?.status == JourneyTaskStatus.verified ||
          refreshed?.status == JourneyTaskStatus.selfAttested;

      if (completed) {
        setState(() {
          _rebuildBeats(includeIntro: false);
          final nextTask = _beats.indexWhere(
            (b) => b.kind == JourneyGuidedBeatKind.task,
          );
          if (nextTask >= 0) {
            _index = nextTask;
          } else {
            final end = _beats.indexWhere(
              (b) =>
                  b.kind == JourneyGuidedBeatKind.betweenStages ||
                  b.kind == JourneyGuidedBeatKind.stageClear,
            );
            _index = end >= 0 ? end : (_beats.isEmpty ? 0 : _beats.length - 1);
          }
        });
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _maybeAutoOpenTask());
      }
    } finally {
      _openingTask = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final beat = _current;
    final theme = Theme.of(context);
    final stepLabel = _beats.isEmpty
        ? ''
        : 'Step ${_index + 1} of ${_beats.length}';

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _goBackBeat,
                    icon: const AppIcon(GudgideIcon.back),
                    tooltip: GudgideVoiceChrome.back,
                  ),
                  Expanded(
                    child: Text(
                      stepLabel,
                      textAlign: TextAlign.center,
                      style: GudGideChromeText.description(context),
                    ),
                  ),
                  TextButton(
                    onPressed: _switchToOverview,
                    child: Text(GudgideJourneyVoice.switchToOverview),
                  ),
                ],
              ),
            ),
            Expanded(
              child: beat == null
                  ? Center(
                      child: Text(
                        GudgideJourneyVoice.switchToOverview,
                        style: theme.textTheme.bodyLarge,
                      ),
                    )
                  : _buildBeat(context, beat),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBeat(BuildContext context, JourneyGuidedBeat beat) {
    switch (beat.kind) {
      case JourneyGuidedBeatKind.intro:
        return _HostBeat(
          title: beat.title,
          body: beat.body,
          primaryLabel: GudgideJourneyVoice.guidedIntroContinue,
          onPrimary: _goNextBeat,
        );
      case JourneyGuidedBeatKind.stageDoor:
        return _HostBeat(
          title: beat.title,
          body: beat.body,
          primaryLabel: GudgideJourneyVoice.stageDoorContinue,
          onPrimary: _goNextBeat,
        );
      case JourneyGuidedBeatKind.task:
        return _HostBeat(
          title: beat.title,
          body: GudgideJourneyVoice.taskBeatBody,
          primaryLabel: GudgideJourneyVoice.taskBeatOpen,
          onPrimary: _openCurrentTask,
        );
      case JourneyGuidedBeatKind.plusLocked:
        return _HostBeat(
          title: beat.title,
          body: beat.body,
          primaryLabel: GudgideJourneyVoice.plusLockedCta,
          onPrimary: () => PlanScreen.open(context, session),
          secondaryLabel: GudgideJourneyVoice.switchToOverview,
          onSecondary: _switchToOverview,
        );
      case JourneyGuidedBeatKind.comingSoon:
        return _HostBeat(
          title: beat.title,
          body: beat.body,
          primaryLabel: GudgideJourneyVoice.switchToOverview,
          onPrimary: _switchToOverview,
        );
      case JourneyGuidedBeatKind.betweenStages:
        return _BetweenStagesBeat(
          session: session,
          journeyService: widget.journeyService,
          relocationMilestones: widget.relocationMilestones,
          onOverview: _switchToOverview,
        );
      case JourneyGuidedBeatKind.stageClear:
        return _HostBeat(
          title: beat.title,
          body: beat.body,
          primaryLabel: GudgideJourneyVoice.switchToOverview,
          onPrimary: _switchToOverview,
        );
    }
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
  });

  final String title;
  final String body;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const BotAvatar(shape: BotShape.circle, size: 56),
          const SizedBox(height: 20),
          Text(title, style: GudGideChromeText.pageTitle(context)),
          const SizedBox(height: 12),
          Text(body, style: theme.textTheme.bodyLarge),
          const Spacer(),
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
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const BotAvatar(shape: BotShape.circle, size: 56),
          const SizedBox(height: 20),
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
