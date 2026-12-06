import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_link_preview.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_note_body.dart';
import 'package:gudgide/features/workspace/workspace_tall_sheet.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_sheet_header.dart';
import 'package:gudgide/widgets/top_notice.dart';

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
  NoteDraft? _draft;
  bool _editing = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _note = widget.note;
  }

  void _beginEdit() {
    setState(() {
      _draft = NoteDraft.fromNote(topic: _note.topic, body: _note.body);
      _editing = true;
    });
  }

  void _cancelEdit() {
    setState(() {
      _editing = false;
      _draft = null;
    });
  }

  Future<void> _toggleChecklist(int group, int item, bool checked) async {
    if (_editing && _draft != null) {
      var checklistSeen = 0;
      for (final block in _draft!.blocks) {
        if (block is NoteDraftChecklistBlock) {
          if (checklistSeen == group && item < block.items.length) {
            setState(() => block.items[item].checked = checked);
            return;
          }
          checklistSeen += 1;
        }
      }
      return;
    }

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
    final draft = _draft;
    if (draft == null) return;
    final body = draft.toStorageBody();
    if (body.trim().isEmpty) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add some note text before saving.')),
      );
      return;
    }
    setState(() => _busy = true);
    final messenger = TopNoticeMessenger.of(context);
    try {
      final topic = draft.title.trim();
      final updated = await widget.service.updateNote(
        noteId: _note.id,
        body: body,
        topic: topic.isEmpty ? null : topic,
      );
      if (!mounted) return;
      setState(() {
        _note = updated;
        _editing = false;
        _draft = null;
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

  void _addParagraph() {
    final draft = _draft;
    if (draft == null) return;
    setState(() => draft.blocks.add(NoteDraftTextBlock(text: '')));
  }

  void _addChecklistItem() {
    final draft = _draft;
    if (draft == null) return;
    setState(() {
      final existing = draft.blocks.whereType<NoteDraftChecklistBlock>().lastOrNull;
      if (existing != null) {
        existing.items.add(NoteDraftChecklistItem(label: '', checked: false));
      } else {
        draft.blocks.add(
          NoteDraftChecklistBlock([
            NoteDraftChecklistItem(label: '', checked: false),
          ]),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = _note.topic?.trim().isNotEmpty == true
        ? _note.topic!
        : 'Untitled note';
    final progress = noteChecklistProgress(
      _editing && _draft != null ? _draft!.toStorageBody() : _note.body,
    );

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
              if (_editing && _draft != null)
                _AppleNotesEditor(
                  draft: _draft!,
                  onChanged: () => setState(() {}),
                  onToggleChecklist: _toggleChecklist,
                  onAddParagraph: _addParagraph,
                  onAddChecklistItem: _addChecklistItem,
                )
              else ...[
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
                    onPressed: _busy ? null : _cancelEdit,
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
                    onPressed: _busy ? null : _beginEdit,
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

/// Borderless title + designed blocks — members never see markdown markers.
class _AppleNotesEditor extends StatefulWidget {
  const _AppleNotesEditor({
    required this.draft,
    required this.onChanged,
    required this.onToggleChecklist,
    required this.onAddParagraph,
    required this.onAddChecklistItem,
  });

  final NoteDraft draft;
  final VoidCallback onChanged;
  final void Function(int groupIndex, int itemIndex, bool checked)
      onToggleChecklist;
  final VoidCallback onAddParagraph;
  final VoidCallback onAddChecklistItem;

  @override
  State<_AppleNotesEditor> createState() => _AppleNotesEditorState();
}

class _AppleNotesEditorState extends State<_AppleNotesEditor> {
  late final TextEditingController _title;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.draft.title);
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final scheme = Theme.of(context).colorScheme;
    var checklistGroupIndex = 0;
    final children = <Widget>[
      TextField(
        controller: _title,
        onChanged: (v) {
          draft.title = v;
          widget.onChanged();
        },
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
            ),
        decoration: InputDecoration(
          hintText: 'Title',
          hintStyle: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: scheme.onSurfaceVariant.withValues(alpha: 0.45),
                fontWeight: FontWeight.w600,
              ),
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsets.zero,
        ),
      ),
      const SizedBox(height: 8),
      Divider(color: scheme.outlineVariant.withValues(alpha: 0.35)),
      const SizedBox(height: 4),
    ];

    for (var bi = 0; bi < draft.blocks.length; bi++) {
      final block = draft.blocks[bi];
      switch (block) {
        case NoteDraftTextBlock(:final text, :final heading):
          children.add(
            _BorderlessBlockField(
              key: ValueKey('text-$bi-${heading ? 'h' : 'p'}'),
              initialText: text,
              hint: heading ? 'Heading' : 'Start writing…',
              style: heading
                  ? Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      )
                  : Theme.of(context)
                      .textTheme
                      .bodyLarge
                      ?.copyWith(height: 1.45),
              onChanged: (v) {
                block.text = v;
                widget.onChanged();
              },
            ),
          );
        case NoteDraftBulletBlock(:final text):
          children.add(
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 14, right: 10),
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: GudGideColors.goldBright,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                Expanded(
                  child: _BorderlessBlockField(
                    key: ValueKey('bullet-$bi'),
                    initialText: text,
                    hint: 'List item',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          height: 1.4,
                        ),
                    onChanged: (v) {
                      block.text = v;
                      widget.onChanged();
                    },
                  ),
                ),
              ],
            ),
          );
        case NoteDraftChecklistBlock(:final items):
          final g = checklistGroupIndex++;
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          color: scheme.outlineVariant.withValues(alpha: 0.35),
                        ),
                      _EditableChecklistRow(
                        key: ValueKey('check-$g-$i'),
                        item: items[i],
                        onToggle: (v) => widget.onToggleChecklist(g, i, v),
                        onLabelChanged: (v) {
                          items[i].label = v;
                          widget.onChanged();
                        },
                        onRemove: items.length > 1
                            ? () {
                                items.removeAt(i);
                                widget.onChanged();
                              }
                            : null,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
      }
    }

    children.add(const SizedBox(height: 12));
    children.add(
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          TextButton.icon(
            onPressed: widget.onAddParagraph,
            icon: const AppIcon(GudgideIcon.add, size: 18),
            label: const Text('Add text'),
          ),
          TextButton.icon(
            onPressed: widget.onAddChecklistItem,
            icon: const AppIcon(GudgideIcon.check, size: 18),
            label: const Text('Add checklist item'),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _BorderlessBlockField extends StatefulWidget {
  const _BorderlessBlockField({
    super.key,
    required this.initialText,
    required this.onChanged,
    required this.hint,
    this.style,
  });

  final String initialText;
  final ValueChanged<String> onChanged;
  final String hint;
  final TextStyle? style;

  @override
  State<_BorderlessBlockField> createState() => _BorderlessBlockFieldState();
}

class _BorderlessBlockFieldState extends State<_BorderlessBlockField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void didUpdateWidget(covariant _BorderlessBlockField oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Why: only sync from outside when the block identity/content was replaced,
    // not on every keystroke (controller already owns the live text).
    if (oldWidget.key != widget.key &&
        _controller.text != widget.initialText) {
      _controller.text = widget.initialText;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      controller: _controller,
      onChanged: widget.onChanged,
      style: widget.style,
      minLines: 1,
      maxLines: 12,
      decoration: InputDecoration(
        hintText: widget.hint,
        hintStyle: widget.style?.copyWith(
          color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
        ),
        border: InputBorder.none,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 8),
      ),
    );
  }
}

class _EditableChecklistRow extends StatefulWidget {
  const _EditableChecklistRow({
    super.key,
    required this.item,
    required this.onToggle,
    required this.onLabelChanged,
    this.onRemove,
  });

  final NoteDraftChecklistItem item;
  final ValueChanged<bool> onToggle;
  final ValueChanged<String> onLabelChanged;
  final VoidCallback? onRemove;

  @override
  State<_EditableChecklistRow> createState() => _EditableChecklistRowState();
}

class _EditableChecklistRowState extends State<_EditableChecklistRow> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.item.label);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 4, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 28,
            height: 28,
            child: Checkbox(
              value: widget.item.checked,
              onChanged: (v) => widget.onToggle(v ?? false),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: TextField(
              controller: _controller,
              onChanged: widget.onLabelChanged,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.35,
                    decoration: widget.item.checked
                        ? TextDecoration.lineThrough
                        : null,
                    color: widget.item.checked
                        ? scheme.onSurfaceVariant
                        : scheme.onSurface,
                  ),
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Checklist item',
                hintStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurfaceVariant.withValues(alpha: 0.4),
                    ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.only(top: 4, bottom: 4),
              ),
            ),
          ),
          if (widget.onRemove != null)
            IconButton(
              tooltip: 'Remove item',
              visualDensity: VisualDensity.compact,
              onPressed: widget.onRemove,
              icon: AppIcon(
                GudgideIcon.close,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
