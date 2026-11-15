import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/workspace/workspace_calendar_section.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_motion.dart';
import 'package:gudgide/features/workspace/workspace_notes_section.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/feedback_screen.dart';

/// Primary shell tab: accountability calendar + smart notes.
class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({super.key, required this.session});

  final SessionState session;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  final _service = WorkspaceService();
  late DateTime _month;
  bool _bootstrapped = false;
  bool _refreshing = false;

  SessionState get session => widget.session;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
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
      await _service.ensureMonthAndMirrorJourney(session, month: _month);
    } catch (e) {
      debugPrint('workspace_bootstrap: $e');
    }
    if (mounted) setState(() => _bootstrapped = true);
  }

  Future<void> _refreshTimeline() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _refreshing = true);
    try {
      await _service.rebuildCalendar();
      await _service.ensureMonthAndMirrorJourney(session, month: _month);
      messenger.showSnackBar(
        const SnackBar(content: Text('Timeline refreshed from rules + Journey.')),
      );
    } catch (e) {
      debugPrint('workspace_refresh: $e');
      await _service.ensureMonthAndMirrorJourney(session, month: _month);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Using Journey mirror (AI rebuild unavailable). Try again later.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  Future<void> _setTarget() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: session.journey?.targetArrivalAt ??
          DateTime(now.year, now.month + 6, 1),
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
      helpText: 'Target arrival / intake date',
    );
    if (picked == null || !mounted) return;
    final labelCtrl = TextEditingController(
      text: session.journey?.targetRelocationLabel ?? 'September intake',
    );
    final label = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Relocation target'),
        content: TextField(
          controller: labelCtrl,
          decoration: const InputDecoration(
            labelText: 'Label',
            hintText: 'e.g. UK September intake',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, labelCtrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    labelCtrl.dispose();
    if (label == null || !mounted) return;
    try {
      await _service.setTargetArrival(
        session: session,
        arrivalAt: DateTime.utc(picked.year, picked.month, picked.day, 12),
        label: label.isEmpty ? null : label,
      );
      await _service.ensureMonthAndMirrorJourney(session, month: _month);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Target saved — calendar rebuilt.')),
      );
      setState(() {});
    } catch (e) {
      debugPrint('workspace_set_target: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save target.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<WorkspaceMetaState>(
      stream: _service.watchMeta(),
      builder: (context, metaSnap) {
        final meta = metaSnap.data ?? WorkspaceMetaState();
        return StreamBuilder<WorkspaceMonthDoc>(
          stream: _service.watchMonth(_month),
          builder: (context, monthSnap) {
            final doc = monthSnap.data ??
                WorkspaceMonthDoc(
                  monthId: WorkspaceMonthDoc.monthIdFor(_month),
                );
            return StreamBuilder<List<WorkspaceNote>>(
              stream: _service.watchNotes(),
              builder: (context, notesSnap) {
                final notes = notesSnap.data ?? const <WorkspaceNote>[];
                return Stack(
                  children: [
                    ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                      children: [
                        WorkspaceReveal(
                          child: _WorkspaceHeader(
                            scheme: scheme,
                            meta: meta,
                            onFeedback: () => FeedbackScreen.open(
                              context,
                              session,
                              'workspace',
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        WorkspaceReveal(
                          delay: const Duration(milliseconds: 60),
                          child: AppSectionIntro(
                            title: 'About this workspace',
                            child: Text(
                              'Deadlines and research in one place. Journey '
                              'deliverables update your calendar automatically. '
                              'We remove personal details from notes before '
                              'they are saved.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                        ),
                        if (meta.isFallingBehind)
                          WorkspaceReveal(
                            delay: const Duration(milliseconds: 90),
                            child: AppSectionCard(
                              title: 'Falling behind',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: scheme.errorContainer
                                          .withValues(alpha: 0.45),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      meta.rescueCopy ??
                                          'You have missed critical calendar deadlines. '
                                              'Book a short rescue call with a Gudgide Advisor '
                                              'to adjust your timeline.',
                                      style:
                                          Theme.of(context).textTheme.bodyMedium,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  FilledButton.icon(
                                    onPressed: () => PlanScreen.open(
                                      context,
                                      session,
                                    ),
                                    icon: const Icon(Icons.support_agent),
                                    label: const Text(
                                      'Book 15-minute rescue call',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        WorkspaceReveal(
                          delay: const Duration(milliseconds: 120),
                          child: AppSectionCard(
                            title: 'Calendar',
                            bottomPadding: 14,
                            child: !_bootstrapped && !monthSnap.hasData
                                ? const Padding(
                                    padding: EdgeInsets.all(24),
                                    child: Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  )
                                : WorkspaceCalendarSection(
                                    session: session,
                                    month: _month,
                                    doc: doc,
                                    service: _service,
                                    onPrevMonth: () {
                                      setState(() {
                                        _month = DateTime(
                                          _month.year,
                                          _month.month - 1,
                                        );
                                      });
                                      _service.ensureMonthAndMirrorJourney(
                                        session,
                                        month: _month,
                                      );
                                    },
                                    onNextMonth: () {
                                      setState(() {
                                        _month = DateTime(
                                          _month.year,
                                          _month.month + 1,
                                        );
                                      });
                                      _service.ensureMonthAndMirrorJourney(
                                        session,
                                        month: _month,
                                      );
                                    },
                                    onRefreshTimeline: _refreshTimeline,
                                    onSetTarget: _setTarget,
                                  ),
                          ),
                        ),
                        WorkspaceReveal(
                          delay: const Duration(milliseconds: 180),
                          child: AppSectionCard(
                            title: 'Notes',
                            bottomPadding: 14,
                            child: WorkspaceNotesSection(
                              notes: notes,
                              service: _service,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_refreshing)
                      const Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        child: LinearProgressIndicator(minHeight: 2),
                      ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }
}

class _WorkspaceHeader extends StatelessWidget {
  const _WorkspaceHeader({
    required this.scheme,
    required this.meta,
    required this.onFeedback,
  });

  final ColorScheme scheme;
  final WorkspaceMetaState meta;
  final VoidCallback onFeedback;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            GudGideColors.accentCream.withValues(alpha: 0.75),
            scheme.surfaceContainerLowest,
            scheme.primaryContainer.withValues(alpha: 0.35),
          ],
        ),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.calendar_view_month_rounded,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Workspace',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Accountability calendar & smart notes',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                if (meta.consistencyStreak > 0 || meta.streakPaused) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: meta.streakPaused
                          ? scheme.errorContainer.withValues(alpha: 0.55)
                          : GudGideColors.goldBright.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          meta.streakPaused
                              ? Icons.pause_circle_outline
                              : Icons.local_fire_department_rounded,
                          size: 16,
                          color: meta.streakPaused
                              ? scheme.error
                              : GudGideColors.goldBright,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          meta.streakPaused
                              ? 'Streak paused · was ${meta.consistencyStreak}d'
                              : 'Consistency streak · ${meta.consistencyStreak} days',
                          style:
                              Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: meta.streakPaused
                                        ? scheme.error
                                        : GudGideColors.primary,
                                  ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Feedback',
            onPressed: onFeedback,
            icon: const Icon(Icons.feedback_outlined),
          ),
        ],
      ),
    );
  }
}
