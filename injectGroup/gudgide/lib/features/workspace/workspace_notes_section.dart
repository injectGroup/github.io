import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:gudgide/core/icons/gudgide_icons.dart';
import 'package:gudgide/core/theme.dart';
import 'package:gudgide/features/workspace/workspace_models.dart';
import 'package:gudgide/features/workspace/workspace_note_body.dart';
import 'package:gudgide/features/workspace/workspace_note_sheet.dart';
import 'package:gudgide/services/workspace_service.dart';
import 'package:gudgide/widgets/app_icon.dart';
import 'package:gudgide/widgets/app_section_card.dart';
import 'package:gudgide/widgets/top_notice.dart';
import 'package:gudgide/widgets/validated_text_field.dart';

/// Full-bleed Notes peer section — list scrolls; Paste/Save stay pinned.
class WorkspaceNotesSection extends StatefulWidget {
  const WorkspaceNotesSection({
    super.key,
    required this.notes,
    required this.service,
    this.showIntro = true,
  });

  final List<WorkspaceNote> notes;
  final WorkspaceService service;

  /// When false, parent already rendered [AppSectionIntro].
  final bool showIntro;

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

  /// Why: every save runs Organize (tag + structure) — no separate sparkle step.
  Future<void> _save() async {
    final text = _body.text.trim();
    if (text.isEmpty) {
      TopNoticeMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Type or paste a note first, then tap Save.'),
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
      await widget.service.organizeNote(draftText: text);
      _body.clear();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Note saved. Topics tagged for your private scratchpad.'),
        ),
      );
    } catch (e) {
      setState(() => _error = 'Could not save note. Try again.');
      debugPrint('workspace_note_save: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pasteAndSave() async {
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
    await _save();
  }

  Future<void> _openNote(WorkspaceNote note) {
    return showWorkspaceNoteSheet(
      context: context,
      service: widget.service,
      note: note,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: RefreshIndicator(
            onRefresh: widget.service.refreshNotes,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                0,
                widget.showIntro ? 8 : 0,
                0,
                12,
              ),
              children: [
                if (widget.showIntro)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: AppSectionIntro(
                      title: 'Notes',
                      child: Text(
                        'Your private research space — personal details stay here. '
                        'Journey chat saves useful notes automatically; Paste or Save '
                        'anytime (topics are tagged on save). Public chat still strips '
                        'personal details.',
                      ),
                    ),
                  ),
                if (widget.showIntro) const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Text(
                  'Scratchpad',
                  style: GudGideChromeText.sectionTitle(context),
                ),
              ),
              if (widget.notes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _EmptyNotes(scheme: scheme),
                )
              else
                ...widget.notes.asMap().entries.map((entry) {
                  final i = entry.key;
                  final n = entry.value;
                  return TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : Duration(milliseconds: 220 + (i * 30).clamp(0, 180)),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, child) => Opacity(
                      opacity: t,
                      child: Transform.translate(
                        offset: Offset(0, (1 - t) * 8),
                        child: child,
                      ),
                    ),
                    child: _NoteRow(
                      note: n,
                      onOpen: () => _openNote(n),
                      onDelete: () async {
                        await widget.service.deleteNote(n.id);
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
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
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _focused
                              ? scheme.primary.withValues(alpha: 0.55)
                              : scheme.outlineVariant.withValues(alpha: 0.45),
                          width: _focused ? 1.5 : 1,
                        ),
                        color: scheme.surface,
                      ),
                      child: TextField(
                        controller: _body,
                        focusNode: _focus,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 10000,
                        buildCounter: nearLimitCounter,
                        decoration: const InputDecoration(
                          hintText:
                              'Paste housing links, course notes, bank tips…',
                          border: InputBorder.none,
                          contentPadding:
                              EdgeInsets.fromLTRB(12, 10, 12, 10),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _busy ? null : _pasteAndSave,
                            icon: const AppIcon(GudgideIcon.paste, size: 18),
                            label: const Text('Paste'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: _busy ? null : _save,
                            icon: const AppIcon(GudgideIcon.save, size: 18),
                            label: const Text('Save'),
                          ),
                        ),
                      ],
                    ),
                    if (_busy) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: const LinearProgressIndicator(minHeight: 3),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        _error!,
                        style: TextStyle(color: scheme.error),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyNotes extends StatelessWidget {
  const _EmptyNotes({required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 28, 8, 28),
      child: Column(
        children: [
          AppIcon(
            GudgideIcon.note,
            size: 36,
            color: scheme.primary.withValues(alpha: 0.7),
          ),
          const SizedBox(height: 10),
          Text(
            'Your research scratchpad is empty',
            style: Theme.of(context).textTheme.titleSmall,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            'This is your private scratchpad — personal details stay. '
            'Journey discussion saves useful research here; paste below to add more.',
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

/// Full-bleed note row (Documents checklist language — no nested card pile).
class _NoteRow extends StatelessWidget {
  const _NoteRow({
    required this.note,
    required this.onOpen,
    required this.onDelete,
  });

  final WorkspaceNote note;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = note.topic?.trim().isNotEmpty == true
        ? note.topic!
        : 'Untitled note';
    final preview = notePreviewPlain(note.body, maxLines: 2);
    final progress = noteChecklistProgress(note.body);

    return Material(
      color: scheme.surfaceContainerLowest,
      child: InkWell(
        onTap: onOpen,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: GudGideColors.goldBright,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      preview,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                    ),
                    if (progress != null || note.tags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (progress != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: scheme.tertiaryContainer
                                    .withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Checklist · $progress%',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            ),
                          ...note.tags.take(3).map(
                                (t) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.secondaryContainer
                                        .withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    t,
                                    style:
                                        Theme.of(context).textTheme.labelSmall,
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              if (note.piiRedacted)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Tooltip(
                    message: 'Personal details removed',
                    child: AppIcon(
                      GudgideIcon.shield,
                      size: 18,
                      color: scheme.tertiary,
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Delete',
                onPressed: onDelete,
                icon: const AppIcon(GudgideIcon.delete),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
