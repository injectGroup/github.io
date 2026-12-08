import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/ai_message_format.dart';

void main() {
  test('plain paragraph stays a single block without markdown noise', () {
    final blocks = parseAiMessage('Welcome to gudgide. Ask me anything.');
    expect(blocks, hasLength(1));
    expect(blocks.first.kind, AiMessageBlockKind.paragraph);
    expect(blocks.first.plainText, 'Welcome to gudgide. Ask me anything.');
  });

  test('bold and italic markers become emphasis spans', () {
    final spans = parseInlineSpans('Use **NHS** and _never_ share passwords.');
    expect(spans.map((s) => s.text).join(), 'Use NHS and never share passwords.');
    expect(spans.where((s) => s.bold).map((s) => s.text), ['NHS']);
    expect(spans.where((s) => s.italic).map((s) => s.text), ['never']);
  });

  test('headings and lists parse into themed blocks', () {
    const raw = '''
## Next steps
- Bring your passport
- Book biometrics

1. Confirm address
2. Upload ID
''';
    final blocks = parseAiMessage(raw);
    expect(blocks.first.kind, AiMessageBlockKind.heading);
    expect(blocks.first.plainText, 'Next steps');
    expect(
      blocks.where((b) => b.kind == AiMessageBlockKind.bullet),
      hasLength(2),
    );
    expect(
      blocks.where((b) => b.kind == AiMessageBlockKind.numbered),
      hasLength(2),
    );
    expect(blocks.last.plainText, 'Upload ID');
  });

  test('fenced markdown wrappers are stripped', () {
    final blocks = parseAiMessage('```markdown\nHello **Ada**\n```');
    expect(blocks, hasLength(1));
    expect(blocks.first.plainText, 'Hello Ada');
    expect(blocks.first.spans.any((s) => s.bold && s.text == 'Ada'), isTrue);
  });

  test('unmatched bold markers are stripped from display text', () {
    final blocks = parseAiMessage(
      'To help tailor your sponsored search, **what specific role?',
    );
    expect(blocks, hasLength(1));
    expect(
      blocks.first.plainText,
      'To help tailor your sponsored search, what specific role?',
    );
    expect(blocks.first.plainText.contains('**'), isFalse);
  });

  test('aiMessagePlainText flattens emphasis for form drafts', () {
    expect(
      aiMessagePlainText('Draft: **Skilled Worker** route next.'),
      'Draft: Skilled Worker route next.',
    );
  });

  test('app deep links parse as underlined chat targets', () {
    final spans = parseInlineSpans(
      "Open [Plan](app:plan.home) and check out Plus.",
    );
    expect(spans.map((s) => s.text).join(), 'Open Plan and check out Plus.');
    final link = spans.singleWhere((s) => s.appTarget != null);
    expect(link.text, 'Plan');
    expect(link.appTarget, 'plan.home');
    expect(
      aiMessagePlainText('See [Plan](app:plan.home) for Plus.'),
      'See Plan for Plus.',
    );
  });
}
