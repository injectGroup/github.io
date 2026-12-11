/// Shared Goals check-in / resolve helpers used by Goals UI and Calendar.
library;

import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/features/workspace/workspace_goal_models.dart';
import 'package:gudgide/features/workspace/workspace_goal_progress.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Opens log-check-in when a calendar event is a Path A Goals reminder.
Future<void> openGoalCheckinFromCalendarEvent({
  required BuildContext context,
  required SessionState session,
  required WorkspaceService service,
  required WorkspaceCalendarEvent event,
}) async {
  final goalId = await service.resolveGoalIdForCheckinEvent(event);
  if (goalId == null) {
    if (!context.mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not find that goal. Open Workspace → Goals.'),
      ),
    );
    return;
  }
  final goal = await service.fetchGoal(goalId);
  final plan = await service.fetchActivePlanForGoal(goalId);
  if (goal == null || plan == null) {
    if (!context.mounted) return;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('That goal is no longer available.')),
    );
    return;
  }
  if (!context.mounted) return;
  await saveGoalCheckinViaSheet(
    context: context,
    session: session,
    service: service,
    goal: goal,
    plan: plan,
  );
}

Future<bool> saveGoalCheckinViaSheet({
  required BuildContext context,
  required SessionState session,
  required WorkspaceService service,
  required WorkspaceGoal goal,
  required WorkspacePlan plan,
}) async {
  final draft = await showWorkspaceTallSheet<_CheckinDraft>(
    context: context,
    builder: (ctx) => _CheckinSheet(goalTitle: goal.title),
  );
  if (draft == null || !context.mounted) return false;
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
    if (!context.mounted) return true;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Check-in saved. Next reminder added to calendar.'),
      ),
    );
    return true;
  } catch (e) {
    debugPrint('goal_checkin_failed: $e');
    if (!context.mounted) return false;
    TopNoticeMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Could not save check-in.')),
    );
    return false;
  }
}

bool calendarEventLooksLikeGoalCheckin(WorkspaceCalendarEvent event) {
  final linked = event.linkedGoalId?.trim();
  if (linked != null && linked.isNotEmpty) return true;
  return isGoalCheckinCalendarTitle(event.title);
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

class _CheckinSheet extends StatefulWidget {
  const _CheckinSheet({this.goalTitle});

  final String? goalTitle;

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
    final title = widget.goalTitle?.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            title == null || title.isEmpty ? 'Log check-in' : 'Log check-in · $title',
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
