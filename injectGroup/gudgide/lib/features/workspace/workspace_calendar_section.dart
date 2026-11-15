import 'package:flutter/material.dart';
import 'package:gudgide/core/session_state.dart';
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
    final label =
        '${_monthName(month.month)} ${month.year}';
    final dueSoon = doc.events
        .where((e) =>
            e.status == WorkspaceEventStatus.pending &&
            e.dueAt.difference(DateTime.now()).inDays <= 7)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: onPrevMonth,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: onNextMonth,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: onSetTarget,
              icon: const Icon(Icons.flag_outlined),
              label: const Text('Set arrival target'),
            ),
            FilledButton.tonalIcon(
              onPressed: onRefreshTimeline,
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Refresh timeline'),
            ),
          ],
        ),
        if (dueSoon.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: dueSoon
                .take(4)
                .map(
                  (e) => Chip(
                    avatar: Icon(
                      Icons.alarm,
                      size: 16,
                      color: e.isMissed ? scheme.error : scheme.primary,
                    ),
                    label: Text(
                      e.title,
                      overflow: TextOverflow.ellipsis,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 8),
        if (doc.events.isEmpty)
          Text(
            'No deadlines this month yet. Set an arrival target or complete Journey tasks — they mirror here.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          ...doc.events.map((e) => _EventTile(
                event: e,
                scheme: scheme,
                onTap: () => _openEvent(context, e),
                onDone: e.status == WorkspaceEventStatus.pending
                    ? () => service.markEventDone(doc.monthId, e.id)
                    : null,
              )),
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
    final border = missed
        ? scheme.error
        : done
            ? scheme.tertiary
            : scheme.outlineVariant.withValues(alpha: 0.5);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: missed
            ? scheme.errorContainer.withValues(alpha: 0.45)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: border),
        ),
        child: ListTile(
          onTap: onTap,
          title: Text(event.title),
          subtitle: Text(
            '${_fmt(event.dueAt)} · ${event.source.name}'
            '${event.critical ? ' · critical' : ''}',
          ),
          trailing: onDone == null
              ? Icon(
                  done ? Icons.check_circle : Icons.event,
                  color: missed ? scheme.error : null,
                )
              : IconButton(
                  tooltip: 'Mark done',
                  onPressed: onDone,
                  icon: const Icon(Icons.check_circle_outline),
                ),
        ),
      ),
    );
  }

  String _fmt(DateTime d) {
    final local = d.toLocal();
    return '${local.year}-${local.month.toString().padLeft(2, '0')}-${local.day.toString().padLeft(2, '0')}';
  }
}
