import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_event_remind.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/validated_text_field.dart';
import 'package:material_ui/material_ui.dart';

/// Result of Add/Edit calendar task sheet.
class WorkspaceEventEditorDraft {
  const WorkspaceEventEditorDraft({
    required this.title,
    required this.due,
    this.remindAt,
    this.clearRemindAt = false,
    this.notes = '',
    this.clearNotes = false,
  });

  final String title;
  final DateTime due;
  final DateTime? remindAt;
  final bool clearRemindAt;
  final String notes;
  final bool clearNotes;
}

Future<WorkspaceEventEditorDraft?> showWorkspaceEventEditor({
  required BuildContext context,
  String initialTitle = '',
  required DateTime initialDue,
  DateTime? initialRemindAt,
  String initialNotes = '',
  bool isEdit = false,
}) {
  return showWorkspaceTallSheet<WorkspaceEventEditorDraft>(
    context: context,
    builder: (ctx) => _WorkspaceEventEditorSheet(
      initialTitle: initialTitle,
      initialDue: initialDue,
      initialRemindAt: initialRemindAt,
      initialNotes: initialNotes,
      isEdit: isEdit,
    ),
  );
}

class _WorkspaceEventEditorSheet extends StatefulWidget {
  const _WorkspaceEventEditorSheet({
    required this.initialTitle,
    required this.initialDue,
    this.initialRemindAt,
    this.initialNotes = '',
    required this.isEdit,
  });

  final String initialTitle;
  final DateTime initialDue;
  final DateTime? initialRemindAt;
  final String initialNotes;
  final bool isEdit;

  @override
  State<_WorkspaceEventEditorSheet> createState() =>
      _WorkspaceEventEditorSheetState();
}

class _WorkspaceEventEditorSheetState extends State<_WorkspaceEventEditorSheet> {
  late final TextEditingController _title;
  late final TextEditingController _notes;
  late DateTime _due;
  DateTime? _remindAt;
  bool _useCustomRemind = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.initialTitle);
    _notes = TextEditingController(text: widget.initialNotes);
    _due = widget.initialDue;
    _remindAt = widget.initialRemindAt;
    _useCustomRemind = widget.initialRemindAt != null;
  }

  @override
  void dispose() {
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  String _formatDue(DateTime due) {
    final y = due.year.toString().padLeft(4, '0');
    final m = due.month.toString().padLeft(2, '0');
    final d = due.day.toString().padLeft(2, '0');
    final h = due.hour.toString().padLeft(2, '0');
    final min = due.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min';
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(DateTime.now().year - 1),
      lastDate: DateTime(DateTime.now().year + 5),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted) return null;
    return DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? initial.hour,
      time?.minute ?? initial.minute,
    );
  }

  Future<void> _pickDue() async {
    final next = await _pickDateTime(_due);
    if (next == null || !mounted) return;
    setState(() => _due = next);
  }

  Future<void> _pickRemind() async {
    final seed = _remindAt ??
        effectiveRemindAt(
          dueAt: _due,
          critical: true,
          now: DateTime.now().subtract(const Duration(minutes: 1)),
        )?.toLocal() ??
        _due.subtract(const Duration(days: 2));
    final next = await _pickDateTime(seed);
    if (next == null || !mounted) return;
    setState(() {
      _remindAt = next;
      _useCustomRemind = true;
      _error = null;
    });
  }

  void _submit() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Enter a title for this task.');
      return;
    }
    if (_useCustomRemind && _remindAt != null) {
      if (!isValidRemindAt(dueAt: _due, remindAt: _remindAt!)) {
        setState(() {
          _error =
              'Reminder must be before the event and still in the future.';
        });
        return;
      }
    }
    final clearRemindAt =
        widget.isEdit && widget.initialRemindAt != null && !_useCustomRemind;
    final notes = _notes.text.trim();
    final hadNotes = widget.initialNotes.trim().isNotEmpty;
    final clearNotes = widget.isEdit && hadNotes && notes.isEmpty;
    Navigator.pop(
      context,
      WorkspaceEventEditorDraft(
        title: title,
        due: _due,
        remindAt: _useCustomRemind ? _remindAt : null,
        clearRemindAt: clearRemindAt,
        notes: notes,
        clearNotes: clearNotes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final defaultLead = effectiveRemindAt(
      dueAt: _due,
      critical: true,
      now: DateTime.now().subtract(const Duration(minutes: 1)),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            widget.isEdit ? 'Edit calendar item' : 'Add task',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                widget.isEdit
                    ? 'Update the title, notes, or when the alarm should ring.'
                    : 'Add a clear title and optional notes so you remember what '
                        'this deadline is for. The alarm rings at the date and time '
                        'below — turn on an earlier reminder only if you want a heads-up.',
                style: GudGideChromeText.description(context),
              ),
              const SizedBox(height: 20),
              if (_error != null) ...[
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _title,
                autofocus: !widget.isEdit,
                textCapitalization: TextCapitalization.sentences,
                maxLength: 120,
                buildCounter: nearLimitCounter,
                decoration: const InputDecoration(
                  labelText: 'Title',
                  hintText: 'e.g. Book TB test',
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notes,
                textCapitalization: TextCapitalization.sentences,
                minLines: 3,
                maxLines: 6,
                maxLength: 500,
                buildCounter: nearLimitCounter,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  hintText:
                      'What is this for? Clinic name, document needed, who to call…',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Alarm date and time'),
                subtitle: Text(_formatDue(_due)),
                trailing: const AppIcon(GudgideIcon.alarm),
                onTap: _pickDue,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Earlier reminder'),
                subtitle: Text(
                  _useCustomRemind && _remindAt != null
                      ? _formatDue(_remindAt!)
                      : 'Off — rings at the alarm date and time above',
                ),
                value: _useCustomRemind,
                onChanged: (v) {
                  setState(() {
                    _useCustomRemind = v;
                    if (v && _remindAt == null) {
                      _remindAt = defaultLead?.toLocal() ??
                          _due.subtract(const Duration(hours: 1));
                    }
                    _error = null;
                  });
                },
              ),
              if (_useCustomRemind)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Remind at'),
                  subtitle: Text(
                    _remindAt == null ? 'Pick a time' : _formatDue(_remindAt!),
                  ),
                  trailing: const AppIcon(GudgideIcon.alarm),
                  onTap: _pickRemind,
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
              child: Text(widget.isEdit ? 'Save changes' : 'Save task'),
            ),
          ),
        ),
      ],
    );
  }
}
