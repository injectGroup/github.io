/// Lightweight parse of AI chat prose into themed blocks (not a full markdown engine).
///
/// Why: Vertex often returns Gemini-style light markdown (`**bold**`, lists,
/// headings). Showing markers as plain [Text] looks broken; the UI renders these
/// blocks with [TextTheme] instead.
library;

enum AiMessageBlockKind { paragraph, heading, bullet, numbered }

class AiInlineSpanData {
  const AiInlineSpanData(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.appTarget,
  });

  final String text;
  final bool bold;
  final bool italic;

  /// In-app deep link id (e.g. `plan.home`) from `[Plan](app:plan.home)`.
  final String? appTarget;
}

class AiMessageBlock {
  const AiMessageBlock({
    required this.kind,
    required this.spans,
    this.headingLevel = 2,
    this.number,
  });

  final AiMessageBlockKind kind;
  final List<AiInlineSpanData> spans;
  final int headingLevel;
  final int? number;

  String get plainText => spans.map((s) => s.text).join();
}

/// Flatten AI prose to plain text (no markdown markers) for forms / drafts.
String aiMessagePlainText(String raw) {
  final blocks = parseAiMessage(raw);
  if (blocks.isEmpty) return _stripLeftoverMarkers(raw.trim());
  return blocks.map((b) => b.plainText).join('\n').trim();
}

/// Normalize model output, then split into display blocks.
List<AiMessageBlock> parseAiMessage(String raw) {
  final cleaned = _normalizeAiProse(raw);
  if (cleaned.isEmpty) return const [];

  final lines = cleaned.split('\n');
  final blocks = <AiMessageBlock>[];
  final paragraphBuf = <String>[];

  void flushParagraph() {
    if (paragraphBuf.isEmpty) return;
    final text = paragraphBuf.join(' ').trim();
    paragraphBuf.clear();
    if (text.isEmpty) return;
    blocks.add(
      AiMessageBlock(
        kind: AiMessageBlockKind.paragraph,
        spans: parseInlineSpans(text),
      ),
    );
  }

  for (final line in lines) {
    final trimmed = line.trimRight();
    final bare = trimmed.trim();
    if (bare.isEmpty) {
      flushParagraph();
      continue;
    }

    final heading = RegExp(r'^(#{1,3})\s+(.+)$').firstMatch(bare);
    if (heading != null) {
      flushParagraph();
      blocks.add(
        AiMessageBlock(
          kind: AiMessageBlockKind.heading,
          headingLevel: heading.group(1)!.length,
          spans: parseInlineSpans(heading.group(2)!.trim()),
        ),
      );
      continue;
    }

    final bullet = RegExp(r'^[-*•]\s+(.+)$').firstMatch(bare);
    if (bullet != null) {
      flushParagraph();
      blocks.add(
        AiMessageBlock(
          kind: AiMessageBlockKind.bullet,
          spans: parseInlineSpans(bullet.group(1)!.trim()),
        ),
      );
      continue;
    }

    final numbered = RegExp(r'^(\d+)[.)]\s+(.+)$').firstMatch(bare);
    if (numbered != null) {
      flushParagraph();
      blocks.add(
        AiMessageBlock(
          kind: AiMessageBlockKind.numbered,
          number: int.tryParse(numbered.group(1)!),
          spans: parseInlineSpans(numbered.group(2)!.trim()),
        ),
      );
      continue;
    }

    paragraphBuf.add(bare);
  }

  flushParagraph();
  return blocks;
}

/// Inline emphasis + in-app links. Strips leftover single backticks.
///
/// App links use Markdown shape `[Plan](app:plan.home)` so quota / guide
/// copy can underline a tappable Plan jump inside a normal chat bubble.
List<AiInlineSpanData> parseInlineSpans(String input) {
  final source = input
      .replaceAllMapped(
        RegExp(r'`([^`]+)`'),
        (m) => m.group(1) ?? '',
      )
      .trim();
  if (source.isEmpty) return const [];

  final spans = <AiInlineSpanData>[];
  final linkPattern = RegExp(
    r'\[([^\]]+)\]\(app:([a-z0-9][a-z0-9._-]*)\)',
    caseSensitive: false,
  );
  var index = 0;
  for (final match in linkPattern.allMatches(source)) {
    if (match.start > index) {
      spans.addAll(_parseEmphasisSpans(source.substring(index, match.start)));
    }
    final label = (match.group(1) ?? '').trim();
    final target = (match.group(2) ?? '').trim();
    if (label.isNotEmpty && target.isNotEmpty) {
      spans.add(AiInlineSpanData(label, appTarget: target));
    }
    index = match.end;
  }
  if (index < source.length) {
    spans.addAll(_parseEmphasisSpans(source.substring(index)));
  }
  final cleaned = spans.where((s) => s.text.isNotEmpty).toList();
  return cleaned.isEmpty ? [AiInlineSpanData(source)] : cleaned;
}

List<AiInlineSpanData> _parseEmphasisSpans(String source) {
  if (source.isEmpty) return const [];
  final spans = <AiInlineSpanData>[];
  // **bold** / __bold__ / *italic* / _italic_ (non-greedy, no cross-line)
  final pattern = RegExp(
    r'\*\*(.+?)\*\*|__(.+?)__|\*(.+?)\*|_(.+?)_',
    dotAll: false,
  );
  var index = 0;
  for (final match in pattern.allMatches(source)) {
    if (match.start > index) {
      spans.add(
        AiInlineSpanData(
          _stripLeftoverMarkers(source.substring(index, match.start)),
        ),
      );
    }
    final bold = match.group(1) ?? match.group(2);
    final italic = match.group(3) ?? match.group(4);
    if (bold != null) {
      spans.add(AiInlineSpanData(bold, bold: true));
    } else if (italic != null) {
      spans.add(AiInlineSpanData(italic, italic: true));
    }
    index = match.end;
  }
  if (index < source.length) {
    spans.add(AiInlineSpanData(_stripLeftoverMarkers(source.substring(index))));
  }
  return spans.where((s) => s.text.isNotEmpty).toList();
}

/// Why: truncated model JSON often leaves opening `**` with no close — hide that noise.
/// Do not trim: mid-string gaps must keep surrounding spaces.
String _stripLeftoverMarkers(String input) {
  return input.replaceAll('**', '').replaceAll('__', '');
}

String _normalizeAiProse(String raw) {
  var text = raw.replaceAll('\r\n', '\n').trim();
  if (text.isEmpty) return '';

  // Why: models sometimes wrap the whole reply in a fenced block.
  final fenced = RegExp(
    r'^```(?:markdown|md|text)?\s*\n([\s\S]*?)\n```$',
    caseSensitive: false,
  ).firstMatch(text);
  if (fenced != null) {
    text = fenced.group(1)!.trim();
  }

  // Soft-strip lone horizontal rules that read as markdown noise.
  text = text
      .split('\n')
      .where((line) => !RegExp(r'^-{3,}$|^\*{3,}$|^_{3,}$').hasMatch(line.trim()))
      .join('\n');

  return text.trim();
}
