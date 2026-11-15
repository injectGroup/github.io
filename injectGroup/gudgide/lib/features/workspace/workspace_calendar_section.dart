import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/task_workspace_sheet.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/workspace_service.dart';

class WorkspaceCalendarSection extends StatelessWidget {
  const WorkspaceCalendarSection({
    super.key,
    required this.session,
    required this.month,
    required this.doc,
    required this.service,
    required this.onPrevMonth,
    required this.onNextMonth,
    required this.onRefreshTimeline,
    required this.onSetTarget,
  });

  final SessionState session;
  final DateTime month;
  final WorkspaceMonthDoc doc;
  final WorkspaceService service;
  final VoidCallback onPrevMonth;
  final VoidCallback onNextMonth;
  final VoidCallback onRefreshTimeline;
  final VoidCallback onSetTarget;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = '${_monthName(month.month)} ${month.year}';
    final dueSoon = doc.events
        .where(
          (e) =>
              e.status == WorkspaceEventStatus.pending &&
              e.dueAt.difference(DateTime.now()).inDays <= 7,
        )
        .toList();
    final missed = doc.events.where((e) => e.isMissed).length;
    final done = doc.events
        .where((e) => e.status == WorkspaceEventStatus.done)
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(
              colors: [
                GudGideColors.accentCream.withValues(alpha: 0.55),
                scheme.surfaceContainerHighest.withValues(alpha: 0.2),
              ],
            ),
          ),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: onPrevMonth,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.06, 0),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: Text(
                    label,
                    key: ValueKey(label),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: onNextMonth,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _StatChip(
              icon: Icons.event_available_outlined,
              label: '${doc.events.length} items',
              color: scheme.primary,
            ),
            if (dueSoon.isNotEmpty)
              _StatChip(
                icon: Icons.alarm_rounded,
                label: '${dueSoon.length} due soon',
                color: GudGideColors.goldBright,
              ),
            if (missed > 0)
              _StatChip(
                icon: Icons.error_outline,
                label: '$missed missed',
                color: scheme.error,
              ),
            if (done > 0)
              _StatChip(
                icon: Icons.check_circle_outline,
                label: '$done done',
                color: scheme.tertiary,
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: onSetTarget,
              icon: const Icon(Icons.flag_rounded, size: 18),
              label: const Text('Arrival target'),
            ),
            OutlinedButton.icon(
              onPressed: onRefreshTimeline,
              icon: const Icon(Icons.sync_rounded, size: 18),
              label: const Text('Refresh timeline'),
            ),
          ],
        ),
        if (dueSoon.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            'Coming up',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: dueSoon.take(6).length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                final e = dueSoon[i];
                return ActionChip(
                  avatar: Icon(
                    Icons.alarm_rounded,
                    size: 16,
                    color: e.isMissed ? scheme.error : scheme.primary,
                  ),
                  label: Text(e.title, overflow: TextOverflow.ellipsis),
                  onPressed: () => _openEvent(context, e),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (doc.events.isEmpty)
          _EmptyCalendar(scheme: scheme)
        else
          ...doc.events.asMap().entries.map((entry) {
            final i = entry.key;
            final e = entry.value;
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : Duration(milliseconds: 280 + (i * 40).clamp(0, 240)),
              curve: Curves.easeOutCubic,
              builder: (context, t, child) => Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, (1 - t) * 8),
                  child: child,
                ),
              ),
              child: _EventTile(
                event: e,
                scheme: scheme,
                onTap: () => _openEvent(context, e),
                onDone: e.status == WorkspaceEventStatus.pending
                    ? () => service.markEventDone(doc.monthId, e.id)
                    : null,
              ),
            );
          }),
      ],
    );
  }

  Future<void> _openEvent(
    BuildContext context,
    WorkspaceCalendarEvent event,
  ) async {
    final progress = session.journey;
    if (progress == null || event.journeyTaskId == null) return;
    JourneyTaskState? task;
    for (final t in progress.tasks) {
      if (t.id == event.journeyTaskId) {
        task = t;
        break;
      }
    }
    if (task == null) return;
    await TaskWorkspaceSheet.open(
      context,
      session: session,
      task: task,
      journeyService: JourneyService(),
    );
  }

  String _monthName(int m) {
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

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

class _EmptyCalendar extends StatelessWidget {
  const _EmptyCalendar({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
      ),
      child: Column(
        children: [
          Icon(
            Icons.calendar_month_rounded,
            size: 36,
            color: scheme.primary.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 10),
          Text(
            'No deadlines this month yet',
            style: Theme.of(context).textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Set an arrival target or finish Journey tasks — they appear here automatically.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({
    required this.event,
    required this.scheme,
    required this.onTap,
    this.onDone,
  });

  final WorkspaceCalendarEvent event;
  final ColorScheme scheme;
  final VoidCallback onTap;
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final missed = event.isMissed;
    final done = event.status == WorkspaceEventStatus.done;
    final accent = missed
        ? scheme.error
        : done
            ? scheme.tertiary
            : event.critical
                ? GudGideColors.goldBright
                : scheme.primary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: missed
            ? scheme.errorContainer.withValues(alpha: 0.4)
            : done
                ? GudGideColors.tertiaryContainerLight.withValues(alpha: 0.55)
                : scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: accent.withValues(alpha: 0.45)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(width: 4, color: accent),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          event.title,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _MiniBadge(
                              label: _fmt(event.dueAt),
                              icon: Icons.schedule_rounded,
                            ),
                            _MiniBadge(
                              label: _sourceLabel(event.source),
                              icon: Icons.layers_outlined,
                            ),
                            if (event.critical)
                              _MiniBadge(
                                label: 'Critical',
                                icon: Icons.priority_high_rounded,
                                danger: true,
                              ),
                            if (missed)
                              _MiniBadge(
                                label: 'Missed',
                                icon: Icons.warning_amber_rounded,
                                danger: true,
                              ),
                            if (done)
                              const _MiniBadge(
                                label: 'Done',
                                icon: Icons.check_rounded,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                if (onDone != null)
                  IconButton(
                    tooltip: 'Mark done',
                    onPressed: onDone,
                    icon: Icon(Icons.check_circle_outline, color: accent),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Icon(
                      done
                          ? Icons.check_circle_rounded
                          : Icons.chevron_right_rounded,
                      color: accent.withValues(alpha: 0.85),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _fmt(DateTime d) {
    final local = d.toLocal();
    return '${local.day} ${_shortMonth(local.month)}';
  }

  String _shortMonth(int m) {
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return names[m - 1];
  }

  String _sourceLabel(WorkspaceEventSource s) => switch (s) {
        WorkspaceEventSource.journey => 'Journey',
        WorkspaceEventSource.aiRule => 'Rule',
        WorkspaceEventSource.manual => 'Manual',
      };
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.label,
    required this.icon,
    this.danger = false,
  });

  final String label;
  final IconData icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = danger ? scheme.error : scheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}
