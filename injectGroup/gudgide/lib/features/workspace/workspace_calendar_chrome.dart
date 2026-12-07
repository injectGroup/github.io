import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';

/// Day / week / month calendar chrome that sits on the scaffold background.
enum WorkspaceCalendarView { day, week, month }

class WorkspaceCalendarChrome extends StatelessWidget {
  const WorkspaceCalendarChrome({
    super.key,
    required this.selectedDay,
    required this.view,
    required this.events,
    required this.onSelectDay,
    required this.onViewChanged,
    this.streakLabel,
    this.streakPaused = false,
  });

  final DateTime selectedDay;
  final WorkspaceCalendarView view;
  final List<WorkspaceCalendarEvent> events;
  final ValueChanged<DateTime> onSelectDay;
  final ValueChanged<WorkspaceCalendarView> onViewChanged;
  final String? streakLabel;
  final bool streakPaused;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final monthLabel =
        '${_monthName(selectedDay.month)} ${selectedDay.year}';

    // Why: the title is the month, so these arrows always change month.
    // Day and week strips still pick a day inside the month on screen.
    final shiftBack = shiftCalendarFocus(
      day: selectedDay,
      view: WorkspaceCalendarView.month,
      direction: -1,
    );
    final shiftForward = shiftCalendarFocus(
      day: selectedDay,
      view: WorkspaceCalendarView.month,
      direction: 1,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: () => onSelectDay(shiftBack),
                icon: const Icon(Icons.chevron_left),
              ),
              Expanded(
                child: Text(
                  monthLabel,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: () => onSelectDay(shiftForward),
                icon: const Icon(Icons.chevron_right),
              ),
              if (streakLabel != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: streakPaused
                        ? scheme.errorContainer.withValues(alpha: 0.55)
                        : GudGideColors.goldBright.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppIcon(
                        streakPaused
                            ? GudgideIcon.pause
                            : GudgideIcon.fire,
                        size: 14,
                        color: streakPaused
                            ? scheme.error
                            : GudGideColors.goldBright,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        streakLabel!,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: streakPaused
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
          const SizedBox(height: 4),
          SegmentedButton<WorkspaceCalendarView>(
            segments: const [
              ButtonSegment(
                value: WorkspaceCalendarView.day,
                label: Text('Day'),
                icon: AppIcon(GudgideIcon.calendarDay, size: 16),
              ),
              ButtonSegment(
                value: WorkspaceCalendarView.week,
                label: Text('Week'),
                icon: AppIcon(GudgideIcon.calendarWeek, size: 16),
              ),
              ButtonSegment(
                value: WorkspaceCalendarView.month,
                label: Text('Month'),
                icon: AppIcon(GudgideIcon.calendarMonth, size: 16),
              ),
            ],
            selected: {view},
            onSelectionChanged: (next) {
              if (next.isEmpty) return;
              onViewChanged(next.first);
            },
            style: ButtonStyle(
              visualDensity: VisualDensity.compact,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
          const SizedBox(height: 10),
          if (view == WorkspaceCalendarView.month)
            _MonthGrid(
              selectedDay: selectedDay,
              events: events,
              onSelectDay: onSelectDay,
            )
          else
            _WeekStrip(
              selectedDay: selectedDay,
              events: events,
              onSelectDay: onSelectDay,
            ),
        ],
      ),
    );
  }

  static String _monthName(int m) {
    const names = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return names[m - 1];
  }
}

class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.selectedDay,
    required this.events,
    required this.onSelectDay,
  });

  final DateTime selectedDay;
  final List<WorkspaceCalendarEvent> events;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final weekStart = _startOfWeek(selectedDay);
    final days = List.generate(7, (i) => weekStart.add(Duration(days: i)));
    final eventDays = _eventDayKeys(events);

    return Row(
      children: [
        for (final day in days)
          Expanded(
            child: _DayCell(
              day: day,
              selected: _sameDay(day, selectedDay),
              hasEvents: eventDays.contains(_dayKey(day)),
              scheme: scheme,
              onTap: () => onSelectDay(DateTime(day.year, day.month, day.day)),
            ),
          ),
      ],
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.selectedDay,
    required this.events,
    required this.onSelectDay,
  });

  final DateTime selectedDay;
  final List<WorkspaceCalendarEvent> events;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final first = DateTime(selectedDay.year, selectedDay.month, 1);
    final daysInMonth = DateTime(selectedDay.year, selectedDay.month + 1, 0).day;
    final leading = first.weekday % 7; // Sunday-first
    final eventDays = _eventDayKeys(events);
    const labels = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];

    return Column(
      children: [
        Row(
          children: [
            for (final label in labels)
              Expanded(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4,
                      ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        for (var row = 0; row < 6; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final index = row * 7 + col;
                        final dayNum = index - leading + 1;
                        // Why: DateTime normalises day 0 / day 32 into the
                        // neighbouring month so those cells can be opened.
                        final day = DateTime(
                          selectedDay.year,
                          selectedDay.month,
                          dayNum,
                        );
                        final inMonth = dayNum >= 1 && dayNum <= daysInMonth;
                        return _DayCell(
                          day: day,
                          selected: inMonth && _sameDay(day, selectedDay),
                          hasEvents: eventDays.contains(_dayKey(day)),
                          scheme: scheme,
                          compact: true,
                          muted: !inMonth,
                          onTap: () => onSelectDay(
                            DateTime(day.year, day.month, day.day),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.selected,
    required this.hasEvents,
    required this.scheme,
    required this.onTap,
    this.compact = false,
    this.muted = false,
  });

  final DateTime day;
  final bool selected;
  final bool hasEvents;
  final ColorScheme scheme;
  final VoidCallback onTap;
  final bool compact;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    const labels = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];
    final label = labels[day.weekday % 7];
    final fg = muted
        ? scheme.onSurfaceVariant.withValues(alpha: 0.45)
        : selected
            ? scheme.onSurface
            : scheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 4 : 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!compact)
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: fg.withValues(alpha: selected ? 1 : 0.75),
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.5,
                    ),
              ),
            if (!compact) const SizedBox(height: 4),
            Text(
              '${day.day}',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                    fontSize: compact ? 14 : null,
                  ),
            ),
            const SizedBox(height: 3),
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hasEvents
                    ? (selected ? scheme.primary : GudGideColors.goldBright)
                    : Colors.transparent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact schedule chips under the date strip for the selected day.
class WorkspaceSelectedDaySchedule extends StatelessWidget {
  const WorkspaceSelectedDaySchedule({
    super.key,
    required this.events,
    this.onEventTap,
  });

  final List<WorkspaceCalendarEvent> events;
  final ValueChanged<WorkspaceCalendarEvent>? onEventTap;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: SizedBox(
        height: 36,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: events.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final e = events[i];
            final accent = e.isMissed
                ? scheme.error
                : e.status == WorkspaceEventStatus.done
                    ? scheme.tertiary
                    : scheme.primary;
            return ActionChip(
              avatar: AppIcon(GudgideIcon.schedule, size: 16, color: accent),
              label: Text(e.title, overflow: TextOverflow.ellipsis),
              onPressed: onEventTap == null ? null : () => onEventTap!(e),
            );
          },
        ),
      ),
    );
  }
}

/// Moves the focused civil day by one day, one week, or one month.
///
/// Month steps keep the same day-of-month and clamp when the target month
/// is shorter (31 Jan → 28/29 Feb).
DateTime shiftCalendarFocus({
  required DateTime day,
  required WorkspaceCalendarView view,
  required int direction,
}) {
  final d = DateTime(day.year, day.month, day.day);
  switch (view) {
    case WorkspaceCalendarView.day:
      return d.add(Duration(days: direction));
    case WorkspaceCalendarView.week:
      return d.add(Duration(days: 7 * direction));
    case WorkspaceCalendarView.month:
      final target = DateTime(d.year, d.month + direction, 1);
      final lastDay = DateTime(target.year, target.month + 1, 0).day;
      final dayNum = d.day > lastDay ? lastDay : d.day;
      return DateTime(target.year, target.month, dayNum);
  }
}

DateTime _startOfWeek(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  return d.subtract(Duration(days: d.weekday % 7));
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String _dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

Set<String> _eventDayKeys(List<WorkspaceCalendarEvent> events) {
  return {
    for (final e in events) _dayKey(e.dueAt.toLocal()),
  };
}
