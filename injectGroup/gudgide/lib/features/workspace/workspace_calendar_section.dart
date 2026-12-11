import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/journey/journey_models.dart';
import 'package:gudgide/features/journey/task_workspace_sheet.dart';
import 'package:gudgide/features/workspace/workspace_calendar_agenda.dart';
import 'package:gudgide/features/workspace/workspace_event_detail.dart';
import 'package:gudgide/features/workspace/workspace_goal_actions.dart';
import 'package:gudgide/features/workspace/workspace_event_editor.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/journey_service.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/top_notice.dart';

/// Flat agenda body for Workspace — filter chips then scoped tiles (no card chrome).
///
/// Why: chips sit directly under the calendar and filter the Day/Week/Month
/// scope; tasks never render above the counters.
class WorkspaceCalendarSection extends StatefulWidget {
  const WorkspaceCalendarSection({
    super.key,
    required this.session,
    required this.doc,
    required this.scopedEvents,
    required this.service,
  });

  final SessionState session;
  final WorkspaceMonthDoc doc;

  /// Events already scoped to Day / Week / Month (± day pin).
  final List<WorkspaceCalendarEvent> scopedEvents;
  final WorkspaceService service;

  @override
  State<WorkspaceCalendarSection> createState() =>
      _WorkspaceCalendarSectionState();
}

class _WorkspaceCalendarSectionState extends State<WorkspaceCalendarSection> {
  // Why: default attention lens — what’s due, not the full dump.
  WorkspaceAgendaFilter _filter = WorkspaceAgendaFilter.dueSoon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scoped = widget.scopedEvents;
    final counts = workspaceAgendaCounts(scoped);
    final visible = filterWorkspaceAgendaEvents(
      scoped: scoped,
      filter: _filter,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _FilterChip(
              icon: GudgideIcon.event,
              label: '${counts.items} items',
              color: scheme.primary,
              selected: _filter == WorkspaceAgendaFilter.items,
              onTap: () => setState(() => _filter = WorkspaceAgendaFilter.items),
            ),
            _FilterChip(
              icon: GudgideIcon.alarm,
              label: '${counts.dueSoon} due soon',
              color: GudGideColors.goldBright,
              selected: _filter == WorkspaceAgendaFilter.dueSoon,
              onTap: () =>
                  setState(() => _filter = WorkspaceAgendaFilter.dueSoon),
            ),
            _FilterChip(
              icon: GudgideIcon.checkCircle,
              label: '${counts.done} done',
              color: scheme.tertiary,
              selected: _filter == WorkspaceAgendaFilter.done,
              onTap: () => setState(() => _filter = WorkspaceAgendaFilter.done),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          _EmptyCalendar(scheme: scheme, filter: _filter)
        else
          ...visible.asMap().entries.map((entry) {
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
                onTap: () => openWorkspaceEvent(
                  context,
                  widget.session,
                  e,
                  service: widget.service,
                ),
                onDone: e.status == WorkspaceEventStatus.pending
                    ? () => widget.service.markEventDone(
                          widget.doc.monthId,
                          e.id,
                        )
                    : null,
              ),
            );
          }),
      ],
    );
  }
}

/// Opens calendar event details first, then edit / done / Journey / delete.
Future<void> openWorkspaceEvent(
  BuildContext context,
  SessionState session,
  WorkspaceCalendarEvent event, {
  WorkspaceService? service,
}) async {
  final workspace = service ?? WorkspaceService();
  final monthId = WorkspaceMonthDoc.monthIdFor(event.dueAt);
  final journeyCtx = resolveWorkspaceEventJourneyContext(
    event: event,
    progress: session.journey,
  );
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: false,
    isScrollControlled: true,
    builder: (ctx) {
      final scheme = Theme.of(ctx).colorScheme;
      final dueLocal = event.dueAt.toLocal();
      final remindLocal = event.remindAt?.toLocal();
      final notes = event.notes?.trim();
      return SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            left: 8,
            right: 8,
            bottom: MediaQuery.viewInsetsOf(ctx).bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: Text(
                    event.title,
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _DetailChip(
                        label: workspaceEventStatusLabel(event),
                        color: event.isMissed
                            ? scheme.error
                            : event.status == WorkspaceEventStatus.done
                                ? scheme.tertiary
                                : scheme.primary,
                      ),
                      _DetailChip(
                        label: workspaceEventSourceLabel(event.source),
                        color: scheme.onSurfaceVariant,
                      ),
                      if (event.critical)
                        _DetailChip(
                          label: 'Critical',
                          color: GudGideColors.goldBright,
                        ),
                    ],
                  ),
                ),
                ListTile(
                  leading: AppIcon(GudgideIcon.schedule, color: scheme.primary),
                  title: const Text('Due'),
                  subtitle: Text(_formatDetailDateTime(dueLocal)),
                ),
                if (remindLocal != null)
                  ListTile(
                    leading: AppIcon(GudgideIcon.alarm, color: scheme.primary),
                    title: const Text('Reminder'),
                    subtitle: Text(_formatDetailDateTime(remindLocal)),
                  ),
                if (journeyCtx != null) ...[
                  ListTile(
                    leading: AppIcon(
                      GudgideIcon.navJourney,
                      color: scheme.primary,
                    ),
                    title: Text(journeyCtx.stageLine),
                    subtitle: Text(journeyCtx.stepTitle),
                  ),
                  if (journeyCtx.blurb != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Text(
                        journeyCtx.blurb!,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                ] else if (event.source == WorkspaceEventSource.aiRule &&
                    (event.ruleKey?.trim().isNotEmpty ?? false))
                  ListTile(
                    leading: AppIcon(GudgideIcon.layers, color: scheme.primary),
                    title: const Text('Rule deadline'),
                    subtitle: Text(event.ruleKey!.trim()),
                  ),
                if (notes != null && notes.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notes',
                          style: Theme.of(ctx).textTheme.labelLarge?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                        const SizedBox(height: 4),
                        Text(notes, style: Theme.of(ctx).textTheme.bodyMedium),
                      ],
                    ),
                  )
                else if (event.source == WorkspaceEventSource.manual)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                      'No notes yet — tap Edit to add what this task is for.',
                      style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                const Divider(height: 1),
                if (calendarEventLooksLikeGoalCheckin(event))
                  ListTile(
                    leading: AppIcon(
                      GudgideIcon.flag,
                      color: scheme.primary,
                    ),
                    title: const Text('Log check-in'),
                    subtitle: const Text('Record progress on this Goals target'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await openGoalCheckinFromCalendarEvent(
                        context: context,
                        session: session,
                        service: workspace,
                        event: event,
                      );
                    },
                  ),
                ListTile(
                  leading: AppIcon(
                    GudgideIcon.editCalendar,
                    color: scheme.primary,
                  ),
                  title: const Text('Edit'),
                  subtitle: const Text('Change title, notes, date, or reminder'),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _editWorkspaceEvent(
                      context,
                      session,
                      workspace,
                      event,
                    );
                  },
                ),
                if (event.status == WorkspaceEventStatus.pending)
                  ListTile(
                    leading: AppIcon(
                      GudgideIcon.checkCircle,
                      color: scheme.tertiary,
                    ),
                    title: const Text('Mark done'),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await workspace.markEventDone(monthId, event.id);
                      if (context.mounted) {
                        TopNoticeMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Marked done.')),
                        );
                      }
                    },
                  ),
                if (event.journeyTaskId != null)
                  ListTile(
                    leading: AppIcon(
                      GudgideIcon.navJourney,
                      color: scheme.primary,
                    ),
                    title: const Text('Open Journey step'),
                    subtitle: journeyCtx == null
                        ? null
                        : Text(journeyCtx.stepTitle),
                    onTap: () async {
                      Navigator.pop(ctx);
                      await _openJourneyForEvent(context, session, event);
                    },
                  ),
                ListTile(
                  leading: AppIcon(GudgideIcon.delete, color: scheme.error),
                  title: Text(
                    'Delete',
                    style: TextStyle(color: scheme.error),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    await _deleteWorkspaceEvent(
                      context,
                      session,
                      workspace,
                      event,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

String _formatDetailDateTime(DateTime local) {
  final y = local.year.toString().padLeft(4, '0');
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  final h = local.hour.toString().padLeft(2, '0');
  final min = local.minute.toString().padLeft(2, '0');
  return '$y-$m-$d $h:$min';
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

Future<void> _openJourneyForEvent(
  BuildContext context,
  SessionState session,
  WorkspaceCalendarEvent event,
) async {
  final progress = session.journey;
  final taskId = event.journeyTaskId;
  if (progress == null || taskId == null) return;
  JourneyTaskState? task;
  for (final t in progress.tasks) {
    if (t.id == taskId) {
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

Future<void> _editWorkspaceEvent(
  BuildContext context,
  SessionState session,
  WorkspaceService service,
  WorkspaceCalendarEvent event,
) async {
  final draft = await showWorkspaceEventEditor(
    context: context,
    initialTitle: event.title,
    initialDue: event.dueAt.toLocal(),
    initialRemindAt: event.remindAt?.toLocal(),
    initialNotes: event.notes ?? '',
    isEdit: true,
  );
  if (draft == null || !context.mounted) return;
  try {
    await service.updateCalendarEvent(
      session: session,
      event: event,
      title: draft.title,
      dueAt: draft.due,
      remindAt: draft.remindAt,
      clearRemindAt: draft.clearRemindAt,
      notes: draft.notes,
      clearNotes: draft.clearNotes,
    );
    if (!context.mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Calendar item updated.')),
    );
  } catch (e) {
    debugPrint('workspace_edit_event: $e');
    if (!context.mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          e is ArgumentError
              ? e.message?.toString() ?? 'Could not save changes.'
              : 'Could not save changes.',
        ),
      ),
    );
  }
}

Future<void> _deleteWorkspaceEvent(
  BuildContext context,
  SessionState session,
  WorkspaceService service,
  WorkspaceCalendarEvent event,
) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Delete calendar item?'),
      content: Text('Remove “${event.title}” from your Workspace calendar?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await service.deleteCalendarEvent(session: session, event: event);
    if (!context.mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Calendar item deleted.')),
    );
  } catch (e) {
    debugPrint('workspace_delete_event: $e');
    if (!context.mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not delete item.')),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final GudgideIcon icon;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? color.withValues(alpha: 0.22)
          : color.withValues(alpha: 0.1),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? color.withValues(alpha: 0.75)
              : scheme.outlineVariant.withValues(alpha: 0.35),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: 15, color: color),
              const SizedBox(width: 6),
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: color,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyCalendar extends StatelessWidget {
  const _EmptyCalendar({
    required this.scheme,
    required this.filter,
  });

  final ColorScheme scheme;
  final WorkspaceAgendaFilter filter;

  @override
  Widget build(BuildContext context) {
    final (title, body) = switch (filter) {
      WorkspaceAgendaFilter.dueSoon => (
          'Nothing due soon in this range',
          'Switch to Items to see everything, or add a deadline for this day.',
        ),
      WorkspaceAgendaFilter.done => (
          'No completed items here yet',
          'Mark a task done and it will show under this filter.',
        ),
      WorkspaceAgendaFilter.items => (
          'No deadlines in this range yet',
          'Set an arrival target or finish Journey tasks — they appear here automatically.',
        ),
    };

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
          AppIcon(
            GudgideIcon.calendarMonth,
            size: 36,
            color: scheme.primary.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 10),
          Text(
            title,
            style: Theme.of(context).textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            body,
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
                        if (event.notes?.trim().isNotEmpty == true) ...[
                          const SizedBox(height: 2),
                          Text(
                            event.notes!.trim(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                          ),
                        ],
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            _MiniBadge(
                              label: _fmt(event.dueAt),
                              icon: GudgideIcon.schedule,
                            ),
                            _MiniBadge(
                              label: _sourceLabel(event.source),
                              icon: GudgideIcon.layers,
                            ),
                            if (event.critical)
                              _MiniBadge(
                                label: 'Critical',
                                icon: GudgideIcon.priority,
                                danger: true,
                              ),
                            if (missed)
                              _MiniBadge(
                                label: 'Missed',
                                icon: GudgideIcon.warning,
                                danger: true,
                              ),
                            if (done)
                              const _MiniBadge(
                                label: 'Done',
                                icon: GudgideIcon.check,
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
                    icon: AppIcon(GudgideIcon.checkCircle, color: accent),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: AppIcon(
                      done
                          ? GudgideIcon.checkCircle
                          : GudgideIcon.chevronRight,
                      filled: done,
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
  final GudgideIcon icon;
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
          AppIcon(icon, size: 12, color: color),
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
