import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme_controller.dart';
import 'package:gudgide/features/journey/journey_catalog.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/task_workspace_sheet.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/settings/settings_screen.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/widgets/bot_avatar.dart';
import 'package:gudgide/widgets/feedback_screen.dart';

class JourneyScreen extends StatefulWidget {
  const JourneyScreen({
    super.key,
    required this.session,
    this.themeController,
  });

  final SessionState session;
  final ThemeController? themeController;

  @override
  State<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends State<JourneyScreen> {
  final _journeyService = JourneyService();
  bool _loading = true;
  String? _expandedStageId;

  SessionState get session => widget.session;

  @override
  void initState() {
    super.initState();
    session.addListener(_onSession);
    _bootstrap();
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    super.dispose();
  }

  void _onSession() {
    if (mounted) setState(() {});
  }

  Future<void> _bootstrap() async {
    try {
      final progress = await _journeyService.ensureSeeded(session);
      if (!mounted) return;
      setState(() {
        _expandedStageId = progress.activeStageId;
        _loading = false;
      });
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        _header(context, progress),
        const SizedBox(height: 8),
        Text(
          'Stage progress · ${session.readinessStage ?? 'Readiness not set'}',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        Text(
          'Corridor: ${session.corridor == Corridor.nigeria ? 'Nigeria' : 'United Kingdom'}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        if (progress.targetRelocationLabel != null &&
            progress.targetRelocationLabel!.isNotEmpty)
          Text(
            'Target: ${progress.targetRelocationLabel}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        const SizedBox(height: 12),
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
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Change guide / pathway'),
            ),
            OutlinedButton.icon(
              onPressed: () => _downloadDossier(progress),
              icon: const Icon(Icons.download_outlined),
              label: const Text('Download Relocation Dossier'),
            ),
            if (progress.arrivedAt == null &&
                progress.statusFor('stage-3') == JourneyStageUiStatus.completed)
              FilledButton.tonal(
                onPressed: () async {
                  await _journeyService.markArrived(session);
                },
                child: const Text('Mark arrived'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Share stage wins in community chat'),
          subtitle: const Text(
            'Optional. Requires full identity for community posts.',
          ),
          value: progress.shareStageWinInChat,
          onChanged: (v) => _journeyService.setShareStageWinInChat(session, v),
        ),
        const SizedBox(height: 8),
        ...JourneyCatalog.stages.map((stage) {
          return _StageCard(
            stage: stage,
            progress: progress,
            expanded: _expandedStageId == stage.id,
            onToggle: () {
              setState(() {
                _expandedStageId =
                    _expandedStageId == stage.id ? null : stage.id;
              });
            },
            onTaskTap: (task) {
              final status = progress.statusFor(stage.id);
              if (status == JourneyStageUiStatus.comingSoon) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'This Journey stage is Coming soon.',
                    ),
                  ),
                );
                return;
              }
              if (status == JourneyStageUiStatus.locked) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Complete the active stage to unlock this one.'),
                  ),
                );
                return;
              }
              TaskWorkspaceSheet.open(
                context,
                session: session,
                task: task,
                journeyService: _journeyService,
              );
            },
          );
        }),
        if (session.badges.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('Badges', style: Theme.of(context).textTheme.labelLarge),
          Wrap(
            spacing: 8,
            children: session.badges
                .map((b) => Chip(label: Text(b)))
                .toList(),
          ),
        ],
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => PlanScreen.open(context, session),
          child: const Text('View Plan & Plus billing'),
        ),
      ],
    );
  }

  Widget _header(BuildContext context, JourneyProgress progress) {
    return Row(
      children: [
        const BotAvatar(shape: BotShape.circle, size: 40),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Journey',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                session.pathway?.label ?? 'Pathway not set',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => showMenuFeedback(context, session, 'Journey'),
          icon: const Icon(Icons.rate_review_outlined),
        ),
      ],
    );
  }

  Future<void> _downloadDossier(JourneyProgress progress) async {
    final md = _journeyService.buildDossierMarkdown(progress);
    await Clipboard.setData(ClipboardData(text: md));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Relocation dossier (Markdown) copied to clipboard.',
        ),
      ),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard({
    required this.stage,
    required this.progress,
    required this.expanded,
    required this.onToggle,
    required this.onTaskTap,
  });

  final JourneyStageDef stage;
  final JourneyProgress progress;
  final bool expanded;
  final VoidCallback onToggle;
  final void Function(JourneyTaskState task) onTaskTap;

  @override
  Widget build(BuildContext context) {
    final status = progress.statusFor(stage.id);
    final tasks = progress.tasksForStage(stage.id);
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        child: Column(
          children: [
            ListTile(
              onTap: onToggle,
              title: Text('Stage ${stage.number} · ${stage.title}'),
              subtitle: Text(stage.summary),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _StatusPill(status: status),
                  Icon(expanded ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
            if (expanded) ...[
              const Divider(height: 1),
              if (status == JourneyStageUiStatus.comingSoon)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Coming soon — education and tools for this stage are inventoried but not interactive yet. Remittance and investment products remain deferred.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                )
              else if (tasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No tasks for your pathway and tracks yet.'),
                )
              else
                ...tasks.map((task) {
                  return ListTile(
                    dense: true,
                    leading: Icon(_taskIcon(task.status)),
                    title: Text(task.def.title),
                    subtitle: Text(_kindLabel(task.def.kind)),
                    onTap: () => onTaskTap(task),
                  );
                }),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    );
  }

  IconData _taskIcon(JourneyTaskStatus status) {
    switch (status) {
      case JourneyTaskStatus.verified:
        return Icons.check_circle;
      case JourneyTaskStatus.submitted:
      case JourneyTaskStatus.needsRevision:
        return Icons.pending;
      case JourneyTaskStatus.available:
        return Icons.radio_button_checked;
      case JourneyTaskStatus.locked:
        return Icons.lock_outline;
    }
  }

  String _kindLabel(JourneyTaskKind kind) {
    switch (kind) {
      case JourneyTaskKind.learn:
        return 'Learn';
      case JourneyTaskKind.submitText:
        return 'Submit text';
      case JourneyTaskKind.submitFile:
        return 'Submit file';
      case JourneyTaskKind.calculator:
        return 'Calculator / track choice';
      case JourneyTaskKind.advisorCheckpoint:
        return 'Advisor checkpoint';
    }
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final JourneyStageUiStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      JourneyStageUiStatus.completed => ('Completed', Colors.green),
      JourneyStageUiStatus.active => ('Active', Theme.of(context).colorScheme.primary),
      JourneyStageUiStatus.comingSoon => ('Coming soon', Colors.orange),
      JourneyStageUiStatus.locked => (
          'Locked',
          Theme.of(context).colorScheme.onSurfaceVariant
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
