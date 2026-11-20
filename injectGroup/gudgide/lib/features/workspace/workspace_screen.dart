import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/feature_flags.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/plan/plan_screen.dart';
import 'package:gudgide/features/workspace/workspace_calendar_chrome.dart';
import 'package:gudgide/features/workspace/workspace_calendar_section.dart';
import 'package:gudgide/features/workspace/workspace_day_chat_pane.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_notes_screen.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/keyboard_gap.dart';

/// Primary shell tab: calendar-first accountability + day AI + notes screen.
class WorkspaceScreen extends StatefulWidget {
  const WorkspaceScreen({super.key, required this.session});

  final SessionState session;

  @override
  State<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends State<WorkspaceScreen> {
  final _service = WorkspaceService();
  late DateTime _selectedDay;
  late DateTime _month;
  WorkspaceCalendarView _view = WorkspaceCalendarView.day;
  bool _bootstrapped = false;
  bool _refreshing = false;

  SessionState get session => widget.session;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDay = DateTime(now.year, now.month, now.day);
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

  Future<void> _ensureMonthFor(DateTime day) async {
    final month = DateTime(day.year, day.month);
    if (month.year == _month.year && month.month == _month.month) return;
    setState(() => _month = month);
    try {
      await _service.ensureMonthAndMirrorJourney(session, month: month);
    } catch (e) {
      debugPrint('workspace_ensure_month: $e');
    }
  }

  void _selectDay(DateTime day) {
    final next = DateTime(day.year, day.month, day.day);
    setState(() => _selectedDay = next);
    _ensureMonthFor(next);
  }

  Future<void> _refreshTimeline() async {
    final messenger = TopNoticeMessenger.of(context);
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
          maxLength: 60,
          buildCounter: nearLimitCounter,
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
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Target saved — calendar rebuilt.')),
      );
      setState(() {});
    } catch (e) {
      debugPrint('workspace_set_target: $e');
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save target.')),
      );
    }
  }

  List<WorkspaceCalendarEvent> _eventsForDay(
    List<WorkspaceCalendarEvent> all,
    DateTime day,
  ) {
    return all.where((e) {
      final local = e.dueAt.toLocal();
      return local.year == day.year &&
          local.month == day.month &&
          local.day == day.day;
    }).toList();
  }

  List<WorkspaceCalendarEvent> _eventsForWeek(
    List<WorkspaceCalendarEvent> all,
    DateTime day,
  ) {
    final start = DateTime(day.year, day.month, day.day)
        .subtract(Duration(days: day.weekday % 7));
    final end = start.add(const Duration(days: 7));
    return all.where((e) {
      final local = e.dueAt.toLocal();
      final d = DateTime(local.year, local.month, local.day);
      return !d.isBefore(start) && d.isBefore(end);
    }).toList();
  }

  /// Agenda list/stats follow the chrome: Day = selected day only, Week =
  /// that week, Month = full month. Items appear under the matching date.
  List<WorkspaceCalendarEvent> _visibleEvents(
    List<WorkspaceCalendarEvent> all,
  ) {
    return switch (_view) {
      WorkspaceCalendarView.day => _eventsForDay(all, _selectedDay),
      WorkspaceCalendarView.week => _eventsForWeek(all, _selectedDay),
      WorkspaceCalendarView.month => all,
    };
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
            final dayEvents = _eventsForDay(doc.events, _selectedDay);
            final visible = _visibleEvents(doc.events);
            final streakLabel = meta.consistencyStreak > 0 || meta.streakPaused
                ? (meta.streakPaused
                    ? 'Paused · ${meta.consistencyStreak}d'
                    : '${meta.consistencyStreak}d')
                : null;

            return Stack(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    WorkspaceCalendarChrome(
                      selectedDay: _selectedDay,
                      view: _view,
                      events: doc.events,
                      streakLabel: streakLabel,
                      streakPaused: meta.streakPaused,
                      onSelectDay: _selectDay,
                      onViewChanged: (v) => setState(() => _view = v),
                      onOpenNotes: () => WorkspaceNotesScreen.open(
                        context,
                        service: _service,
                      ),
                    ),
                    WorkspaceSelectedDaySchedule(
                      events: dayEvents,
                      onEventTap: (e) =>
                          openWorkspaceEvent(context, session, e),
                    ),
                    if (meta.isFallingBehind)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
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
                                          'Move the dates that slipped and ask the guide '
                                          'to help you re-plan.',
                                  style:
                                      Theme.of(context).textTheme.bodyMedium,
                                ),
                              ),
                              // Why: the rescue call is an advisor booking, hidden in v1.
                              if (FeatureFlags.advisors) ...[
                                const SizedBox(height: 10),
                                FilledButton.icon(
                                  onPressed: () => PlanScreen.open(
                                    context,
                                    session,
                                  ),
                                  icon: const AppIcon(GudgideIcon.supportAgent),
                                  label: const Text(
                                    'Book 15-minute rescue call',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    Expanded(
                      child: !_bootstrapped && !monthSnap.hasData
                          ? const Center(child: CircularProgressIndicator())
                          : ListView(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                12,
                                16,
                                12,
                              ),
                              children: [
                                WorkspaceCalendarSection(
                                  session: session,
                                  doc: doc,
                                  visibleEvents: visible,
                                  service: _service,
                                ),
                              ],
                            ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        12,
                        0,
                        12,
                        keyboardAwareGap(context, resting: 0),
                      ),
                      child: SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.26,
                        child: WorkspaceDayChatPane(
                          session: session,
                          selectedDay: _selectedDay,
                          dayEvents: dayEvents,
                        ),
                      ),
                    ),
                    // Why: these buttons would sit as a dead band between the
                    // day chat input and the keyboard; they return when it closes.
                    if (!isKeyboardOpen(context))
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilledButton.tonalIcon(
                              onPressed: _setTarget,
                              icon: const AppIcon(GudgideIcon.flag, filled: true, size: 18),
                              label: const Text('Arrival target'),
                            ),
                            OutlinedButton.icon(
                              onPressed: _refreshTimeline,
                              icon: const AppIcon(GudgideIcon.refresh, size: 18),
                              label: const Text('Refresh timeline'),
                            ),
                          ],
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
  }
}
