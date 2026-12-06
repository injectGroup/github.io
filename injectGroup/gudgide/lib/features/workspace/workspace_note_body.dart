import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/theme.dart';

/// Structured blocks parsed from a Workspace note body (no markdown renderer).
sealed class WorkspaceNoteBlock {
  const WorkspaceNoteBlock();
}

class WorkspaceNoteHeading extends WorkspaceNoteBlock {
  const WorkspaceNoteHeading(this.text);
  final String text;
}

class WorkspaceNoteParagraph extends WorkspaceNoteBlock {
  const WorkspaceNoteParagraph(this.text);
  final String text;
}

class WorkspaceNoteBullet extends WorkspaceNoteBlock {
  const WorkspaceNoteBullet(this.text);
  final String text;
}

class WorkspaceNoteChecklistItem {
  const WorkspaceNoteChecklistItem({
    required this.label,
    required this.checked,
    required this.sourceLine,
  });

  final String label;
  final bool checked;

  /// Original line text used when rewriting the body after a toggle.
  final String sourceLine;
}

class WorkspaceNoteChecklistGroup extends WorkspaceNoteBlock {
  const WorkspaceNoteChecklistGroup(this.items);
  final List<WorkspaceNoteChecklistItem> items;
}

final _checkboxLine = RegExp(
  r'^\s*(?:[-*+]|\d+[.)])\s*\[([ xX])\]\s*(.*)$',
);
final _bulletLine = RegExp(r'^\s*(?:[-*+]|\d+[.)])\s+(.+)$');
final _mdHeading = RegExp(r'^\s{0,3}#{1,6}\s+(.+)$');
final _boldToken = RegExp(r'\*\*(.+?)\*\*');

/// Why: AI and paste often send markdown checklists; we store toggles as
/// `- [ ]` / `- [x]` so Firestore stays a single `body` string.
List<WorkspaceNoteBlock> parseWorkspaceNoteBody(String raw) {
  final lines = raw.replaceAll('\r\n', '\n').split('\n');
  final blocks = <WorkspaceNoteBlock>[];
  final paragraphBuf = StringBuffer();
  List<WorkspaceNoteChecklistItem>? checklistBuf;
  final plainBullets = <String>[];

  void flushParagraph() {
    final t = paragraphBuf.toString().trim();
    paragraphBuf.clear();
    if (t.isNotEmpty) {
      blocks.add(WorkspaceNoteParagraph(t));
    }
  }

  void flushChecklist() {
    if (checklistBuf == null || checklistBuf!.isEmpty) {
      checklistBuf = null;
      return;
    }
    blocks.add(WorkspaceNoteChecklistGroup(List.of(checklistBuf!)));
    checklistBuf = null;
  }

  void flushPlainBullets() {
    if (plainBullets.isEmpty) return;
    // Why: a run of plain bullets that looks like a to-do list becomes
    // interactive checkboxes rather than markdown noise.
    final treatAsChecklist = plainBullets.length >= 2;
    if (treatAsChecklist) {
      flushParagraph();
      blocks.add(
        WorkspaceNoteChecklistGroup([
          for (final label in plainBullets)
            WorkspaceNoteChecklistItem(
              label: label,
              checked: false,
              sourceLine: '- [ ] $label',
            ),
        ]),
      );
    } else {
      for (final label in plainBullets) {
        blocks.add(WorkspaceNoteBullet(label));
      }
    }
    plainBullets.clear();
  }

  for (final line in lines) {
    final trimmed = line.trimRight();
    if (trimmed.trim().isEmpty) {
      flushChecklist();
      flushPlainBullets();
      flushParagraph();
      continue;
    }

    final check = _checkboxLine.firstMatch(trimmed);
    if (check != null) {
      flushParagraph();
      flushPlainBullets();
      checklistBuf ??= <WorkspaceNoteChecklistItem>[];
      final mark = check.group(1)!;
      final label = (check.group(2) ?? '').trim();
      final checked = mark.toLowerCase() == 'x';
      checklistBuf!.add(
        WorkspaceNoteChecklistItem(
          label: label.isEmpty ? 'Item' : label,
          checked: checked,
          sourceLine: trimmed.trim(),
        ),
      );
      continue;
    }

    final heading = _mdHeading.firstMatch(trimmed);
    if (heading != null) {
      flushChecklist();
      flushPlainBullets();
      flushParagraph();
      final title = (heading.group(1) ?? '').trim();
      if (title.isNotEmpty) blocks.add(WorkspaceNoteHeading(title));
      continue;
    }

    final bullet = _bulletLine.firstMatch(trimmed);
    if (bullet != null) {
      flushChecklist();
      flushParagraph();
      plainBullets.add((bullet.group(1) ?? '').trim());
      continue;
    }

    flushChecklist();
    flushPlainBullets();
    if (paragraphBuf.isNotEmpty) paragraphBuf.writeln();
    paragraphBuf.write(trimmed.trim());
  }

  flushChecklist();
  flushPlainBullets();
  flushParagraph();
  return blocks;
}

/// Rebuild body text after checklist toggles (preserves non-checklist blocks).
String rewriteNoteBodyWithChecklist({
  required String originalBody,
  required int groupIndex,
  required int itemIndex,
  required bool checked,
}) {
  final blocks = parseWorkspaceNoteBody(originalBody);
  var checklistSeen = 0;
  final out = StringBuffer();

  void writeGap() {
    if (out.isNotEmpty) out.writeln();
  }

  for (final block in blocks) {
    switch (block) {
      case WorkspaceNoteHeading(:final text):
        writeGap();
        out.writeln(text);
      case WorkspaceNoteParagraph(:final text):
        writeGap();
        out.writeln(text);
      case WorkspaceNoteBullet(:final text):
        writeGap();
        out.writeln('• $text');
      case WorkspaceNoteChecklistGroup(:final items):
        final isTarget = checklistSeen == groupIndex;
        checklistSeen += 1;
        writeGap();
        for (var i = 0; i < items.length; i++) {
          final item = items[i];
          final mark = (isTarget && i == itemIndex) ? checked : item.checked;
          out.writeln('- [${mark ? 'x' : ' '}] ${item.label}');
        }
    }
  }
  return out.toString().trimRight();
}

/// Strip markdown markers so members only see/edit normal words.
String notePlainDisplayText(String text) {
  var out = text.replaceAllMapped(_boldToken, (m) => m.group(1) ?? '');
  out = out.replaceAllMapped(_mdHeading, (m) => m.group(1) ?? '');
  out = out.replaceAll(RegExp(r'`+'), '');
  return out.trim();
}

/// Mutable draft used by the Apple Notes–style editor (never shows markdown).
class NoteDraftChecklistItem {
  NoteDraftChecklistItem({required this.label, required this.checked});
  String label;
  bool checked;
}

sealed class NoteDraftBlock {}

class NoteDraftTextBlock extends NoteDraftBlock {
  NoteDraftTextBlock({required this.text, this.heading = false});
  String text;
  bool heading;
}

class NoteDraftBulletBlock extends NoteDraftBlock {
  NoteDraftBulletBlock(this.text);
  String text;
}

class NoteDraftChecklistBlock extends NoteDraftBlock {
  NoteDraftChecklistBlock(this.items);
  List<NoteDraftChecklistItem> items;
}

class NoteDraft {
  NoteDraft({required this.title, required this.blocks});
  String title;
  List<NoteDraftBlock> blocks;

  factory NoteDraft.fromNote({required String? topic, required String body}) {
    final blocks = <NoteDraftBlock>[];
    for (final block in parseWorkspaceNoteBody(body)) {
      switch (block) {
        case WorkspaceNoteHeading(:final text):
          blocks.add(
            NoteDraftTextBlock(
              text: notePlainDisplayText(text),
              heading: true,
            ),
          );
        case WorkspaceNoteParagraph(:final text):
          blocks.add(
            NoteDraftTextBlock(text: notePlainDisplayText(text)),
          );
        case WorkspaceNoteBullet(:final text):
          blocks.add(NoteDraftBulletBlock(notePlainDisplayText(text)));
        case WorkspaceNoteChecklistGroup(:final items):
          blocks.add(
            NoteDraftChecklistBlock([
              for (final item in items)
                NoteDraftChecklistItem(
                  label: notePlainDisplayText(item.label),
                  checked: item.checked,
                ),
            ]),
          );
      }
    }
    if (blocks.isEmpty) {
      blocks.add(NoteDraftTextBlock(text: ''));
    }
    return NoteDraft(
      title: (topic ?? '').trim(),
      blocks: blocks,
    );
  }

  /// Storage format keeps checklist lines under the hood — never shown in UI.
  String toStorageBody() {
    final out = StringBuffer();
    void gap() {
      if (out.isNotEmpty) out.writeln();
    }

    for (final block in blocks) {
      switch (block) {
        case NoteDraftTextBlock(:final text, :final heading):
          final t = text.trim();
          if (t.isEmpty) continue;
          gap();
          out.writeln(heading ? t : t);
        case NoteDraftBulletBlock(:final text):
          final t = text.trim();
          if (t.isEmpty) continue;
          gap();
          out.writeln('• $t');
        case NoteDraftChecklistBlock(:final items):
          final kept = items
              .where((e) => e.label.trim().isNotEmpty)
              .toList(growable: false);
          if (kept.isEmpty) continue;
          gap();
          for (final item in kept) {
            out.writeln(
              '- [${item.checked ? 'x' : ' '}] ${item.label.trim()}',
            );
          }
      }
    }
    return out.toString().trimRight();
  }
}

/// Rich text without showing raw `**markdown**`.
InlineSpan noteInlineSpans(String text, TextStyle? base) {
  final children = <InlineSpan>[];
  var start = 0;
  for (final m in _boldToken.allMatches(text)) {
    if (m.start > start) {
      children.add(TextSpan(text: text.substring(start, m.start), style: base));
    }
    children.add(
      TextSpan(
        text: m.group(1),
        style: base?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
    start = m.end;
  }
  if (start < text.length) {
    children.add(TextSpan(text: text.substring(start), style: base));
  }
  if (children.isEmpty) {
    return TextSpan(text: text, style: base);
  }
  return TextSpan(children: children);
}

String notePreviewPlain(String body, {int maxLines = 3}) {
  final blocks = parseWorkspaceNoteBody(body);
  final lines = <String>[];
  for (final block in blocks) {
    switch (block) {
      case WorkspaceNoteHeading(:final text):
        lines.add(text);
      case WorkspaceNoteParagraph(:final text):
        lines.add(text.replaceAll(_boldToken, r'$1'));
      case WorkspaceNoteBullet(:final text):
        lines.add('• $text');
      case WorkspaceNoteChecklistGroup(:final items):
        final done = items.where((e) => e.checked).length;
        lines.add(
          items.isEmpty
              ? 'Checklist'
              : '$done of ${items.length} done · ${items.first.label}',
        );
    }
    if (lines.length >= maxLines) break;
  }
  if (lines.isEmpty) return body.trim();
  return lines.take(maxLines).join('\n');
}

int? noteChecklistProgress(String body) {
  final blocks = parseWorkspaceNoteBody(body);
  var total = 0;
  var done = 0;
  for (final block in blocks) {
    if (block is WorkspaceNoteChecklistGroup) {
      total += block.items.length;
      done += block.items.where((e) => e.checked).length;
    }
  }
  if (total == 0) return null;
  return ((done / total) * 100).round();
}

/// Designed note body — headings, paragraphs, bullets, interactive checklists.
class WorkspaceNoteBodyView extends StatelessWidget {
  const WorkspaceNoteBodyView({
    super.key,
    required this.body,
    this.onToggleChecklist,
    this.compact = false,
  });

  final String body;

  /// (groupIndex, itemIndex, checked) — null means read-only checkboxes.
  final void Function(int groupIndex, int itemIndex, bool checked)?
      onToggleChecklist;

  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final blocks = parseWorkspaceNoteBody(body);
    if (blocks.isEmpty) {
      return Text(
        'Empty note',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
      );
    }

    var checklistGroupIndex = 0;
    final children = <Widget>[];

    for (final block in blocks) {
      switch (block) {
        case WorkspaceNoteHeading(:final text):
          children.add(
            Padding(
              padding: EdgeInsets.only(top: children.isEmpty ? 0 : 16, bottom: 6),
              child: Text(
                text,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
              ),
            ),
          );
        case WorkspaceNoteParagraph(:final text):
          children.add(
            Padding(
              padding: EdgeInsets.only(top: children.isEmpty ? 0 : 10),
              child: Text.rich(
                noteInlineSpans(
                  text,
                  Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.45),
                ),
              ),
            ),
          );
        case WorkspaceNoteBullet(:final text):
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 10),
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
                    child: Text.rich(
                      noteInlineSpans(
                        text,
                        Theme.of(context).textTheme.bodyLarge?.copyWith(
                              height: 1.4,
                            ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        case WorkspaceNoteChecklistGroup(:final items):
          final g = checklistGroupIndex++;
          children.add(
            Padding(
              padding: EdgeInsets.only(top: children.isEmpty ? 0 : 12),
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
                      _ChecklistTile(
                        item: items[i],
                        compact: compact,
                        onChanged: onToggleChecklist == null
                            ? null
                            : (v) => onToggleChecklist!(g, i, v),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    );
  }
}

class _ChecklistTile extends StatelessWidget {
  const _ChecklistTile({
    required this.item,
    required this.onChanged,
    this.compact = false,
  });

  final WorkspaceNoteChecklistItem item;
  final ValueChanged<bool>? onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = Theme.of(context).textTheme.bodyLarge?.copyWith(
          height: 1.35,
          decoration: item.checked ? TextDecoration.lineThrough : null,
          color: item.checked ? scheme.onSurfaceVariant : scheme.onSurface,
        );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged!(!item.checked),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 10,
            vertical: compact ? 8 : 12,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 28,
                height: 28,
                child: Checkbox(
                  value: item.checked,
                  onChanged: onChanged == null
                      ? null
                      : (v) => onChanged!(v ?? false),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text.rich(noteInlineSpans(item.label, labelStyle)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
