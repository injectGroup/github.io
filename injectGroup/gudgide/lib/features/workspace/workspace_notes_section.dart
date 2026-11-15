import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/features/workspace/workspace_link_preview.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/services/workspace_service.dart';

class WorkspaceNotesSection extends StatefulWidget {
  const WorkspaceNotesSection({
    super.key,
    required this.notes,
    required this.service,
  });

  final List<WorkspaceNote> notes;
  final WorkspaceService service;

  @override
  State<WorkspaceNotesSection> createState() => _WorkspaceNotesSectionState();
}

class _WorkspaceNotesSectionState extends State<WorkspaceNotesSection> {
  final _body = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Future<void> _save({required bool organize}) async {
    final text = _body.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (organize) {
        await widget.service.organizeNote(draftText: text);
      } else {
        await widget.service.createNote(text);
      }
      _body.clear();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            organize
                ? 'Note organized and saved (PII-checked).'
                : 'Note saved.',
          ),
        ),
      );
    } catch (e) {
      setState(() => _error = 'Could not save note. Try again.');
      debugPrint('workspace_note_save: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pasteAndOrganize() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard is empty.')),
      );
      return;
    }
    _body.text = text;
    await _save(organize: true);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _body,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: 'Research scratchpad',
            hintText: 'Paste housing links, course notes, bank tips…',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _pasteAndOrganize,
              icon: const Icon(Icons.content_paste_go),
              label: const Text('Paste & Organize'),
            ),
            FilledButton.icon(
              onPressed: _busy ? null : () => _save(organize: false),
              icon: const Icon(Icons.save_outlined),
              label: const Text('Save note'),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _save(organize: true),
              icon: const Icon(Icons.auto_awesome),
              label: const Text('Organize with AI'),
            ),
          ],
        ),
        if (_busy) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 12),
        if (widget.notes.isEmpty)
          Text(
            'No notes yet. Paste research from chat or the web — we tag topics and redact accidental PII before sync.',
            style: Theme.of(context).textTheme.bodySmall,
          )
        else
          ...widget.notes.map((n) => _NoteCard(
                note: n,
                onDelete: () async {
                  await widget.service.deleteNote(n.id);
                },
              )),
      ],
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.note, required this.onDelete});

  final WorkspaceNote note;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      note.topic?.isNotEmpty == true
                          ? note.topic!
                          : 'Untitled note',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  if (note.piiRedacted)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                        Icons.shield_outlined,
                        size: 18,
                        color: scheme.tertiary,
                      ),
                    ),
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
              Text(
                note.body,
                style: Theme.of(context).textTheme.bodyMedium,
                maxLines: 6,
                overflow: TextOverflow.ellipsis,
              ),
              if (note.tags.isNotEmpty) ...[
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  children: note.tags
                      .take(6)
                      .map((t) => Chip(
                            label: Text(t),
                            visualDensity: VisualDensity.compact,
                          ))
                      .toList(),
                ),
              ],
              if (note.links.isNotEmpty) ...[
                const SizedBox(height: 8),
                ...note.links.map(
                  (l) => Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: WorkspaceLinkPreview(link: l),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
