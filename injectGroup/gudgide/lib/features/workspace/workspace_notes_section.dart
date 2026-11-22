import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';
import 'package:flutter/material.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/theme.dart';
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
  final _focus = FocusNode();
  bool _busy = false;
  bool _focused = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (mounted) setState(() => _focused = _focus.hasFocus);
    });
  }

  @override
  void dispose() {
    _body.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _save({required bool organize}) async {
    final text = _body.text.trim();
    if (text.isEmpty) {
      // Why: Organize/Save looked broken when the draft was empty (silent return).
      TopNoticeMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            organize
                ? 'Type or paste a note first — Organize tags topics and removes personal details.'
                : 'Type or paste a note first, then tap Save.',
          ),
        ),
      );
      _focus.requestFocus();
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = TopNoticeMessenger.of(context);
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
                ? 'Note organized and saved. Personal details were removed.'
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
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clipboard is empty.')),
      );
      return;
    }
    _body.text = text;
    await _save(organize: true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Why: empty / note list above; composer pinned at bottom of the scratchpad card.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.notes.isEmpty)
          _EmptyNotes(scheme: scheme)
        else
          ...widget.notes.asMap().entries.map((entry) {
            final i = entry.key;
            final n = entry.value;
            return TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : Duration(milliseconds: 260 + (i * 35).clamp(0, 200)),
              curve: Curves.easeOutCubic,
              builder: (context, t, child) => Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, (1 - t) * 10),
                  child: child,
                ),
              ),
              child: _NoteCard(
                note: n,
                onDelete: () async {
                  await widget.service.deleteNote(n.id);
                },
              ),
            );
          }),
        const SizedBox(height: 14),
        AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _focused
                  ? scheme.primary.withValues(alpha: 0.55)
                  : scheme.outlineVariant.withValues(alpha: 0.45),
              width: _focused ? 1.5 : 1,
            ),
            color: scheme.surfaceContainerLowest,
            boxShadow: _focused
                ? [
                    BoxShadow(
                      color: GudGideColors.accentGoldWash,
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: TextField(
            controller: _body,
            focusNode: _focus,
            minLines: 3,
            maxLines: 6,
            maxLength: 10000,
            buildCounter: nearLimitCounter,
            decoration: const InputDecoration(
              hintText: 'Paste housing links, course notes, bank tips…',
              border: InputBorder.none,
              contentPadding: EdgeInsets.fromLTRB(14, 12, 14, 12),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: IconButton.filled(
                onPressed: _busy ? null : _pasteAndOrganize,
                tooltip: 'Paste & Organize',
                style: IconButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(40, 40),
                ),
                icon: const AppIcon(GudgideIcon.paste, size: 20),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: IconButton.filledTonal(
                onPressed: _busy ? null : () => _save(organize: false),
                tooltip: 'Save',
                style: IconButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(40, 40),
                ),
                icon: const AppIcon(GudgideIcon.save, size: 20),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: IconButton.outlined(
                onPressed: _busy ? null : () => _save(organize: true),
                tooltip:
                    'Organize — AI tags topics and removes personal details',
                style: IconButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  minimumSize: const Size(40, 40),
                ),
                icon: const AppIcon(GudgideIcon.aiSparkle, size: 20),
              ),
            ),
          ],
        ),
        if (_busy) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: const LinearProgressIndicator(minHeight: 3),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(color: scheme.error),
          ),
        ],
      ],
    );
  }
}

class _EmptyNotes extends StatelessWidget {
  const _EmptyNotes({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.45),
        ),
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.25),
      ),
      child: Column(
        children: [
          AppIcon(GudgideIcon.note, size: 34, color: scheme.primary.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 8),
          Text(
            'Your research scratchpad is empty',
            style: Theme.of(context).textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            'Paste research below, or finish a Journey step to save that draft here. '
            'Organize (sparkle) tags topics and strips personal details.',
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

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.note, required this.onDelete});

  final WorkspaceNote note;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: GudGideColors.goldBright,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      note.topic?.isNotEmpty == true
                          ? note.topic!
                          : 'Untitled note',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  if (note.piiRedacted)
                    Tooltip(
                      message: 'Personal details removed',
                      child: AppIcon(GudgideIcon.shield, size: 18, color: scheme.tertiary),
                    ),
                  IconButton(
                    tooltip: 'Delete',
                    onPressed: onDelete,
                    icon: const AppIcon(GudgideIcon.delete),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  note.body,
                  style: Theme.of(context).textTheme.bodyMedium,
                  maxLines: 6,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (note.tags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: note.tags
                      .take(6)
                      .map(
                        (t) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer.withValues(
                              alpha: 0.65,
                            ),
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
              ],
              if (note.links.isNotEmpty) ...[
                const SizedBox(height: 10),
                ...note.links.map(
                  (l) => Padding(
                    padding: const EdgeInsets.only(bottom: 8, right: 8),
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
