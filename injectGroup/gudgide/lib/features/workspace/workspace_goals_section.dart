import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_goal_models.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Path A planning goals — savings and UK life targets (not immigration advice).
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
    return StreamBuilder<List<WorkspaceGoal>>(
      stream: service.watchGoals(),
      builder: (context, snap) {
        final goals = snap.data ?? const [];
        return ListView(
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
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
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
            AppSectionCard(
              title: 'Your goals',
              bottomPadding: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (goals.isEmpty)
                    Text(
                      'No goals yet. Start with relocation savings, a house deposit, '
                      'a car, or a holiday fund.',
                      style: GudGideChromeText.description(context),
                    )
                  else
                    for (final goal in goals)
                      _GoalTile(
                        goal: goal,
                        session: session,
                        service: service,
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _createGoal(BuildContext context) async {
    var type = WorkspaceGoalType.relocateSelfFund;
    final titleCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    final strategyCtrl = TextEditingController(
      text:
          'Save steadily toward this target using amounts I track myself. '
          'Review monthly and adjust if income or costs change.',
    );
    final assumptionsCtrl = TextEditingController(
      text: 'Figures are my estimates; not official visa thresholds.',
    );
    final altsCtrl = TextEditingController(
      text: 'If savings slow: cut costs, delay the target date, or pause and reassess.',
    );
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('New goal'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<WorkspaceGoalType>(
                      // ignore: deprecated_member_use
                      value: type,
                      decoration: const InputDecoration(labelText: 'Type'),
                      items: [
                        for (final t in WorkspaceGoalType.values)
                          DropdownMenuItem(
                            value: t,
                            child: Text(switch (t) {
                              WorkspaceGoalType.relocateSelfFund =>
                                'Relocation savings',
                              WorkspaceGoalType.houseDeposit => 'House deposit',
                              WorkspaceGoalType.car => 'Car',
                              WorkspaceGoalType.holiday => 'Holiday',
                              WorkspaceGoalType.other => 'Other',
                            }),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setLocal(() => type = v);
                      },
                    ),
                    TextField(
                      controller: titleCtrl,
                      maxLength: 80,
                      buildCounter: nearLimitCounter,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        hintText: 'e.g. UK move fund',
                      ),
                    ),
                    TextField(
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Target amount (optional)',
                        hintText: 'e.g. 12000',
                      ),
                    ),
                    TextField(
                      controller: strategyCtrl,
                      maxLines: 3,
                      maxLength: 800,
                      buildCounter: nearLimitCounter,
                      decoration: const InputDecoration(
                        labelText: 'Strategy (your words)',
                      ),
                    ),
                    TextField(
                      controller: assumptionsCtrl,
                      maxLines: 2,
                      maxLength: 400,
                      buildCounter: nearLimitCounter,
                      decoration: const InputDecoration(
                        labelText: 'Assumptions',
                      ),
                    ),
                    TextField(
                      controller: altsCtrl,
                      maxLines: 2,
                      maxLength: 400,
                      buildCounter: nearLimitCounter,
                      decoration: const InputDecoration(
                        labelText: 'If things change',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'We will add a calendar check-in. This does not assess visa '
                      'eligibility or recommend a route.',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ],
                ),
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
    final amount = double.tryParse(amountCtrl.text.trim());
    final strategy = strategyCtrl.text.trim();
    final assumptions = assumptionsCtrl.text.trim();
    final alts = altsCtrl.text.trim();
    titleCtrl.dispose();
    amountCtrl.dispose();
    strategyCtrl.dispose();
    assumptionsCtrl.dispose();
    altsCtrl.dispose();
    if (ok != true || !context.mounted) return;
    if (title.isEmpty || strategy.isEmpty) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a title and strategy first.')),
      );
      return;
    }
    try {
      await service.createGoalWithPlan(
        session: session,
        type: type,
        title: title,
        targetAmount: amount,
        strategySummary: strategy,
        assumptions: assumptions.isEmpty ? const [] : [assumptions],
        alternativePaths: alts.isEmpty ? const [] : [alts],
        contingencyNotes: alts,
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

class _GoalTile extends StatelessWidget {
  const _GoalTile({
    required this.goal,
    required this.session,
    required this.service,
  });

  final WorkspaceGoal goal;
  final SessionState session;
  final WorkspaceService service;

  @override
  Widget build(BuildContext context) {
    final active = goal.status == WorkspaceGoalStatus.active;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(goal.title),
        subtitle: Text(
          [
            goal.typeLabel,
            if (goal.targetAmount != null)
              '${goal.currency} ${goal.targetAmount!.toStringAsFixed(0)}',
            goal.status.name,
          ].join(' · '),
        ),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StreamBuilder<List<WorkspacePlan>>(
                  stream: service.watchPlansForGoal(goal.id),
                  builder: (context, planSnap) {
                    final plans = planSnap.data ?? const [];
                    final plan = plans.isEmpty ? null : plans.first;
                    if (plan == null) {
                      return Text(
                        'No plan yet.',
                        style: GudGideChromeText.description(context),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          plan.strategySummary,
                          style: GudGideChromeText.body(context),
                        ),
                        if (plan.assumptions.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Assumptions: ${plan.assumptions.join(' · ')}',
                            style: GudGideChromeText.description(context),
                          ),
                        ],
                        if (plan.alternativePaths.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'If things change: ${plan.alternativePaths.join(' · ')}',
                            style: GudGideChromeText.description(context),
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (active)
                          FilledButton(
                            onPressed: () => _checkin(context, plan),
                            child: const Text('Log check-in'),
                          ),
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
                        const SizedBox(height: 12),
                        Text(
                          'Recent check-ins',
                          style: GudGideChromeText.sectionTitle(context),
                        ),
                        for (final c in rows.take(5))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              c.onTrack ? 'On track' : 'Needs adjust',
                            ),
                            subtitle: Text(
                              [
                                if (c.actualValue != null)
                                  'Saved ${c.actualValue}',
                                if (c.memberNote.isNotEmpty) c.memberNote,
                              ].join(' · '),
                            ),
                            trailing: Text(
                              c.at.toLocal().toIso8601String().substring(0, 10),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    );
                  },
                ),
                if (active) ...[
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () async {
                      await service.setGoalStatus(
                        goal.id,
                        WorkspaceGoalStatus.completed,
                      );
                    },
                    child: const Text('Mark goal complete'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _checkin(BuildContext context, WorkspacePlan plan) async {
    final amountCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var onTrack = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return AlertDialog(
              title: const Text('Log check-in'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: amountCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount saved / progress (optional)',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('On track'),
                    value: onTrack,
                    onChanged: (v) => setLocal(() => onTrack = v),
                  ),
                  TextField(
                    controller: noteCtrl,
                    maxLines: 2,
                    maxLength: 400,
                    buildCounter: nearLimitCounter,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                    ),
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
    final amount = double.tryParse(amountCtrl.text.trim());
    final note = noteCtrl.text.trim();
    amountCtrl.dispose();
    noteCtrl.dispose();
    if (ok != true || !context.mounted) return;
    try {
      await service.addGoalCheckin(
        session: session,
        goalId: goal.id,
        planId: plan.id,
        actualValue: amount,
        onTrack: onTrack,
        memberNote: note,
        adjustment: onTrack ? '' : 'Member marked off track — review strategy.',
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
}
