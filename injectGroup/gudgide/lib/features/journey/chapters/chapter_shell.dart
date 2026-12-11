import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/app_haptics.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/between_stages.dart';
import 'package:gudgide/features/journey/chapters/chapter_beat.dart';
import 'package:gudgide/features/journey/chapters/chapter_script.dart';
import 'package:gudgide/features/journey/chapters/chapters_cursor.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/journey/stage_congrats_sheet.dart';
import 'package:gudgide/features/journey/task_workspace_sheet.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Journey Chapters v3 — Overview-native story lane (JRN-002).
///
/// Why: story frames work; [TaskWorkspaceSheet] is the only work surface.
class ChapterShell extends StatefulWidget {
  const ChapterShell({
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
        builder: (_) => ChapterShell(
          session: session,
          journeyService: journeyService,
          relocationMilestones: relocationMilestones,
        ),
      ),
    );
  }

  @override
  State<ChapterShell> createState() => _ChapterShellState();
}

class _ChapterShellState extends State<ChapterShell> {
  /// 0 = B1 welcome, 1 = B2 arrival (local only until bootstrap persists).
  var _bootstrapStep = 0;
  ChapterBeat? _beat;
  Timer? _autoStart;
  var _openingTask = false;
  var _loggedBeat = '';

  SessionState get session => widget.session;

  bool get _isPlus =>
      isPlusMember(session.profile, roles: session.roles);

  ChaptersCursor? get _cursor =>
      ChaptersCursor.fromFirestore(session.journey?.chaptersCursor);

  @override
  void initState() {
    super.initState();
    final progress = session.journey;
    if (progress != null) {
      _beat = resolveChapterBeat(
        progress: progress,
        isPlus: _isPlus,
        chaptersBootstrapped: progress.chaptersBootstrapped,
        cursor: _cursor,
        relocationMilestones: widget.relocationMilestones,
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scheduleAutoStartIfNeeded();
      _logBeatViewed();
    });
  }

  @override
  void dispose() {
    _autoStart?.cancel();
    super.dispose();
  }

  void _resolve() {
    final progress = session.journey;
    if (progress == null) {
      _beat = null;
      return;
    }
    _beat = resolveChapterBeat(
      progress: progress,
      isPlus: _isPlus,
      chaptersBootstrapped: progress.chaptersBootstrapped,
      cursor: _cursor,
      relocationMilestones: widget.relocationMilestones,
    );
    _scheduleAutoStartIfNeeded();
    _logBeatViewed();
  }

  void _refresh() {
    setState(_resolve);
  }

  void _logBeatViewed() {
    final beat = _beat;
    if (beat == null) return;
    final key = chapterBeatTypeName(beat);
    if (key == _loggedBeat) return;
    _loggedBeat = key;
    unawaited(
      widget.journeyService.recordChapterFunnelEvent(
        session,
        eventType: 'chapter_beat_viewed',
        status: key,
        taskId: beat is TaskCueBeat
            ? beat.taskId
            : beat is RevisionBeat
                ? beat.taskId
                : null,
      ),
    );
  }

  void _closeToOverview() {
    _autoStart?.cancel();
    Navigator.of(context).maybePop();
  }

  void _scheduleAutoStartIfNeeded() {
    _autoStart?.cancel();
    final beat = _beat;
    if (beat is! TaskCueBeat) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) return;
    _autoStart = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      if (_beat is TaskCueBeat) {
        unawaited(
          widget.journeyService.recordChapterFunnelEvent(
            session,
            eventType: 'chapter_skipped',
            status: 'auto_start_5s',
            taskId: (beat).taskId,
          ),
        );
        unawaited(_openTask(beat));
      }
    });
  }

  Future<void> _finishBootstrap() async {
    await widget.journeyService.setChaptersBootstrapped(session);
    final stageId = session.journey?.activeStageId ?? 'stage-1';
    await widget.journeyService.setChaptersCursor(
      session,
      stageId: stageId,
    );
    if (!mounted) return;
    _refresh();
  }

  Future<void> _enterStage(StageIntroBeat beat) async {
    await widget.journeyService.setChaptersCursor(
      session,
      stageId: beat.stageId,
      lastCompletedTaskId: ChaptersCursor.kChaptersIntroAck,
    );
    unawaited(
      widget.journeyService.recordChapterFunnelEvent(
        session,
        eventType: 'chapter_advanced',
        status: 'stage_intro→task_cue',
      ),
    );
    if (!mounted) return;
    _refresh();
  }

  JourneyTaskState? _findTask(String taskId) {
    final progress = session.journey;
    if (progress == null) return null;
    for (final t in progress.tasks) {
      if (t.id == taskId) return t;
    }
    return null;
  }

  bool _taskCompleted(JourneyTaskState? task) {
    if (task == null) return false;
    return task.status == JourneyTaskStatus.verified ||
        task.status == JourneyTaskStatus.selfAttested;
  }

  Future<void> _openTask(TaskCueBeat beat) async {
    if (_openingTask) return;
    final task = _findTask(beat.taskId);
    if (task == null) return;
    final progress = session.journey;
    if (progress == null) return;

    final status = progress.statusFor(task.def.stageId);
    final isBackfill = status == JourneyStageUiStatus.skippedUnverified &&
        task.def.kind != JourneyTaskKind.learn;

    _autoStart?.cancel();
    _openingTask = true;
    unawaited(
      widget.journeyService.recordChapterFunnelEvent(
        session,
        eventType: 'chapter_task_started',
        status: 'open',
        taskId: beat.taskId,
      ),
    );
    try {
      final done = await TaskWorkspaceSheet.openFullscreen(
        context,
        session: session,
        task: task,
        journeyService: widget.journeyService,
        isBackfill: isBackfill,
      );
      if (!mounted) return;

      final refreshed = _findTask(beat.taskId);
      final completed = done == true || _taskCompleted(refreshed);

      if (completed) {
        unawaited(
          widget.journeyService.recordChapterFunnelEvent(
            session,
            eventType: 'chapter_task_verified',
            status: refreshed?.status.name ?? 'verified',
            taskId: beat.taskId,
          ),
        );
        await widget.journeyService.setChaptersCursor(
          session,
          stageId: beat.stageId,
          lastCompletedTaskId: beat.taskId,
        );
        unawaited(
          widget.journeyService.recordChapterFunnelEvent(
            session,
            eventType: 'chapter_advanced',
            status: 'task_cue→next',
            taskId: beat.taskId,
          ),
        );
        if (mounted && !MediaQuery.disableAnimationsOf(context)) {
          unawaited(AppHaptics.success());
        }
      }
      // Unverified close: stay on same TaskCue (soft status from script).
      if (mounted) _refresh();
    } finally {
      _openingTask = false;
    }
  }

  Future<void> _openTaskById(String taskId) async {
    final task = _findTask(taskId);
    if (task == null) return;
    final progress = session.journey;
    if (progress == null) return;
    final status = progress.statusFor(task.def.stageId);
    final isBackfill = status == JourneyStageUiStatus.skippedUnverified &&
        task.def.kind != JourneyTaskKind.learn;
    await TaskWorkspaceSheet.openFullscreen(
      context,
      session: session,
      task: task,
      journeyService: widget.journeyService,
      isBackfill: isBackfill,
    );
    if (!mounted) return;
    _refresh();
  }

  Future<void> _onMedalContinue(MedalBeat beat) async {
    await widget.journeyService.setChaptersCursor(
      session,
      stageId: beat.stageId,
      lastCompletedTaskId: ChaptersCursor.medalAckFor(beat.stageId),
    );
    unawaited(
      widget.journeyService.recordChapterFunnelEvent(
        session,
        eventType: 'chapter_medal_awarded',
        status: 'acked',
      ),
    );
    if (!mounted) return;
    _refresh();
  }

  Future<void> _showMedalSheet(MedalBeat beat) async {
    final progress = session.journey;
    if (progress == null) return;
    final stage = JourneyCatalog.stageById(beat.stageId);
    await StageCongratsSheet.open(
      context,
      session: session,
      progress: progress,
      stage: stage,
      journeyService: widget.journeyService,
    );
    if (!mounted) return;
    await _onMedalContinue(beat);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final beat = _beat;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _closeToOverview,
                    icon: const AppIcon(GudgideIcon.close),
                    tooltip: GudgideJourneyVoice.chaptersClose,
                  ),
                  Expanded(
                    child: Text(
                      GudgideJourneyVoice.guidedLabel,
                      textAlign: TextAlign.center,
                      style: GudGideChromeText.sectionTitle(context),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Expanded(
              child: AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
                child: KeyedSubtree(
                  key: ValueKey(
                    beat == null
                        ? 'empty'
                        : '${chapterBeatTypeName(beat)}-$_bootstrapStep',
                  ),
                  child: beat == null
                      ? Center(
                          child: TextButton(
                            onPressed: _closeToOverview,
                            child: const Text(
                              GudgideJourneyVoice.switchToOverview,
                            ),
                          ),
                        )
                      : _buildBeat(beat),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBeat(ChapterBeat beat) {
    return switch (beat) {
      BootstrapBeat() => _bootstrapUi(),
      StageIntroBeat() => _storyScaffold(
          title: 'Stage ${beat.stageNumber} · ${beat.stageTitle}',
          body: GudgideJourneyVoice.chaptersStageIntroBody,
          primary: GudgideJourneyVoice.chaptersStageIntroContinue,
          onPrimary: () => unawaited(_enterStage(beat)),
          secondary: GudgideJourneyVoice.switchToOverview,
          onSecondary: _closeToOverview,
        ),
      TaskCueBeat() => _taskCueUi(beat),
      WaitingBeat() => _waitingUi(beat),
      RevisionBeat() => _storyScaffold(
          title: GudgideJourneyVoice.chaptersRevisionTitle,
          body:
              '${GudgideJourneyVoice.chaptersRevisionBody}\n\n${beat.title}',
          primary: GudgideJourneyVoice.chaptersRevisionCta,
          onPrimary: () => unawaited(_openTaskById(beat.taskId)),
          secondary: GudgideJourneyVoice.chaptersRevisionLater,
          onSecondary: _closeToOverview,
        ),
      SelfAttestBeat() => _storyScaffold(
          title: GudgideJourneyVoice.chaptersSelfAttestTitle,
          body:
              '${GudgideJourneyVoice.chaptersSelfAttestBody}\n\n${beat.title}',
          primary: GudgideJourneyVoice.chaptersSelfAttestTitle,
          onPrimary: () => unawaited(_openTaskById(beat.taskId)),
          secondary: GudgideJourneyVoice.chaptersSelfAttestProof,
          onSecondary: () => unawaited(_openTaskById(beat.taskId)),
        ),
      MedalBeat() => _medalUi(beat),
      StageLockedBeat() => _lockedUi(beat),
    };
  }

  Widget _bootstrapUi() {
    if (_bootstrapStep == 0) {
      final pathway = session.pathway ?? session.journey?.pathway;
      final pathLabel = pathway?.labelForDestination(session.destinationCountry) ??
          'your path';
      return _storyScaffold(
        title: GudgideJourneyVoice.chaptersB1Title,
        body:
            '${GudgideJourneyVoice.chaptersB1Body}\n\n'
            '${GudgideJourneyVoice.chaptersB1PathPrefix} $pathLabel path.',
        primary: GudgideJourneyVoice.chaptersContinue,
        onPrimary: () => setState(() => _bootstrapStep = 1),
        secondary: GudgideJourneyVoice.chaptersChangePath,
        onSecondary: () {
          TopNoticeMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Change your pathway in Profile → Journey settings, then return to Chapters.',
              ),
            ),
          );
          _closeToOverview();
        },
      );
    }
    return _storyScaffold(
      title: GudgideJourneyVoice.chaptersB2Title,
      body: GudgideJourneyVoice.chaptersB2Body,
      primary: GudgideJourneyVoice.chaptersB2Save,
      onPrimary: () async {
        final progress = session.journey;
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: progress?.targetArrivalAt ??
              DateTime(now.year, now.month + 6, 1),
          firstDate: DateTime(now.year, now.month, now.day),
          lastDate: DateTime(now.year + 5),
          helpText: 'Target arrival / intake',
        );
        if (picked == null || !mounted) return;
        await widget.journeyService.setTargetArrival(
          session,
          arrivalAt: DateTime.utc(
            picked.year,
            picked.month,
            picked.day,
            12,
          ),
          label: progress?.targetRelocationLabel ?? 'Relocation target',
        );
        if (!mounted) return;
        await _finishBootstrap();
      },
      secondary: GudgideJourneyVoice.chaptersB2Skip,
      onSecondary: () => unawaited(_finishBootstrap()),
    );
  }

  Widget _taskCueUi(TaskCueBeat beat) {
    final soft = beat.softStatusLine;
    return _storyScaffold(
      title: beat.title,
      body: soft == null
          ? GudgideJourneyVoice.chaptersTaskCueBody
          : '${GudgideJourneyVoice.chaptersTaskCueBody}\n\n$soft',
      primary: GudgideJourneyVoice.chaptersStart,
      onPrimary: () => unawaited(_openTask(beat)),
      secondary: GudgideJourneyVoice.chaptersNotNow,
      onSecondary: _closeToOverview,
      eyebrow: GudgideJourneyVoice.chaptersTaskCueTitle,
    );
  }

  Widget _waitingUi(WaitingBeat beat) {
    final progress = session.journey;
    if (progress == null) return const SizedBox.shrink();
    final state = buildBetweenStagesState(
      progress: progress,
      relocationMilestones: widget.relocationMilestones,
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
            if (daysLine != null)
              Text(daysLine, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                unawaited(
                  widget.journeyService.recordBetweenStagesEvent(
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
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () =>
                  unawaited(_openTaskById(state.prepare!.taskId)),
              child: const Text(GudgideJourneyVoice.betweenStagesPrepareCta),
            ),
          ],
          if ((state.peerTeaser ?? '').isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(state.peerTeaser!, style: theme.textTheme.bodySmall),
          ],
          const Spacer(),
          FilledButton(
            onPressed: _closeToOverview,
            child: const Text(GudgideJourneyVoice.switchToOverview),
          ),
        ],
      ),
    );
  }

  Widget _medalUi(MedalBeat beat) {
    final progress = session.journey;
    final sharingOn = progress?.shareStageWinInChat == true;
    return _storyScaffold(
      title: 'Stage ${beat.stageNumber} complete',
      body: sharingOn
          ? 'You’ve earned this stage medal. Continue when you’re ready.'
          : GudgideJourneyVoice.chaptersMedalShareAsk,
      primary: GudgideJourneyVoice.chaptersMedalContinue,
      onPrimary: () => unawaited(_showMedalSheet(beat)),
      secondary: sharingOn
          ? GudgideJourneyVoice.switchToOverview
          : GudgideJourneyVoice.chaptersMedalShareEnable,
      onSecondary: sharingOn
          ? _closeToOverview
          : () async {
              await widget.journeyService.setShareStageWinInChat(
                session,
                true,
              );
              if (!mounted) return;
              await _showMedalSheet(beat);
            },
    );
  }

  Widget _lockedUi(StageLockedBeat beat) {
    if (beat.reason == 'plus') {
      return _storyScaffold(
        title: GudgideJourneyVoice.chaptersLockedPlusTitle,
        body: GudgideJourneyVoice.chaptersLockedPlusBody,
        primary: GudgideJourneyVoice.plusLockedCta,
        onPrimary: () => PlanScreen.open(context, session),
        secondary: GudgideJourneyVoice.switchToOverview,
        onSecondary: _closeToOverview,
      );
    }
    if (beat.reason == 'coming_soon') {
      return _storyScaffold(
        title: GudgideJourneyVoice.chaptersLockedSoonTitle,
        body: GudgideJourneyVoice.chaptersLockedSoonBody,
        primary: GudgideJourneyVoice.switchToOverview,
        onPrimary: _closeToOverview,
      );
    }
    return _storyScaffold(
      title: GudgideJourneyVoice.chaptersLockedDateTitle,
      body: GudgideJourneyVoice.chaptersLockedDateBody,
      primary: GudgideJourneyVoice.chaptersLockedNotify,
      onPrimary: () {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'We’ll keep Between Stages ready — check Overview when dates move.',
            ),
          ),
        );
        _closeToOverview();
      },
      secondary: GudgideJourneyVoice.switchToOverview,
      onSecondary: _closeToOverview,
    );
  }

  Widget _storyScaffold({
    required String title,
    required String body,
    required String primary,
    required VoidCallback onPrimary,
    String? secondary,
    VoidCallback? onSecondary,
    String? eyebrow,
  }) {
    final theme = Theme.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(flex: 1),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: reduceMotion ? 1 : 0.94, end: 1),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            builder: (context, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: Column(
              children: [
                const BotAvatar(shape: BotShape.circle, size: 56),
                const SizedBox(height: 20),
                if (eyebrow != null) ...[
                  Text(
                    eyebrow,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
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
            child: Text(primary),
          ),
          if (secondary != null && onSecondary != null) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: onSecondary,
              child: Text(secondary),
            ),
          ],
        ],
      ),
    );
  }
}
