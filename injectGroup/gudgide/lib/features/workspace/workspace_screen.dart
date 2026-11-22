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
import 'package:gudgide/features/workspace/workspace_documents_section.dart';
import 'package:gudgide/features/workspace/workspace_focus.dart';
import 'package:gudgide/features/workspace/workspace_goals_section.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_notes_section.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/bot_avatar.dart';

/// Primary shell tab: Calendar · Goals · Documents · Notes (Admin-style bottom bar).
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
  WorkspaceSection _section = WorkspaceSection.calendar;
  bool _bootstrapped = false;
  bool _refreshing = false;
  bool _dayChatOpen = false;

  SessionState get session => widget.session;

  static const _tabs = <({WorkspaceSection section, String label, GudgideIcon icon})>[
    (section: WorkspaceSection.calendar, label: 'Calendar', icon: GudgideIcon.event),
    (section: WorkspaceSection.goals, label: 'Goals', icon: GudgideIcon.flag),
    (
      section: WorkspaceSection.documents,
      label: 'Documents',
      icon: GudgideIcon.document,
    ),
    (section: WorkspaceSection.notes, label: 'Notes', icon: GudgideIcon.note),
  ];

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDay = DateTime(now.year, now.month, now.day);
    _month = DateTime(now.year, now.month);
    session.addListener(_onSession);
    WorkspaceFocus.pending.addListener(_onFocus);
    _consumeFocus();
    _bootstrap();
  }

  @override
  void dispose() {
    session.removeListener(_onSession);
    WorkspaceFocus.pending.removeListener(_onFocus);
    super.dispose();
  }

  void _onSession() {
    if (mounted) setState(() {});
  }

  void _onFocus() => _consumeFocus();

  void _consumeFocus() {
    final next = WorkspaceFocus.take();
    if (next == null || !mounted) return;
    setState(() => _section = next);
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

  Future<void> _addTask() async {
    final titleCtrl = TextEditingController();
    var due = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day,
      12,
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Add task'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: titleCtrl,
                    maxLength: 120,
                    buildCounter: nearLimitCounter,
                    decoration: const InputDecoration(
                      labelText: 'Title',
                      hintText: 'e.g. Book TB test',
                    ),
                    autofocus: true,
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Date and time'),
                    subtitle: Text(
                      '${due.year}-${due.month.toString().padLeft(2, '0')}-${due.day.toString().padLeft(2, '0')} '
                      '${due.hour.toString().padLeft(2, '0')}:${due.minute.toString().padLeft(2, '0')}',
                    ),
                    trailing: const AppIcon(GudgideIcon.event),
                    onTap: () async {
                      final date = await showDatePicker(
                        context: ctx,
                        initialDate: due,
                        firstDate: DateTime(DateTime.now().year - 1),
                        lastDate: DateTime(DateTime.now().year + 5),
                      );
                      if (date == null || !ctx.mounted) return;
                      final time = await showTimePicker(
                        context: ctx,
                        initialTime: TimeOfDay.fromDateTime(due),
                      );
                      if (!ctx.mounted) return;
                      setLocal(() {
                        due = DateTime(
                          date.year,
                          date.month,
                          date.day,
                          time?.hour ?? 12,
                          time?.minute ?? 0,
                        );
                      });
                    },
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );
    final title = titleCtrl.text.trim();
    titleCtrl.dispose();
    if (saved != true || title.isEmpty || !mounted) return;
    try {
      await _service.addManualEvent(
        session: session,
        title: title,
        dueAt: due,
      );
      if (!mounted) return;
      setState(() {
        _selectedDay = DateTime(due.year, due.month, due.day);
        _month = DateTime(due.year, due.month);
      });
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Task added to your calendar.')),
      );
    } catch (e) {
      debugPrint('workspace_add_task: $e');
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not add task.')),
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

  List<WorkspaceCalendarEvent> _visibleEvents(
    List<WorkspaceCalendarEvent> all,
  ) {
    return switch (_view) {
      WorkspaceCalendarView.day => _eventsForDay(all, _selectedDay),
      WorkspaceCalendarView.week => _eventsForWeek(all, _selectedDay),
      WorkspaceCalendarView.month => all,
    };
  }

  Widget _buildCalendar() {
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
            final scheme = Theme.of(context).colorScheme;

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
                    // Why: keep pane mounted (maintainState) so day threads survive collapse.
                    Visibility(
                      visible: _dayChatOpen,
                      maintainState: true,
                      maintainAnimation: false,
                      maintainSize: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                        child: SizedBox(
                          height: MediaQuery.sizeOf(context).height * 0.28,
                          child: WorkspaceDayChatPane(
                            session: session,
                            selectedDay: _selectedDay,
                            dayEvents: dayEvents,
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                      child: _CalendarActionBar(
                        selectedDay: _selectedDay,
                        dayChatOpen: _dayChatOpen,
                        onToggleDayChat: () =>
                            setState(() => _dayChatOpen = !_dayChatOpen),
                        onAddTask: _addTask,
                        onSetTarget: _setTarget,
                        onRefresh: _refreshTimeline,
                        refreshing: _refreshing,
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

  Widget _buildNotes() {
    return StreamBuilder(
      stream: _service.watchNotes(),
      builder: (context, snap) {
        final notes = snap.data ?? const [];
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            const AppSectionIntro(
              title: 'Notes',
              child: Text(
                'Capture research for housing, courses, and bank tips. '
                'Paste & Organize removes personal details before saving.',
              ),
            ),
            const SizedBox(height: 8),
            AppSectionCard(
              title: 'Scratchpad',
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
  }

  @override
  Widget build(BuildContext context) {
    final index =
        _tabs.indexWhere((t) => t.section == _section).clamp(0, _tabs.length - 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: IndexedStack(
            // Why: must match `_tabs` order — Calendar · Goals · Documents · Notes.
            index: index,
            children: [
              _buildCalendar(),
              WorkspaceGoalsSection(
                session: session,
                service: _service,
              ),
              WorkspaceDocumentsSection(
                session: session,
                service: _service,
              ),
              _buildNotes(),
            ],
          ),
        ),
        _WorkspaceSectionBottomBar(
          tabs: _tabs,
          selectedIndex: index,
          onSelect: (i) => setState(() => _section = _tabs[i].section),
        ),
      ],
    );
  }
}

/// One-line icon actions: day AI · add · arrival target · refresh.
class _CalendarActionBar extends StatelessWidget {
  const _CalendarActionBar({
    required this.selectedDay,
    required this.dayChatOpen,
    required this.onToggleDayChat,
    required this.onAddTask,
    required this.onSetTarget,
    required this.onRefresh,
    required this.refreshing,
  });

  final DateTime selectedDay;
  final bool dayChatOpen;
  final VoidCallback onToggleDayChat;
  final VoidCallback onAddTask;
  final VoidCallback onSetTarget;
  final VoidCallback onRefresh;
  final bool refreshing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final isToday = selectedDay.year == now.year &&
        selectedDay.month == now.month &&
        selectedDay.day == now.day;
    final dayChatTooltip = dayChatOpen
        ? 'Hide day conversation'
        : (isToday ? "Today's conversation" : 'Day conversation');

    return Row(
      children: [
        Expanded(
          child: Tooltip(
            message: dayChatTooltip,
            child: InkWell(
              onTap: onToggleDayChat,
              borderRadius: BorderRadius.circular(20),
              child: Ink(
                height: 40,
                decoration: BoxDecoration(
                  color: dayChatOpen
                      ? scheme.primary.withValues(alpha: 0.18)
                      : scheme.secondaryContainer.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(20),
                  border: dayChatOpen
                      ? Border.all(color: scheme.primary.withValues(alpha: 0.45))
                      : null,
                ),
                child: Center(
                  child: BotAvatar(
                    shape: BotShape.square,
                    size: 28,
                    animate: dayChatOpen,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: IconButton.filledTonal(
            onPressed: onAddTask,
            tooltip: 'Add task',
            style: IconButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(40, 40),
            ),
            icon: const AppIcon(GudgideIcon.add, filled: true, size: 20),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: IconButton.filledTonal(
            onPressed: onSetTarget,
            tooltip: 'Arrival target',
            style: IconButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(40, 40),
            ),
            icon: const AppIcon(GudgideIcon.flag, filled: true, size: 20),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: IconButton.outlined(
            onPressed: refreshing ? null : onRefresh,
            tooltip: 'Refresh timeline',
            style: IconButton.styleFrom(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              minimumSize: const Size(40, 40),
            ),
            icon: refreshing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.primary,
                    ),
                  )
                : const AppIcon(GudgideIcon.refresh, size: 20),
          ),
        ),
      ],
    );
  }
}

/// Custom Workspace section bar — Admin / Discover category-bar language.
class _WorkspaceSectionBottomBar extends StatelessWidget {
  const _WorkspaceSectionBottomBar({
    required this.tabs,
    required this.selectedIndex,
    required this.onSelect,
  });

  final List<({WorkspaceSection section, String label, GudgideIcon icon})> tabs;
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerLowest,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: scheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              for (var i = 0; i < tabs.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onSelect(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: i == selectedIndex
                                  ? scheme.primary.withValues(alpha: 0.18)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: AppIcon(
                              tabs[i].icon,
                              size: 22,
                              color: i == selectedIndex
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            tabs[i].label,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: i == selectedIndex
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                  fontWeight: i == selectedIndex
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
