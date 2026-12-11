import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/gudgide_voice.dart';
import 'package:gudgide/core/profile_gate_notices.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/core/iso_countries.dart';
import 'package:gudgide/features/journey/between_stages.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_focus.dart';
import 'package:gudgide/features/journey/chapters/chapter_script.dart';
import 'package:gudgide/features/journey/chapters/chapters_cursor.dart';
import 'package:gudgide/features/journey/chapters/widgets/resume_strip.dart';
import 'package:gudgide/features/journey/journey_guided_flow_screen.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/journey_pathway_completeness.dart';
import 'package:gudgide/features/journey/journey_pathway_reroute.dart';
import 'package:gudgide/features/journey/journey_plan_access.dart';
import 'package:gudgide/features/journey/journey_proof.dart';
import 'package:gudgide/features/journey/share_dossier_sheet.dart';
import 'package:gudgide/features/journey/stage_congrats_sheet.dart';
import 'package:gudgide/features/journey/task_workspace_sheet.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/profile/player_card_sheet.dart';
import 'package:gudgide/features/settings/settings_screen.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/feedback_screen.dart';
import 'package:gudgide/widgets/honour_badge_tile.dart';
import 'package:gudgide/core/inline_notice_manager.dart';
import 'package:gudgide/widgets/inline_notice.dart';
import 'package:gudgide/widgets/top_notice.dart';

class JourneyScreen extends StatefulWidget {
  const JourneyScreen({super.key, required this.session, this.themeController});

  final SessionState session;
  final ThemeController? themeController;

  @override
  State<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends State<JourneyScreen>
    with SingleTickerProviderStateMixin {
  final _journeyService = JourneyService();
  bool _loading = true;
  String? _expandedStageId;
  bool _showConfetti = false;
  late final AnimationController _confettiCtrl;
  String? _bootstrappedDestination;
  String? _pendingFocusTaskKey;
  bool _openingFocusTask = false;
  Map<String, dynamic>? _relocationMilestones;
  bool _betweenStagesInstrumented = false;

  SessionState get session => widget.session;

  @override
  void initState() {
    super.initState();
    _confettiCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    session.addListener(_onSession);
    JourneyFocus.pending.addListener(_onJourneyFocus);
    // Why: AppShell may have seeded journey under BrandColdStart — paint that
    // progress immediately instead of flashing a full-tab spinner.
    final existing = session.journey;
    if (existing != null) {
      _loading = false;
      _bootstrappedDestination =
          effectiveDestinationCountry(session.destinationCountry);
      _expandedStageId = existing.activeStageId;
    }
    _bootstrap();
    WidgetsBinding.instance.addPostFrameCallback((_) => _onJourneyFocus());
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    JourneyFocus.pending.removeListener(_onJourneyFocus);
    _confettiCtrl.dispose();
    super.dispose();
  }

  void _onJourneyFocus() {
    final target = JourneyFocus.take();
    if (target == null) return;
    _pendingFocusTaskKey = target.taskKey;
    _tryOpenFocusedTask();
  }

  void _tryOpenFocusedTask() {
    final key = _pendingFocusTaskKey?.trim();
    final progress = session.journey;
    if (key == null ||
        key.isEmpty ||
        progress == null ||
        _openingFocusTask ||
        !mounted) {
      return;
    }
    JourneyTaskState? match;
    for (final t in progress.tasks) {
      if (t.id == key || sanitizeJourneyTaskKey(t.id) == key) {
        match = t;
        break;
      }
    }
    _pendingFocusTaskKey = null;
    if (match == null) return;
    final task = match;
    _openingFocusTask = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _openingFocusTask = false;
        return;
      }
      try {
        setState(() => _expandedStageId = task.def.stageId);
        await _openImpactTask(task.id, progress);
      } finally {
        _openingFocusTask = false;
      }
    });
  }

  void _onSession() {
    if (!mounted) return;
    // Why: Settings may flip destination while Journey is already open — reseed.
    if (_bootstrappedDestination != null &&
        destinationCountryChanged(
          _bootstrappedDestination,
          session.destinationCountry,
        )) {
      _bootstrap();
      return;
    }
    setState(() {});
  }

  Future<void> _loadRelocationMilestones() async {
    final uid = session.profile.uid;
    if (uid == null || uid.isEmpty) return;
    try {
      final snap =
          await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final raw = snap.data()?['relocationMilestones'];
      if (raw is Map) {
        _relocationMilestones = Map<String, dynamic>.from(raw);
      }
    } catch (e) {
      debugPrint('relocation_milestones_load: $e');
    }
  }

  Future<void> _openChapters() async {
    if (!FeatureFlags.journeyGuidedPath) return;
    await JourneyGuidedFlowScreen.open(
      context,
      session: session,
      journeyService: _journeyService,
      relocationMilestones: _relocationMilestones,
    );
    if (mounted) setState(() {});
  }

  void _instrumentBetweenStagesIfNeeded(JourneyProgress progress) {
    if (_betweenStagesInstrumented || !FeatureFlags.betweenStages) return;
    final state = buildBetweenStagesState(
      progress: progress,
      relocationMilestones: _relocationMilestones,
    );
    if (!state.visible) return;
    _betweenStagesInstrumented = true;
    unawaited(
      _journeyService.recordBetweenStagesEvent(
        session,
        eventType: 'between_stages_shown',
        status: state.openAct?.milestoneKey ?? 'prepare',
      ),
    );
  }

  Future<void> _bootstrap() async {
    // Why: keep painting seeded progress (from AppShell cold start) while a
    // refresh runs; only show the full-tab spinner when we have nothing yet.
    final hadProgress = session.journey != null;
    if (!hadProgress && mounted) {
      setState(() => _loading = true);
    }
    try {
      final progress = await _journeyService.ensureSeeded(session);
      await _loadRelocationMilestones();
      unawaited(_journeyService.reconcileScheduledNotices(session));
      unawaited(_journeyService.recordBetweenStagesEvent(
        session,
        eventType: 'journey_open',
      ));
      if (!mounted) return;
      setState(() {
        _bootstrappedDestination =
            effectiveDestinationCountry(session.destinationCountry);
        _expandedStageId = progress.activeStageId;
        _loading = false;
      });
      _tryOpenFocusedTask();
      _instrumentBetweenStagesIfNeeded(progress);
    } catch (e) {
      debugPrint('journey_bootstrap_failed: $e');
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = session.journey;
    if (_loading || progress == null) {
      return const Center(child: CircularProgressIndicator());
    }
    // Why: notification may land before Journey progress finished seeding.
    if (_pendingFocusTaskKey != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryOpenFocusedTask());
    }

    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final activeStage = JourneyCatalog.stageById(progress.activeStageId);
    final targetLabel = progress.targetRelocationLabel?.trim();
    final hasTarget = targetLabel != null && targetLabel.isNotEmpty;

    return Stack(
      children: [
        ListView(
          // Why: Stages rows are full-bleed; other sections keep the 16px inset.
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _header(context, progress),
            ),
            if (FeatureFlags.journeyGuidedPath) ...[
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _experienceModeToggle(context, progress),
              ),
              if (shouldShowChaptersResumeStrip(
                progress: progress,
                chaptersBootstrapped: progress.chaptersBootstrapped,
              )) ...[
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ChaptersResumeStrip(
                    label: chaptersResumeStripLabel(
                      progress: progress,
                      chaptersBootstrapped: progress.chaptersBootstrapped,
                      cursor: ChaptersCursor.fromFirestore(
                        progress.chaptersCursor,
                      ),
                      isPlus: isPlusMember(
                        session.profile,
                        roles: session.roles,
                      ),
                    ),
                    onContinue: () => unawaited(_openChapters()),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AppSectionIntro(
                title: GudgideJourneyVoice.overviewLabel,
                // Why: live stage/target status — not one-shot about copy.
                hideAfterFirstOpen: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Stage ${activeStage.number} · ${activeStage.title}'),
                    if (hasTarget) Text('Target: $targetLabel'),
                    if (isJourneyPathwayChatAssisted(session.pathway)) ...[
                      const SizedBox(height: 8),
                      Text(
                        journeyPathwayDepthBanner(session.pathway),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if ((session.destinationCountry ?? 'GB')
                            .toUpperCase() ==
                        'NG') ...[
                      const SizedBox(height: 8),
                      Text(
                        'Destination Nigeria: Stages 1–4 plus a thin Stage 5–7 '
                        'education pack. UK routes stay the deepest Journey spine.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    if ((progress.lastRerouteSummary ?? '')
                        .trim()
                        .isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        progress.lastRerouteSummary!,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    ..._overviewStageProgressLines(context, progress),
                  ],
                ),
              ),
            ),
            ..._betweenStagesSection(context, progress),
            if ((progress.lastImpactAdvisory ?? '').trim().isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: AppSectionCard(
                  title: 'Updates needed',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        progress.lastImpactAdvisory!,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final taskId in progress.lastImpactTaskIds)
                            OutlinedButton(
                              onPressed: () =>
                                  _openImpactTask(taskId, progress),
                              child: Text(_impactTaskLabel(taskId, progress)),
                            ),
                          TextButton(
                            onPressed: () async {
                              await _journeyService
                                  .dismissImpactAdvisory(session);
                              if (!mounted) return;
                              setState(() {});
                            },
                            child: const Text('Dismiss'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: AppSectionCard(
                title: 'Actions',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: widget.themeController == null
                              ? null
                              : () => SettingsScreen.open(
                                  context,
                                  session: session,
                                  themeController: widget.themeController!,
                                ),
                          icon: const AppIcon(GudgideIcon.swap),
                          label: const Text('Change guide / pathway'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final now = DateTime.now();
                            final picked = await showDatePicker(
                              context: context,
                              initialDate:
                                  progress.targetArrivalAt ??
                                  DateTime(now.year, now.month + 6, 1),
                              firstDate: DateTime(now.year, now.month, now.day),
                              lastDate: DateTime(now.year + 5),
                              helpText: 'Target arrival / intake',
                            );
                            if (picked == null || !mounted) return;
                            await _journeyService.setTargetArrival(
                              session,
                              arrivalAt: DateTime.utc(
                                picked.year,
                                picked.month,
                                picked.day,
                                12,
                              ),
                              label:
                                  progress.targetRelocationLabel ??
                                  'Relocation target',
                            );
                            if (!context.mounted) return;
                            TopNoticeMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Arrival target saved. Open Workspace to refresh the timeline.',
                                ),
                              ),
                            );
                            setState(() {});
                          },
                          icon: const AppIcon(GudgideIcon.event),
                          label: const Text('Set arrival target'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: () => ShareDossierSheet.open(
                            context,
                            session: session,
                            progress: progress,
                          ),
                          icon: const AppIcon(GudgideIcon.share),
                          label: const Text('Share dossier'),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Share stage wins in community chat'),
                      subtitle: Text(
                        progress.journeyCredibilityReady
                            ? 'Posts a short note in that stage’s Journey chat room when you finish.'
                            : 'Finish catching up on skipped stages before you can share wins.',
                      ),
                      value: progress.shareStageWinInChat,
                      onChanged: (v) async {
                        final messenger = TopNoticeMessenger.of(context);
                        final scheme = Theme.of(context).colorScheme;
                        try {
                          final posted =
                              await _journeyService.setShareStageWinInChat(
                            session,
                            v,
                          );
                          if (!context.mounted) return;
                          if (v && !session.canJoinCommunityChat) {
                            ProfileGateNotices.show(
                              context,
                              session: session,
                              reason: ProfileGateReason.postInChat,
                              scheme: scheme,
                            );
                            return;
                          }
                          final String body;
                          if (!v) {
                            body =
                                'Sharing is off. Stage progress stays on your Journey only.';
                          } else if (posted) {
                            body =
                                'Shared your latest stage win to its Journey chat room. Future stage finishes will post too.';
                          } else {
                            body =
                                'Sharing is on. Your next new stage finish will post to its Journey chat room.';
                          }
                          messenger.showSnackBar(
                            inlineNoticeSnackBarFromScheme(
                              scheme,
                              message: body,
                              kind: InlineNoticeKind.success,
                            ),
                          );
                        } catch (_) {
                          messenger.showSnackBar(
                            inlineNoticeSnackBarFromScheme(
                              scheme,
                              message:
                                  'Finish catching up on skipped stages before you can share wins in chat.',
                              kind: InlineNoticeKind.error,
                            ),
                          );
                        }
                      },
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => PlanScreen.open(context, session),
                        child: const Text('View Plan & Plus billing'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Why: Stages heading on scaffold; rows edge-to-edge (shell exception).
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Stages',
                style: GudGideChromeText.sectionTitle(context),
              ),
            ),
            for (final stage in JourneyCatalog.stages)
              _StageCard(
                stage: stage,
                progress: progress,
                expanded: _expandedStageId == stage.id,
                onToggle: () {
                  setState(() {
                    _expandedStageId = _expandedStageId == stage.id
                        ? null
                        : stage.id;
                  });
                },
                isPlus: isPlusMember(session.profile, roles: session.roles),
                onUpgrade: () => PlanScreen.open(context, session),
                onTaskTap: (task) => _openTask(stage, task, progress),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: AppSectionCard(
                title: 'Badges',
                bottomPadding: 14,
                trailing: IconButton(
                  tooltip: 'About badges',
                  onPressed: () {
                    showDialog<void>(
                      context: context,
                      builder: (ctx) {
                        final textTheme = Theme.of(ctx).textTheme;
                        return AlertDialog(
                          title: const Text('Badges of honour'),
                          content: SingleChildScrollView(
                            child: Text(
                              'Badges of honour are 3D medals grouped by '
                              'Stage medals, Lifetime Journey, and Community '
                              'trust. Stage medals show the stage number on '
                              'the medal.\n\n'
                              'Your collection is on the Progress Card and '
                              'visible to anyone who opens your member card.',
                              style: textTheme.bodyMedium?.copyWith(
                                height: 1.4,
                              ),
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Got it'),
                            ),
                            FilledButton(
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                PlayerCardSheet.open(
                                  context,
                                  session: session,
                                  photoBytes: session.profilePhotoBytes,
                                  scrollToBadges: true,
                                );
                              },
                              child: const Text('Open Progress Card'),
                            ),
                          ],
                        );
                      },
                    );
                  },
                  icon: AppIcon(
                    GudgideIcon.info,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                child: Builder(
                  builder: (context) {
                    final honour = dualAxisBadges(
                      journeyBadges: session.badges,
                      reputationBadgeIds:
                          session.profile.reputationBadgeIds,
                      shelfOnly: true,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          honour.isEmpty
                              ? 'Finish a Journey stage to earn a Badge of honour.'
                              : 'Your Badges of honour — the same medals show '
                                  'on your Progress Card for everyone.',
                          style: GudGideChromeText.description(context),
                        ),
                        if (honour.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          HonourBadgesCollection(
                            badges: honour,
                            tileSize: 72,
                          ),
                        ],
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () => PlayerCardSheet.open(
                              context,
                              session: session,
                              photoBytes: session.profilePhotoBytes,
                              scrollToBadges: true,
                            ),
                            child: const Text('Open Progress Card'),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ],
        ),
        if (_showConfetti && !reduceMotion)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _confettiCtrl,
                builder: (context, _) =>
                    CustomPaint(painter: _ConfettiPainter(_confettiCtrl.value)),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _overviewStageProgressLines(
    BuildContext context,
    JourneyProgress progress,
  ) {
    final snap = progress.stageProgress[progress.activeStageId];
    if (snap == null || snap.total <= 0) return const [];
    return [
      const SizedBox(height: 8),
      Text(
        'Progress: ${snap.completed}/${snap.total} · ${snap.verificationState}',
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ];
  }

  List<Widget> _betweenStagesSection(
    BuildContext context,
    JourneyProgress progress,
  ) {
    if (!FeatureFlags.betweenStages) return const [];
    final state = buildBetweenStagesState(
      progress: progress,
      relocationMilestones: _relocationMilestones,
    );
    if (!state.visible) return const [];
    final theme = Theme.of(context);
    return [
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: AppSectionCard(
          title: GudgideJourneyVoice.betweenStagesTitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                GudgideJourneyVoice.betweenStagesBody,
                style: theme.textTheme.bodyMedium,
              ),
              if (state.openAct != null) ...[
                const SizedBox(height: 12),
                Text(
                  '${GudgideJourneyVoice.betweenStagesOpenActPrefix} ${state.openAct!.label}',
                  style: theme.textTheme.titleSmall,
                ),
                if (state.openAct!.targetWindow != null)
                  Text(
                    state.openAct!.targetWindow!,
                    style: theme.textTheme.bodySmall,
                  ),
                if (state.daysUntilAct != null)
                  Text(
                    state.daysUntilAct! >= 0
                        ? GudgideJourneyVoice.betweenStagesDaysAhead
                            .replaceFirst('{days}', '${state.daysUntilAct}')
                        : GudgideJourneyVoice.betweenStagesDaysPast,
                    style: theme.textTheme.bodySmall,
                  ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () {
                    unawaited(
                      _journeyService.recordBetweenStagesEvent(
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
                  onPressed: () =>
                      _openImpactTask(state.prepare!.taskId, progress),
                  child: const Text(
                    GudgideJourneyVoice.betweenStagesPrepareCta,
                  ),
                ),
              ],
              if ((state.peerTeaser ?? '').isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  state.peerTeaser!,
                  style: theme.textTheme.bodySmall,
                ),
              ],
              if (progress.lifetimeMedalMoments.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'Lifetime moments: ${progress.lifetimeMedalMoments.join(' · ')}',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    ];
  }

  Widget _experienceModeToggle(
    BuildContext context,
    JourneyProgress progress,
  ) {
    final selected = <JourneyExperienceMode>{progress.experienceMode};
    return SegmentedButton<JourneyExperienceMode>(
      segments: const [
        ButtonSegment(
          value: JourneyExperienceMode.overview,
          label: Text(GudgideJourneyVoice.overviewLabel),
        ),
        ButtonSegment(
          value: JourneyExperienceMode.guided,
          label: Text(GudgideJourneyVoice.guidedLabel),
        ),
      ],
      selected: selected,
      onSelectionChanged: (next) async {
        final mode = next.first;
        await _journeyService.setExperienceMode(session, mode);
        if (!mounted) return;
        setState(() {});
        if (mode == JourneyExperienceMode.guided) {
          await _openChapters();
        }
      },
    );
  }

  String _impactTaskLabel(String taskId, JourneyProgress progress) {
    for (final t in progress.tasks) {
      if (t.id == taskId) return t.def.title;
    }
    return taskId;
  }

  Future<void> _openImpactTask(
    String taskId,
    JourneyProgress progress,
  ) async {
    JourneyTaskState? task;
    for (final t in progress.tasks) {
      if (t.id == taskId) {
        task = t;
        break;
      }
    }
    if (task == null) return;
    final stage = JourneyCatalog.stageById(task.def.stageId);
    await _openTask(stage, task, progress);
  }

  Future<void> _openTask(
    JourneyStageDef stage,
    JourneyTaskState task,
    JourneyProgress progress,
  ) async {
    final status = progress.statusFor(stage.id);
    if (status == JourneyStageUiStatus.comingSoon) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This stage is coming soon.')),
      );
      return;
    }
    if (!journeyStageUnlockedFor(
      stageId: stage.id,
      isPlus: isPlusMember(session.profile, roles: session.roles),
    )) {
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Stages 2–7 are part of gudgide Plus.'),
          action: SnackBarAction(
            label: 'See Plus',
            onPressed: () => PlanScreen.open(context, session),
          ),
        ),
      );
      return;
    }
    if (status == JourneyStageUiStatus.locked) {
      await _guideLockedStage(stage, progress);
      return;
    }
    final beforeCompleted =
        progress.statusFor(stage.id) == JourneyStageUiStatus.completed;
    // Why: jumped-ahead stages still need rough-timeline harvest on submit-like
    // steps, but learn/guide briefings use normal Journey chrome (same as the
    // sequence list after catalogue catch-up chrome was removed).
    final isBackfill = status == JourneyStageUiStatus.skippedUnverified &&
        task.def.kind != JourneyTaskKind.learn;
    await TaskWorkspaceSheet.open(
      context,
      session: session,
      task: task,
      journeyService: _journeyService,
      isBackfill: isBackfill,
    );
    if (!mounted) return;
    final after = session.journey;
    if (after == null) return;
    final nowCompleted =
        after.statusFor(stage.id) == JourneyStageUiStatus.completed;
    // Why: learn/submit sheets stay open after verify; drag-dismiss may return
    // null — celebrate from stage status when the member finally leaves.
    if (!beforeCompleted && nowCompleted && !isBackfill) {
      await _celebrateAndPromptBackfill(after, stage);
    }
  }

  /// Why: locked stages used one generic snackbar. Stage 4 waits on Stage 3
  /// arrival handoff (move-in → flight → transit → confirm arrived).
  Future<void> _guideLockedStage(
    JourneyStageDef lockedStage,
    JourneyProgress progress,
  ) async {
    JourneyTaskState? confirmArrived;
    for (final t in progress.tasks) {
      if (t.id == 's3-confirm-arrived' ||
          t.id == 's3-ng-dest-confirm-arrived') {
        confirmArrived = t;
        break;
      }
    }
    if (lockedStage.number >= 4 &&
        confirmArrived != null &&
        confirmArrived.status != JourneyTaskStatus.verified) {
      final confirmTask = confirmArrived;
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Finish Stage 3 — mark arrived after you reach housing — to open Stage 4.',
          ),
          action: SnackBarAction(
            label: 'Open step',
            onPressed: () {
              setState(() => _expandedStageId = 'stage-3');
              _openTask(
                JourneyCatalog.stageById('stage-3'),
                confirmTask,
                progress,
              );
            },
          ),
        ),
      );
      return;
    }

    final blocker = _firstIncompleteFocus(progress, beforeStage: lockedStage);
    if (blocker == null) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Finish the stage you are on before opening this one.'),
        ),
      );
      return;
    }

    final (blockerStage, blockerTask) = blocker;
    setState(() => _expandedStageId = blockerStage.id);
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          blockerTask == null
              ? 'Finish Stage ${blockerStage.number} · ${blockerStage.title} first.'
              : 'Finish “${blockerTask.def.title}” in Stage ${blockerStage.number} first.',
        ),
        action: blockerTask == null
            ? null
            : SnackBarAction(
                label: 'Open step',
                onPressed: () {
                  _openTask(blockerStage, blockerTask, progress);
                },
              ),
      ),
    );
  }

  /// Earliest incomplete stage/task that should be finished before [beforeStage].
  (JourneyStageDef, JourneyTaskState?)? _firstIncompleteFocus(
    JourneyProgress progress, {
    required JourneyStageDef beforeStage,
  }) {
    for (final stage in JourneyCatalog.stages) {
      if (stage.comingSoon || stage.number >= beforeStage.number) break;
      final status = progress.statusFor(stage.id);
      if (status == JourneyStageUiStatus.completed) continue;
      if (status == JourneyStageUiStatus.comingSoon) continue;

      JourneyTaskState? firstOpen;
      for (final task in progress.tasksForStage(stage.id)) {
        if (task.status != JourneyTaskStatus.verified) {
          firstOpen = task;
          break;
        }
      }
      // Why: sticky Active with only checkmarks — do not block later stages
      // with "Finish Stage N" when there is no open process (repair heals on load).
      if (firstOpen == null &&
          progress.tasksForStage(stage.id).isNotEmpty) {
        continue;
      }
      return (stage, firstOpen);
    }

    // Fallback: active stage even if status map is stale.
    final active = JourneyCatalog.stageById(progress.activeStageId);
    if (active.number < beforeStage.number) {
      JourneyTaskState? firstOpen;
      for (final task in progress.tasksForStage(active.id)) {
        if (task.status != JourneyTaskStatus.verified) {
          firstOpen = task;
          break;
        }
      }
      return (active, firstOpen);
    }
    return null;
  }

  Future<void> _celebrateAndPromptBackfill(
    JourneyProgress progress,
    JourneyStageDef stage,
  ) async {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (!reduceMotion) {
      setState(() => _showConfetti = true);
      await _confettiCtrl.forward(from: 0);
      if (mounted) setState(() => _showConfetti = false);
    }
    if (!mounted) return;
    await StageCongratsSheet.open(
      context,
      session: session,
      progress: progress,
      stage: stage,
      journeyService: _journeyService,
    );
    if (!mounted) return;
    final after = session.journey ?? progress;
    // Why: Stage 4 unlocks only after Mark arrived — expand it when the
    // congrats CTA stamped arrival; otherwise nudge so Locked is not a dead end.
    if (stage.number == 3 &&
        after.statusFor('stage-4') == JourneyStageUiStatus.active) {
      setState(() => _expandedStageId = 'stage-4');
    }
    if (after.hasSkippedUnverified) {
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Catch up on skipped stages when you can — needed before sharing wins.',
          ),
          action: SnackBarAction(
            label: 'Catch up',
            onPressed: () {
              final skipped = JourneyCatalog.stages.firstWhere(
                (s) =>
                    after.statusFor(s.id) ==
                    JourneyStageUiStatus.skippedUnverified,
                orElse: () => JourneyCatalog.stages.first,
              );
              setState(() => _expandedStageId = skipped.id);
            },
          ),
        ),
      );
    }
  }

  Widget _header(BuildContext context, JourneyProgress progress) {
    final pathway = session.pathway?.label ?? 'No pathway chosen yet';
    final corridor = session.corridor == Corridor.nigeria
        ? 'Nigeria'
        : 'United Kingdom';
    return Row(
      children: [
        const BotAvatar(shape: BotShape.circle, size: 40),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Journey', style: GudGideChromeText.pageTitle(context)),
              Text(
                '$pathway · $corridor',
                style: GudGideChromeText.description(context),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => showMenuFeedback(context, session, 'Journey'),
          icon: const AppIcon(GudgideIcon.feedback),
        ),
      ],
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.stage,
    required this.progress,
    required this.expanded,
    required this.onToggle,
    required this.isPlus,
    required     this.onUpgrade,
    required this.onTaskTap,
  });

  final JourneyStageDef stage;
  final JourneyProgress progress;
  final bool expanded;
  final VoidCallback onToggle;
  final bool isPlus;
  final VoidCallback onUpgrade;
  final void Function(JourneyTaskState task) onTaskTap;

  @override
  Widget build(BuildContext context) {
    final storedStatus = progress.statusFor(stage.id);
    final status = effectiveJourneyStageStatus(
      stored: storedStatus,
      stageId: stage.id,
      isPlus: isPlus,
    );
    final tasks = progress.tasksForStage(stage.id);
    // Why: "Coming soon" stages are not sold as Plus; they stay coming soon.
    // Free also locks Stages 2–7 even when stored status is Completed (prior
    // Plus-for-all progress stays under the hood until IAP).
    final bool planLocked =
        storedStatus != JourneyStageUiStatus.comingSoon &&
        !journeyStageUnlockedFor(stageId: stage.id, isPlus: isPlus);
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final expandLabel = expanded ? 'Collapse' : 'Expand';
    final stageTitle = 'Stage ${stage.number} · ${stage.title}';

    // Why: full-bleed stage rows; stacked header so titles are not squeezed by trailing controls.
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        AppIcon(
                          expanded ? GudgideIcon.collapse : GudgideIcon.expand,
                          color: GudGideChromeText.color(context),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          expandLabel,
                          style: GudGideChromeText.description(context)
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        _StatusPill(status: status, planLocked: planLocked),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Why: stage title stays full-contrast — this is what members act on.
                    Text(stageTitle, style: textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text(
                      stage.summary,
                      style: GudGideChromeText.description(context),
                    ),
                  ],
                ),
              ),
            ),
            if (expanded) ...[
              const Divider(height: 1),
              if (planLocked) _PlusLockedNotice(onUpgrade: onUpgrade),
              if (status == JourneyStageUiStatus.comingSoon)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Coming soon — you cannot open this stage yet.',
                    style: GudGideChromeText.body(context),
                  ),
                )
              else if (stage.educationOnly &&
                  status == JourneyStageUiStatus.active)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(
                    'This stage is for learning only. gudgide does not move money, '
                    'invest for you, or run a trade marketplace yet. Complete the '
                    'tasks to stay informed.',
                    style: GudGideChromeText.body(context),
                  ),
                ),
              // Why: catalogue updates and veteran backfill use the same sequence
              // list — verified checks + open steps in order. No catch-up chrome.
              if (status != JourneyStageUiStatus.comingSoon) ...[
                if (tasks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'No tasks for your pathway yet. Check your pathway in Settings.',
                      style: GudGideChromeText.body(context),
                    ),
                  )
                else
                  ...tasks.map((task) {
                    return ListTile(
                      dense: true,
                      leading: AppIcon(_taskIcon(task.status)),
                      title: Text(task.def.title),
                      subtitle: Text(_taskSubtitle(task, stage.educationOnly)),
                      onTap: () => onTaskTap(task),
                    );
                  }),
              ],
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  GudgideIcon _taskIcon(JourneyTaskStatus status) {
    switch (status) {
      case JourneyTaskStatus.verified:
      case JourneyTaskStatus.selfAttested:
        return GudgideIcon.checkCircle;
      case JourneyTaskStatus.submitted:
      case JourneyTaskStatus.needsRevision:
        // Why: gg_pending is three dots — Stages subtitle must say why, or
        // members read a failed check as a broken checkmark.
        return GudgideIcon.pending;
      case JourneyTaskStatus.available:
        return GudgideIcon.radioOn;
      case JourneyTaskStatus.locked:
        return GudgideIcon.lock;
    }
  }

  String _taskSubtitle(JourneyTaskState task, bool educationOnly) {
    final kind = _kindLabel(task.def.kind);
    final base = educationOnly ? '$kind · learning' : kind;
    switch (task.status) {
      case JourneyTaskStatus.verified:
        return '$base · checked';
      case JourneyTaskStatus.selfAttested:
        return '$base · self-attested (no medal weight)';
      case JourneyTaskStatus.needsRevision:
        // Why: cosmetic revisions stay non-blocking — member can keep other steps.
        final sev = task.revisionSeverity;
        if (sev == RevisionSeverity.cosmetic) {
          return '$base · small tweak (you can keep going)';
        }
        if (sev == RevisionSeverity.corrective) {
          return '$base · needs a careful rewrite';
        }
        return '$base · needs more detail';
      case JourneyTaskStatus.submitted:
        return '$base · checking';
      case JourneyTaskStatus.available:
      case JourneyTaskStatus.locked:
        return base;
    }
  }

  String _kindLabel(JourneyTaskKind kind) {
    switch (kind) {
      case JourneyTaskKind.learn:
        return 'Read and learn';
      case JourneyTaskKind.submitText:
        return 'Write an answer';
      case JourneyTaskKind.submitFile:
        return 'Upload a file';
      case JourneyTaskKind.calculator:
        return 'Choose your path';
      case JourneyTaskKind.advisorCheckpoint:
        return 'Book an advisor check';
    }
  }

}

/// Shown on Stages 2–7 for Free members. Tasks stay locked (the rules reject
/// writes for them), so this points to Plus instead of a dead end.
class _PlusLockedNotice extends StatelessWidget {
  const _PlusLockedNotice({required this.onUpgrade});

  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Stages 2–7 are part of gudgide Plus',
            style: GudGideChromeText.sectionTitle(context),
          ),
          const SizedBox(height: 4),
          Text(
            'Stage 1 stays free. Plus unlocks the rest of the Journey and the '
            'Journey chat rooms.',
            style: GudGideChromeText.body(context),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: onUpgrade,
              child: const Text('See Plus'),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status, required this.planLocked});

  final JourneyStageUiStatus status;
  final bool planLocked;

  @override
  Widget build(BuildContext context) {
    final (label, color) = planLocked
        ? ('Plus', Theme.of(context).colorScheme.primary)
        : switch (status) {
            JourneyStageUiStatus.completed => ('Completed', Colors.green),
            JourneyStageUiStatus.active => (
              'In progress',
              Theme.of(context).colorScheme.primary,
            ),
            JourneyStageUiStatus.comingSoon => ('Coming soon', Colors.orange),
            JourneyStageUiStatus.skippedUnverified => (
              'You jumped ahead',
              Theme.of(context).colorScheme.tertiary,
            ),
            JourneyStageUiStatus.locked => (
              'Locked',
              Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          };
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(color: color),
      ),
    );
  }
}

/// Lightweight confetti (no package) — honour reduced motion at call site.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    const colors = <Color>[
      Color(0xFFE8B86D),
      Color(0xFF2F6F4E),
      Color(0xFF1F3A5F),
      Color(0xFFC45C26),
    ];
    for (var i = 0; i < 28; i++) {
      final x = (i * 47 % 100) / 100 * size.width;
      final y = ((i * 31 % 100) / 100 + t) * size.height * 0.55;
      paint.color = colors[i % colors.length].withValues(alpha: 1 - t);
      canvas.drawCircle(Offset(x, y), 3 + (i % 3).toDouble(), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.t != t;
}
