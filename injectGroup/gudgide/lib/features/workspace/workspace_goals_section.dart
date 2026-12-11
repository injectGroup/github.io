import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_goal_models.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Path A planning goals — savings and UK life targets (not immigration advice).
///
/// Why: Notes-like shell — background section title, one card per goal, sticky
/// +, tap opens a tall sheet with readable plan notes (not ExpansionTile chrome).
class WorkspaceGoalsSection extends StatelessWidget {
  const WorkspaceGoalsSection({
    super.key,
    required this.session,
    required this.service,
  });

  final SessionState session;
  final WorkspaceService service;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return StreamBuilder<List<WorkspaceGoal>>(
      stream: service.watchGoals(),
      builder: (context, snap) {
        final goals = snap.data ?? const [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: RefreshIndicator(
                onRefresh: service.refreshGoals,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                  children: [
                    const AppSectionIntro(
                      title: 'Goals',
                      child: Text(
                        'Plan savings and life targets with check-ins. This is planning '
                        'from numbers you provide — not personalised immigration advice. '
                        'For peer logistics, use community Chat; for your own case, use an '
                        'IAA-registered adviser.',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Your goals',
                      style: GudGideChromeText.sectionTitle(context),
                    ),
                    const SizedBox(height: 8),
                    if (goals.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
                        child: Text(
                          'No goals yet. Start with relocation savings, a house deposit, '
                          'a car, or a holiday fund.',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                                height: 1.4,
                              ),
                        ),
                      )
                    else
                      for (final goal in goals)
                        _GoalCard(
                          goal: goal,
                          session: session,
                          service: service,
                        ),
                  ],
                ),
              ),
            ),
            // Why: match Notes sticky Paste/Save — create stays reachable while scrolling.
            Material(
              color: scheme.surfaceContainerLowest,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: 0.45),
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Padding(
                    // Why: same filled-tonal + icon chrome as Calendar `_CalendarActionBar`.
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: IconButton.filledTonal(
                            onPressed: () => _createGoal(context),
                            tooltip: 'New goal',
                            style: IconButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              minimumSize: const Size(40, 40),
                            ),
                            icon: const AppIcon(
                              GudgideIcon.add,
                              filled: true,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _createGoal(BuildContext context) async {
    // Why: same nearly full-screen bottom sheet as Documents “Add other”.
    final draft = await showWorkspaceTallSheet<_NewGoalDraft>(
      context: context,
      builder: (ctx) => const _NewGoalSheet(),
    );
    if (draft == null || !context.mounted) return;
    try {
      await service.createGoalWithPlan(
        session: session,
        type: draft.type,
        title: draft.title,
        targetAmount: draft.targetAmount,
        strategySummary: draft.strategy,
        assumptions:
            draft.assumptions.isEmpty ? const [] : [draft.assumptions],
        alternativePaths:
            draft.alternatives.isEmpty ? const [] : [draft.alternatives],
        contingencyNotes: draft.alternatives,
      );
      if (!context.mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Goal saved. A check-in was added to your calendar.'),
        ),
      );
    } catch (e) {
      debugPrint('create_goal_failed: $e');
      if (!context.mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save goal.')),
      );
    }
  }
}

class _NewGoalDraft {
  const _NewGoalDraft({
    required this.type,
    required this.title,
    required this.targetAmount,
    required this.strategy,
    required this.assumptions,
    required this.alternatives,
  });

  final WorkspaceGoalType type;
  final String title;
  final double? targetAmount;
  final String strategy;
  final String assumptions;
  final String alternatives;
}

/// Tall New goal form — wide fields, Documents Add-other sheet density.
class _NewGoalSheet extends StatefulWidget {
  const _NewGoalSheet();

  @override
  State<_NewGoalSheet> createState() => _NewGoalSheetState();
}

class _NewGoalSheetState extends State<_NewGoalSheet> {
  var _type = WorkspaceGoalType.relocateSelfFund;
  late final TextEditingController _title;
  late final TextEditingController _amount;
  late final TextEditingController _strategy;
  late final TextEditingController _assumptions;
  late final TextEditingController _alts;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController();
    _amount = TextEditingController();
    _strategy = TextEditingController(
      text:
          'Save steadily toward this target using amounts I track myself. '
          'Review monthly and adjust if income or costs change.',
    );
    _assumptions = TextEditingController(
      text: 'Figures are my estimates; not official visa thresholds.',
    );
    _alts = TextEditingController(
      text:
          'If savings slow: cut costs, delay the target date, or pause and reassess.',
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _strategy.dispose();
    _assumptions.dispose();
    _alts.dispose();
    super.dispose();
  }

  String _typeLabel(WorkspaceGoalType t) => switch (t) {
        WorkspaceGoalType.relocateSelfFund => 'Relocation savings',
        WorkspaceGoalType.houseDeposit => 'House deposit',
        WorkspaceGoalType.car => 'Car',
        WorkspaceGoalType.holiday => 'Holiday',
        WorkspaceGoalType.other => 'Other',
      };

  void _submit() {
    final title = _title.text.trim();
    final strategy = _strategy.text.trim();
    if (title.isEmpty || strategy.isEmpty) {
      setState(() => _error = 'Add a title and strategy first.');
      return;
    }
    Navigator.pop(
      context,
      _NewGoalDraft(
        type: _type,
        title: title,
        targetAmount: double.tryParse(_amount.text.trim()),
        strategy: strategy,
        assumptions: _assumptions.text.trim(),
        alternatives: _alts.text.trim(),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      border: const OutlineInputBorder(),
      alignLabelWithHint: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Why: chrome matches Documents `_CustomDocumentSheet` (title · list · footer).
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'New goal',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                'Plan a savings or life target with your own numbers. A calendar '
                'check-in is added when you save — this is not immigration advice.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 12),
              ],
              DropdownButtonFormField<WorkspaceGoalType>(
                // ignore: deprecated_member_use
                value: _type,
                isExpanded: true,
                decoration: _fieldDecoration(label: 'Type'),
                items: [
                  for (final t in WorkspaceGoalType.values)
                    DropdownMenuItem(
                      value: t,
                      child: Text(_typeLabel(t)),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _type = v);
                },
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _title,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 80,
                buildCounter: nearLimitCounter,
                decoration: _fieldDecoration(
                  label: 'Title',
                  hint: 'e.g. UK move fund',
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _fieldDecoration(
                  label: 'Target amount (optional)',
                  hint: 'e.g. 12000',
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _strategy,
                minLines: 4,
                maxLines: 6,
                maxLength: 800,
                buildCounter: nearLimitCounter,
                decoration: _fieldDecoration(
                  label: 'Strategy (your words)',
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _assumptions,
                minLines: 3,
                maxLines: 5,
                maxLength: 400,
                buildCounter: nearLimitCounter,
                decoration: _fieldDecoration(label: 'Assumptions'),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _alts,
                minLines: 3,
                maxLines: 5,
                maxLength: 400,
                buildCounter: nearLimitCounter,
                decoration: _fieldDecoration(label: 'If things change'),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: _submit,
              child: const Text('Save goal'),
            ),
          ),
        ),
      ],
    );
  }
}

/// One goal = one shell card; tap opens the detail tall sheet.
class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.session,
    required this.service,
  });

  final WorkspaceGoal goal;
  final SessionState session;
  final WorkspaceService service;

  String get _meta {
    return [
      goal.typeLabel,
      if (goal.targetAmount != null)
        '${goal.currency} ${goal.targetAmount!.toStringAsFixed(0)}',
      goal.status.name,
    ].join(' · ');
  }

  Future<void> _open(BuildContext context) {
    return showWorkspaceTallSheet<void>(
      context: context,
      builder: (ctx) => _GoalDetailSheet(
        goal: goal,
        session: session,
        service: service,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return AppSectionCard(
      bottomPadding: 4,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(
          goal.title,
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            _meta,
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
        ),
        trailing: AppIcon(
          GudgideIcon.forward,
          size: 20,
          color: scheme.onSurfaceVariant,
        ),
        onTap: () => _open(context),
      ),
    );
  }
}

/// Tall goal detail — strategy and notes in clear on-surface body text.
class _GoalDetailSheet extends StatelessWidget {
  const _GoalDetailSheet({
    required this.goal,
    required this.session,
    required this.service,
  });

  final WorkspaceGoal goal;
  final SessionState session;
  final WorkspaceService service;

  bool get _active => goal.status == WorkspaceGoalStatus.active;

  String get _subtitle {
    return [
      goal.typeLabel,
      if (goal.targetAmount != null)
        '${goal.currency} ${goal.targetAmount!.toStringAsFixed(0)}',
      goal.status.name,
    ].join(' · ');
  }

  Future<void> _checkin(BuildContext context, WorkspacePlan plan) async {
    final draft = await showWorkspaceTallSheet<_CheckinDraft>(
      context: context,
      builder: (ctx) => const _CheckinSheet(),
    );
    if (draft == null || !context.mounted) return;
    try {
      await service.addGoalCheckin(
        session: session,
        goalId: goal.id,
        planId: plan.id,
        actualValue: draft.amount,
        onTrack: draft.onTrack,
        memberNote: draft.note,
        adjustment:
            draft.onTrack ? '' : 'Member marked off track — review strategy.',
      );
      if (!context.mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Check-in saved. Next reminder added to calendar.'),
        ),
      );
    } catch (e) {
      debugPrint('goal_checkin_failed: $e');
      if (!context.mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save check-in.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    // Why: plan notes must stay AA-clear — GudGideChromeText fades into cards.
    final noteStyle = textTheme.bodyLarge?.copyWith(
      color: scheme.onSurface,
      height: 1.45,
    );
    final labelStyle = textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
      color: scheme.onSurface,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSheetHeader(
          title: goal.title,
          subtitle: _subtitle,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              StreamBuilder<List<WorkspacePlan>>(
                stream: service.watchPlansForGoal(goal.id),
                builder: (context, planSnap) {
                  final plans = planSnap.data ?? const [];
                  final plan = plans.isEmpty ? null : plans.first;
                  if (plan == null) {
                    return Text(
                      'No plan yet.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('Strategy', style: labelStyle),
                      const SizedBox(height: 6),
                      Text(plan.strategySummary, style: noteStyle),
                      if (plan.assumptions.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text('Assumptions', style: labelStyle),
                        const SizedBox(height: 6),
                        Text(
                          plan.assumptions.join('\n'),
                          style: noteStyle,
                        ),
                      ],
                      if (plan.alternativePaths.isNotEmpty ||
                          plan.contingencyNotes.trim().isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text('If things change', style: labelStyle),
                        const SizedBox(height: 6),
                        Text(
                          [
                            if (plan.alternativePaths.isNotEmpty)
                              plan.alternativePaths.join('\n'),
                            if (plan.contingencyNotes.trim().isNotEmpty &&
                                !plan.alternativePaths.contains(
                                  plan.contingencyNotes.trim(),
                                ))
                              plan.contingencyNotes.trim(),
                          ].join('\n\n'),
                          style: noteStyle,
                        ),
                      ],
                      if (_active) ...[
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: () => _checkin(context, plan),
                          child: const Text('Log check-in'),
                        ),
                      ],
                    ],
                  );
                },
              ),
              StreamBuilder<List<WorkspaceCheckin>>(
                stream: service.watchCheckinsForGoal(goal.id),
                builder: (context, snap) {
                  final rows = snap.data ?? const [];
                  if (rows.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 28),
                      Text('Recent check-ins', style: labelStyle),
                      const SizedBox(height: 4),
                      for (final c in rows.take(5))
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            c.onTrack ? 'On track' : 'Needs adjust',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: Text(
                            [
                              if (c.actualValue != null)
                                'Saved ${c.actualValue}',
                              if (c.memberNote.isNotEmpty) c.memberNote,
                            ].join(' · '),
                            style: textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                              height: 1.35,
                            ),
                          ),
                          trailing: Text(
                            c.at.toLocal().toIso8601String().substring(0, 10),
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              if (_active) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () async {
                    await service.setGoalStatus(
                      goal.id,
                      WorkspaceGoalStatus.completed,
                    );
                    if (!context.mounted) return;
                    Navigator.of(context).maybePop();
                  },
                  child: const Text('Mark goal complete'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CheckinDraft {
  const _CheckinDraft({
    required this.amount,
    required this.onTrack,
    required this.note,
  });

  final double? amount;
  final bool onTrack;
  final String note;
}

/// Goal check-in form — same tall-sheet chrome as New goal / Add task.
class _CheckinSheet extends StatefulWidget {
  const _CheckinSheet();

  @override
  State<_CheckinSheet> createState() => _CheckinSheetState();
}

class _CheckinSheetState extends State<_CheckinSheet> {
  late final TextEditingController _amount;
  late final TextEditingController _note;
  var _onTrack = true;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController();
    _note = TextEditingController();
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.pop(
      context,
      _CheckinDraft(
        amount: double.tryParse(_amount.text.trim()),
        onTrack: _onTrack,
        note: _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Log check-in',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                'Record progress against this goal. A next reminder is added to '
                'your calendar when you save.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Amount saved / progress (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('On track'),
                value: _onTrack,
                onChanged: (v) => setState(() => _onTrack = v),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _note,
                minLines: 3,
                maxLines: 5,
                maxLength: 400,
                buildCounter: nearLimitCounter,
                decoration: const InputDecoration(
                  labelText: 'Note (optional)',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: FilledButton(
              onPressed: _submit,
              child: const Text('Save check-in'),
            ),
          ),
        ),
      ],
    );
  }
}
