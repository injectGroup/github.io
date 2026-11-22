import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/features/workspace/workspace_link_preview.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_note_body.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Near-full-height note viewer/editor (Documents “Add other” tall-sheet pattern).
Future<void> showWorkspaceNoteSheet({
  required BuildContext context,
  required WorkspaceService service,
  required WorkspaceNote note,
}) {
  return showWorkspaceTallSheet<void>(
    context: context,
    builder: (ctx) => WorkspaceNoteSheet(
      service: service,
      note: note,
    ),
  );
}

class WorkspaceNoteSheet extends StatefulWidget {
  const WorkspaceNoteSheet({
    super.key,
    required this.service,
    required this.note,
  });

  final WorkspaceService service;
  final WorkspaceNote note;

  @override
  State<WorkspaceNoteSheet> createState() => _WorkspaceNoteSheetState();
}

class _WorkspaceNoteSheetState extends State<WorkspaceNoteSheet> {
  late WorkspaceNote _note;
  late final TextEditingController _topic;
  late final TextEditingController _body;
  bool _editing = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _note = widget.note;
    _topic = TextEditingController(
      text: widget.note.topic?.trim().isNotEmpty == true
          ? widget.note.topic!
          : '',
    );
    _body = TextEditingController(text: widget.note.body);
  }

  @override
  void dispose() {
    _topic.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _toggleChecklist(int group, int item, bool checked) async {
    final nextBody = rewriteNoteBodyWithChecklist(
      originalBody: _note.body,
      groupIndex: group,
      itemIndex: item,
      checked: checked,
    );
    setState(() {
      _note = WorkspaceNote(
        id: _note.id,
        body: nextBody,
        topic: _note.topic,
        tags: _note.tags,
        links: _note.links,
        piiRedacted: _note.piiRedacted,
        organizedAt: _note.organizedAt,
        createdAt: _note.createdAt,
        updatedAt: DateTime.now().toUtc(),
      );
      _body.text = nextBody;
    });
    try {
      await widget.service.updateNote(
        noteId: _note.id,
        body: nextBody,
        topic: _note.topic,
      );
    } catch (e) {
      debugPrint('workspace_note_checklist_toggle: $e');
      if (!mounted) return;
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save checklist. Try again.')),
      );
    }
  }

  Future<void> _saveEdits() async {
    final topic = _topic.text.trim();
    final body = _body.text.trim();
    if (body.isEmpty) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Note body cannot be empty.')),
      );
      return;
    }
    setState(() => _busy = true);
    final messenger = TopNoticeMessenger.of(context);
    try {
      final updated = await widget.service.updateNote(
        noteId: _note.id,
        body: body,
        topic: topic.isEmpty ? null : topic,
      );
      if (!mounted) return;
      setState(() {
        _note = updated;
        _editing = false;
        _busy = false;
      });
      messenger.showSnackBar(
        const SnackBar(content: Text('Note updated.')),
      );
    } catch (e) {
      debugPrint('workspace_note_sheet_save: $e');
      if (mounted) {
        setState(() => _busy = false);
        messenger.showSnackBar(
          const SnackBar(content: Text('Could not save note. Try again.')),
        );
      }
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete note?'),
        content: const Text('This removes it from your private scratchpad.'),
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
    if (ok != true || !mounted) return;
    await widget.service.deleteNote(_note.id);
    if (!mounted) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = _note.topic?.trim().isNotEmpty == true
        ? _note.topic!
        : 'Untitled note';
    final progress = noteChecklistProgress(_note.body);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppSheetHeader(
          title: _editing ? 'Edit note' : title,
          subtitle: progress == null ? null : '$progress% of checklist done',
        ),
        if (_busy)
          const LinearProgressIndicator(minHeight: 2)
        else
          const SizedBox(height: 2),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (_editing) ...[
                TextField(
                  controller: _topic,
                  maxLength: 120,
                  buildCounter: nearLimitCounter,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _body,
                  minLines: 10,
                  maxLines: 24,
                  maxLength: 10000,
                  buildCounter: nearLimitCounter,
                  decoration: const InputDecoration(
                    labelText: 'Note',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                    hintText:
                        'Write freely. Use lines like - [ ] Buy SIM for checklists.',
                  ),
                ),
              ] else ...[
                if (_note.tags.isNotEmpty) ...[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: _note.tags
                        .take(8)
                        .map(
                          (t) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.secondaryContainer
                                  .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              t,
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                ],
                WorkspaceNoteBodyView(
                  body: _note.body,
                  onToggleChecklist: _toggleChecklist,
                ),
                if (_note.links.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Links',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  ..._note.links.map(
                    (l) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: WorkspaceLinkPreview(link: l),
                    ),
                  ),
                ],
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Delete',
                  onPressed: _busy ? null : _delete,
                  icon: const AppIcon(GudgideIcon.delete, size: 20),
                ),
                const Spacer(),
                if (_editing) ...[
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _editing = false;
                              _topic.text = _note.topic ?? '';
                              _body.text = _note.body;
                            }),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _busy ? null : _saveEdits,
                    icon: const AppIcon(GudgideIcon.save, size: 18),
                    label: const Text('Save'),
                  ),
                ] else
                  FilledButton.tonalIcon(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _editing = true),
                    icon: const AppIcon(GudgideIcon.edit, size: 18),
                    label: const Text('Edit'),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
