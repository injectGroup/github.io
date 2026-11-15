import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/workspace/workspace_calendar_section.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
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
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Workspace',
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Feedback',
                          onPressed: () => FeedbackScreen.open(
                            context,
                            session,
                            'workspace',
                          ),
                          icon: const Icon(Icons.feedback_outlined),
                        ),
                      ],
                    ),
                    if (meta.consistencyStreak > 0 || meta.streakPaused)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          meta.streakPaused
                              ? 'Consistency streak paused · was ${meta.consistencyStreak} days'
                              : 'Consistency streak · ${meta.consistencyStreak} days',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    AppSectionIntro(
                      title: 'About this workspace',
                      child: Text(
                        'Your relocation deadlines and research live here. '
                        'Journey deliverables sync to the calendar; notes are '
                        'PII-checked before they sync to Firestore.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                    if (meta.isFallingBehind)
                      AppSectionCard(
                        title: 'Falling behind',
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              meta.rescueCopy ??
                                  'You have missed critical calendar deadlines. '
                                      'Book a short rescue call with a Gudgide Advisor '
                                      'to adjust your timeline.',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 8),
                            FilledButton.icon(
                              onPressed: () => PlanScreen.open(
                                context,
                                session,
                              ),
                              icon: const Icon(Icons.support_agent),
                              label: const Text('Book 15-minute rescue call'),
                            ),
                          ],
                        ),
                      ),
                    AppSectionCard(
                      title: 'Calendar',
                      bottomPadding: 14,
                      child: !_bootstrapped && !monthSnap.hasData
                          ? const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          : WorkspaceCalendarSection(
                              session: session,
                              month: _month,
                              doc: doc,
                              service: _service,
                              onPrevMonth: () {
                                setState(() {
                                  _month = DateTime(_month.year, _month.month - 1);
                                });
                                _service.ensureMonthAndMirrorJourney(
                                  session,
                                  month: _month,
                                );
                              },
                              onNextMonth: () {
                                setState(() {
                                  _month = DateTime(_month.year, _month.month + 1);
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
                    AppSectionCard(
                      title: 'Notes',
                      bottomPadding: 14,
                      child: WorkspaceNotesSection(
                        notes: notes,
                        service: _service,
                      ),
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
