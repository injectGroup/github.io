import 'package:material_ui/material_ui.dart';
import 'package:gudgide/core/ai_message_format.dart';
import 'package:gudgide/core/app_nav_scope.dart';

/// Renders AI chat prose with gudgide [TextTheme] — Gemini-clean, not raw markdown.
///
/// Why: assistant replies often include light markdown; this maps it to theme
/// hierarchy (headings, emphasis, lists) so bubbles stay readable. In-app links
/// (`[Plan](app:plan.home)`) render as underlined tappable text inside the bubble.
class AiMessageText extends StatelessWidget {
  const AiMessageText(
    this.text, {
    super.key,
    required this.color,
    this.baseStyle,
  });

  final String text;
  final Color color;
  final TextStyle? baseStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final body = (baseStyle ?? theme.bodyMedium)?.copyWith(
          color: color,
          height: 1.55,
        ) ??
        TextStyle(color: color, height: 1.55, fontSize: 17);

    final blocks = parseAiMessage(text);
    if (blocks.isEmpty) {
      return Text('', style: body);
    }

    // Single plain paragraph — avoid extra Column overhead / spacing quirks.
    if (blocks.length == 1 && blocks.first.kind == AiMessageBlockKind.paragraph) {
      return Text.rich(_rich(context, blocks.first.spans, body));
    }

    final children = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      final block = blocks[i];
      final isLast = i == blocks.length - 1;
      children.add(_buildBlock(context, block, body, theme));
      if (!isLast) {
        children.add(SizedBox(height: _gapAfter(block)));
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: children,
    );
  }

  double _gapAfter(AiMessageBlock block) {
    return switch (block.kind) {
      AiMessageBlockKind.heading => 8,
      AiMessageBlockKind.bullet || AiMessageBlockKind.numbered => 6,
      AiMessageBlockKind.paragraph => 10,
    };
  }

  Widget _buildBlock(
    BuildContext context,
    AiMessageBlock block,
    TextStyle body,
    TextTheme theme,
  ) {
    switch (block.kind) {
      case AiMessageBlockKind.heading:
        final style = _headingStyle(theme, block.headingLevel, body);
        return Text.rich(_rich(context, block.spans, style));
      case AiMessageBlockKind.paragraph:
        return Text.rich(_rich(context, block.spans, body));
      case AiMessageBlockKind.bullet:
        return _listRow(
          markerWidth: 14,
          marker: Text(
            '•',
            style: body.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.45,
            ),
          ),
          child: Text.rich(_rich(context, block.spans, body)),
        );
      case AiMessageBlockKind.numbered:
        final n = block.number ?? 1;
        return _listRow(
          markerWidth: 22,
          marker: Text(
            '$n.',
            style: body.copyWith(
              fontWeight: FontWeight.w600,
              height: 1.45,
            ),
          ),
          child: Text.rich(_rich(context, block.spans, body)),
        );
    }
  }

  Widget _listRow({
    required double markerWidth,
    required Widget marker,
    required Widget child,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: markerWidth, child: marker),
        const SizedBox(width: 6),
        Expanded(child: child),
      ],
    );
  }

  TextStyle _headingStyle(TextTheme theme, int level, TextStyle body) {
    final base = switch (level) {
      1 => theme.titleLarge,
      3 => theme.titleSmall,
      _ => theme.titleMedium,
    };
    return (base ?? body).copyWith(
      color: color,
      fontWeight: FontWeight.w600,
      height: 1.3,
    );
  }

  TextSpan _rich(
    BuildContext context,
    List<AiInlineSpanData> spans,
    TextStyle base,
  ) {
    final linkColor = Theme.of(context).colorScheme.primary;
    return TextSpan(
      style: base,
      children: [
        for (final span in spans)
          if (span.appTarget != null && span.appTarget!.trim().isNotEmpty)
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: GestureDetector(
                onTap: () => openAppNavTarget(context, span.appTarget!.trim()),
                child: Text(
                  span.text,
                  style: base.copyWith(
                    color: linkColor,
                    decoration: TextDecoration.underline,
                    decorationColor: linkColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            TextSpan(
              text: span.text,
              style: base.copyWith(
                fontWeight: span.bold ? FontWeight.w700 : base.fontWeight,
                fontStyle: span.italic ? FontStyle.italic : base.fontStyle,
              ),
            ),
      ],
    );
  }
}
