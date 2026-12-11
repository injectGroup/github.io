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
import 'package:gudgide/features/journey/chapters/widgets/chapter_copy_card.dart';
import 'package:gudgide/features/journey/chapters/widgets/chapter_stage_picker.dart';
import 'package:gudgide/features/journey/chapters/widgets/chapter_stage_rail.dart';
import 'package:gudgide/features/journey/chapters/widgets/chapter_step_picker.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/journey/stage_congrats_sheet.dart';
import 'package:gudgide/features/journey/task_workspace_sheet.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Journey Chapters — Overview-native text story lane (JRN-002 / UI v3.1).
///
/// Why: story is copy + stage rail; [TaskWorkspaceSheet] is the only AI surface.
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

  /// Past-stage seek (story only — does not open chat).
  String? _seekStageId;

  /// Return lane: `welcome` | `stage_pick` | `step_pick` | `cue` | null (first-run).
  String? _returnPhase;
  String? _returnStageId;
  TaskCueBeat? _returnCue;

  SessionState get session => widget.session;

  String get _focusStageId =>
      _seekStageId ??
      _returnStageId ??
      session.journey?.activeStageId ??
      'stage-1';

  bool get _isPlus =>
      isPlusMember(session.profile, roles: session.roles);

  ChaptersCursor? get _cursor =>
      ChaptersCursor.fromFirestore(session.journey?.chaptersCursor);

  @override
  void initState() {
    super.initState();
    final progress = session.journey;
    if (progress != null &&
        shouldUseChaptersReturnLane(
          progress: progress,
          chaptersBootstrapped: progress.chaptersBootstrapped,
        )) {
      _returnPhase = 'welcome';
    }
    _resolve();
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
    if (_returnCue != null && _returnPhase == 'cue') {
      _beat = _returnCue;
    } else {
      _beat = resolveChapterBeat(
        progress: progress,
        isPlus: _isPlus,
        chaptersBootstrapped: progress.chaptersBootstrapped,
        cursor: _cursor,
        relocationMilestones: widget.relocationMilestones,
        returnPhase: _returnPhase,
        returnStageId: _returnStageId,
      );
    }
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
    if (beat is WelcomeBackBeat) {
      unawaited(
        widget.journeyService.recordChapterFunnelEvent(
          session,
          eventType: 'chapter_welcome_back',
          status: 'shown',
        ),
      );
    }
  }

  void _closeToOverview() {
    _autoStart?.cancel();
    Navigator.of(context).maybePop();
  }

  void _seekPastStage(String stageId) {
    _autoStart?.cancel();
    setState(() => _seekStageId = stageId);
  }

  void _clearSeek() {
    setState(() => _seekStageId = null);
    _refresh();
  }

  void _enterReturnStagePick() {
    setState(() {
      _returnPhase = 'stage_pick';
      _returnStageId = null;
      _returnCue = null;
      _seekStageId = null;
    });
    _refresh();
  }

  void _pickReturnStage(String stageId) {
    unawaited(
      widget.journeyService.recordChapterFunnelEvent(
        session,
        eventType: 'chapter_stage_picked',
        status: stageId,
      ),
    );
    setState(() {
      _returnPhase = 'step_pick';
      _returnStageId = stageId;
      _returnCue = null;
    });
    _refresh();
  }

  void _pickReturnStep(JourneyTaskState task) {
    unawaited(
      widget.journeyService.recordChapterFunnelEvent(
        session,
        eventType: 'chapter_step_picked',
        status: task.def.stageId,
        taskId: task.id,
      ),
    );
    setState(() {
      _returnPhase = 'cue';
      _returnStageId = task.def.stageId;
      _returnCue = taskCueForStep(task);
      _seekStageId = null;
    });
    _refresh();
  }

  void _returnToWelcome() {
    setState(() {
      _returnPhase = 'welcome';
      _returnStageId = null;
      _returnCue = null;
    });
    _refresh();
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
        // Return lane: after a step, go back to step list — never replay medal.
        if (_returnPhase == 'cue' ||
            shouldUseChaptersReturnLane(
              progress: session.journey ?? progress,
              chaptersBootstrapped:
                  session.journey?.chaptersBootstrapped ?? true,
            )) {
          if (mounted) {
            setState(() {
              _returnPhase = 'step_pick';
              _returnStageId = beat.stageId;
              _returnCue = null;
            });
          }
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
    // After first medal, lifetime returners land on Welcome back — not replay.
    final progress = session.journey;
    if (progress != null &&
        shouldUseChaptersReturnLane(
          progress: progress,
          chaptersBootstrapped: progress.chaptersBootstrapped,
        )) {
      setState(() {
        _returnPhase = 'welcome';
        _returnCue = null;
      });
    }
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
    final progress = session.journey;
    final beat = _beat;
    final seeking = _seekStageId != null;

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
            if (progress != null) ...[
              const SizedBox(height: 4),
              ChapterStageRail(
                progress: progress,
                focusStageId: _focusStageId,
                isPlus: _isPlus,
                onSeekPastStage: _seekPastStage,
                onTapPresent: _seekStageId != null ? _clearSeek : null,
              ),
              const SizedBox(height: 4),
            ],
            Expanded(
              child: AnimatedSwitcher(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
                child: KeyedSubtree(
                  key: ValueKey(
                    seeking
                        ? 'seek-$_seekStageId'
                        : beat == null
                            ? 'empty'
                            : '${chapterBeatTypeName(beat)}-$_bootstrapStep',
                  ),
                  child: seeking
                      ? _seekUi(_seekStageId!)
                      : beat == null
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

  Widget _seekUi(String stageId) {
    final stage = JourneyCatalog.stageById(stageId);
    final progress = session.journey;
    final completed = progress?.statusFor(stageId) ==
        JourneyStageUiStatus.completed;
    return ChapterCopyCard(
      title: 'Stage ${stage.number} · ${stage.title}',
      body: completed
          ? 'You already cleared this stage 🎉. Head back to where you left off whenever you’re ready.'
          : GudgideJourneyVoice.chaptersStageIntroBody,
      primaryLabel: GudgideJourneyVoice.chaptersContinue,
      onPrimary: _clearSeek,
      secondaryLabel: GudgideJourneyVoice.switchToOverview,
      onSecondary: _closeToOverview,
      eyebrow: 'Earlier in your path',
    );
  }

  Widget _buildBeat(ChapterBeat beat) {
    final progress = session.journey;
    return switch (beat) {
      BootstrapBeat() => _bootstrapUi(),
      WelcomeBackBeat(:final betweenStagesHint) => ChapterWelcomeBackCard(
          betweenStagesHint: betweenStagesHint,
          onContinue: _enterReturnStagePick,
          onOverview: _closeToOverview,
        ),
      StagePickBeat() => progress == null
          ? const SizedBox.shrink()
          : ChapterStagePicker(
              progress: progress,
              isPlus: _isPlus,
              onPickStage: _pickReturnStage,
              onBack: _returnToWelcome,
            ),
      StepPickBeat(:final stageId) => progress == null
          ? const SizedBox.shrink()
          : ChapterStepPicker(
              progress: progress,
              stageId: stageId,
              onPickStep: _pickReturnStep,
              onBack: _enterReturnStagePick,
            ),
      StageIntroBeat() => ChapterCopyCard(
          title: 'Stage ${beat.stageNumber} · ${beat.stageTitle} ✨',
          body: GudgideJourneyVoice.chaptersStageIntroBody,
          primaryLabel: GudgideJourneyVoice.chaptersStageIntroContinue,
          onPrimary: () => unawaited(_enterStage(beat)),
          secondaryLabel: GudgideJourneyVoice.switchToOverview,
          onSecondary: _closeToOverview,
        ),
      TaskCueBeat() => _taskCueUi(beat),
      WaitingBeat() => _waitingUi(beat),
      RevisionBeat() => ChapterCopyCard(
          title: GudgideJourneyVoice.chaptersRevisionTitle,
          body:
              '${GudgideJourneyVoice.chaptersRevisionBody}\n\n${beat.title}',
          primaryLabel: GudgideJourneyVoice.chaptersRevisionCta,
          onPrimary: () => unawaited(_openTaskById(beat.taskId)),
          secondaryLabel: GudgideJourneyVoice.chaptersRevisionLater,
          onSecondary: _closeToOverview,
        ),
      SelfAttestBeat() => ChapterCopyCard(
          title: GudgideJourneyVoice.chaptersSelfAttestTitle,
          body:
              '${GudgideJourneyVoice.chaptersSelfAttestBody}\n\n${beat.title}',
          primaryLabel: GudgideJourneyVoice.chaptersSelfAttestTitle,
          onPrimary: () => unawaited(_openTaskById(beat.taskId)),
          secondaryLabel: GudgideJourneyVoice.chaptersSelfAttestProof,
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
      return ChapterCopyCard(
        title: GudgideJourneyVoice.chaptersB1Title,
        body:
            '${GudgideJourneyVoice.chaptersB1Body}\n\n'
            '${GudgideJourneyVoice.chaptersB1PathPrefix} $pathLabel path.',
        primaryLabel: GudgideJourneyVoice.chaptersContinue,
        onPrimary: () => setState(() => _bootstrapStep = 1),
        secondaryLabel: GudgideJourneyVoice.chaptersChangePath,
        onSecondary: () {
          TopNoticeMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Change your pathway in Profile → Journey settings, then come back 👋',
              ),
            ),
          );
          _closeToOverview();
        },
      );
    }
    return ChapterCopyCard(
      title: GudgideJourneyVoice.chaptersB2Title,
      body: GudgideJourneyVoice.chaptersB2Body,
      primaryLabel: GudgideJourneyVoice.chaptersB2Save,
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
      secondaryLabel: GudgideJourneyVoice.chaptersB2Skip,
      onSecondary: () => unawaited(_finishBootstrap()),
    );
  }

  Widget _taskCueUi(TaskCueBeat beat) {
    final soft = beat.softStatusLine;
    return ChapterCopyCard(
      title: beat.title,
      body: soft == null
          ? GudgideJourneyVoice.chaptersTaskCueBody
          : '${GudgideJourneyVoice.chaptersTaskCueBody}\n\n$soft',
      primaryLabel: GudgideJourneyVoice.chaptersStart,
      onPrimary: () => unawaited(_openTask(beat)),
      secondaryLabel: GudgideJourneyVoice.chaptersNotNow,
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
    final buf = StringBuffer(GudgideJourneyVoice.betweenStagesChaptersBody);
    if (state.openAct != null) {
      buf.writeln();
      buf.writeln();
      buf.write(
        '${GudgideJourneyVoice.betweenStagesOpenActPrefix} ${state.openAct!.label}',
      );
      if (state.daysUntilAct != null) {
        buf.writeln();
        buf.write(
          state.daysUntilAct! >= 0
              ? GudgideJourneyVoice.betweenStagesDaysAhead.replaceFirst(
                  '{days}',
                  '${state.daysUntilAct}',
                )
              : GudgideJourneyVoice.betweenStagesDaysPast,
        );
      }
    }
    if ((state.peerTeaser ?? '').isNotEmpty) {
      buf.writeln();
      buf.writeln();
      buf.write(state.peerTeaser);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    GudgideJourneyVoice.betweenStagesChaptersTitle,
                    style: GudGideChromeText.pageTitle(context),
                  ),
                  const SizedBox(height: 12),
                  Text(buf.toString(), style: theme.textTheme.bodyLarge),
                  if (state.openAct != null) ...[
                    const SizedBox(height: 16),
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
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () =>
                          unawaited(_openTaskById(state.prepare!.taskId)),
                      child: const Text(
                        GudgideJourneyVoice.betweenStagesPrepareCta,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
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
    return ChapterCopyCard(
      title: GudgideJourneyVoice.chaptersMedalTitle,
      body: sharingOn
          ? GudgideJourneyVoice.chaptersMedalBody
          : GudgideJourneyVoice.chaptersMedalShareAsk,
      primaryLabel: GudgideJourneyVoice.chaptersMedalContinue,
      onPrimary: () => unawaited(_showMedalSheet(beat)),
      secondaryLabel: sharingOn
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
      return ChapterCopyCard(
        title: GudgideJourneyVoice.chaptersLockedPlusTitle,
        body: GudgideJourneyVoice.chaptersLockedPlusBody,
        primaryLabel: GudgideJourneyVoice.plusLockedCta,
        onPrimary: () => PlanScreen.open(context, session),
        secondaryLabel: GudgideJourneyVoice.switchToOverview,
        onSecondary: _closeToOverview,
      );
    }
    if (beat.reason == 'coming_soon') {
      return ChapterCopyCard(
        title: GudgideJourneyVoice.chaptersLockedSoonTitle,
        body: GudgideJourneyVoice.chaptersLockedSoonBody,
        primaryLabel: GudgideJourneyVoice.switchToOverview,
        onPrimary: _closeToOverview,
      );
    }
    return ChapterCopyCard(
      title: GudgideJourneyVoice.chaptersLockedDateTitle,
      body: GudgideJourneyVoice.chaptersLockedDateBody,
      primaryLabel: GudgideJourneyVoice.chaptersLockedNotify,
      onPrimary: () {
        TopNoticeMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'We’ll keep Between Stages ready — check Overview when dates move 👋',
            ),
          ),
        );
        _closeToOverview();
      },
      secondaryLabel: GudgideJourneyVoice.switchToOverview,
      onSecondary: _closeToOverview,
    );
  }
}
