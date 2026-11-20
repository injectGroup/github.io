import 'package:gudgide/services/community_chat_service.dart';

/// Symbols that open a suggestion strip above the chat composer.
///
/// `@` addresses a person (replies, search for a member) and `#` tags a topic.
enum ComposerTrigger {
  mention('@'),
  topic('#');

  const ComposerTrigger(this.symbol);

  final String symbol;
}

/// The `@name` / `#topic` word the cursor is currently inside.
class ComposerToken {
  const ComposerToken({
    required this.trigger,
    required this.query,
    required this.start,
    required this.end,
  });

  final ComposerTrigger trigger;

  /// Text typed after the symbol, used to filter suggestions.
  final String query;

  /// Index of the symbol; [end] is the cursor (exclusive).
  final int start;
  final int end;

  @override
  bool operator ==(Object other) =>
      other is ComposerToken &&
      other.trigger == trigger &&
      other.query == query &&
      other.start == start &&
      other.end == end;

  @override
  int get hashCode => Object.hash(trigger, query, start, end);
}

/// Topics offered after `#`; the Journey rooms use the first three as well.
const kChatTopics = <String>[
  'launchpad',
  'arrival',
  'wealth',
  'visa',
  'documents',
  'funding',
  'housing',
  'banking',
  'jobs',
  'travel',
  'school',
  'health',
];

/// Always offered first after `@` — the AI guide answers when mentioned.
const kGuideHandle = 'gudgide';

bool _isSpace(String ch) => ch.trim().isEmpty;

/// Returns the `@`/`#` word ending at [cursor], or null when the cursor is not
/// in one.
///
/// Why: the symbol only counts at the start of a word, so an email such as
/// `a@b.com` never opens suggestions.
ComposerToken? activeComposerToken(String text, int cursor) {
  if (cursor < 0 || cursor > text.length) return null;
  for (var i = cursor; i > 0; i--) {
    final ch = text[i - 1];
    if (ch == '@' || ch == '#') {
      final startsWord = i - 1 == 0 || _isSpace(text[i - 2]);
      if (!startsWord) return null;
      return ComposerToken(
        trigger: ch == '@' ? ComposerTrigger.mention : ComposerTrigger.topic,
        query: text.substring(i, cursor),
        start: i - 1,
        end: cursor,
      );
    }
    if (_isSpace(ch)) return null;
  }
  return null;
}

/// Replaces [token] with `@value ` / `#value ` and returns the new cursor.
({String text, int cursor}) applyComposerSuggestion(
  String text,
  ComposerToken token,
  String value,
) {
  final before = text.substring(0, token.start);
  final insert = '${token.trigger.symbol}$value ';
  var tail = text.substring(token.end);
  // Why: the insert already ends in a space; avoid doubling an existing one.
  if (tail.startsWith(' ')) tail = tail.substring(1);
  return (text: '$before$insert$tail', cursor: before.length + insert.length);
}

/// Inserts `@value ` / `#value ` at [cursor], or completes the word the cursor
/// is already in. Used by the tag search sheet, which is opened without a
/// partly typed token.
///
/// Why: the symbol only counts at the start of a word, so a space is added
/// before it when the cursor sits right after other text.
({String text, int cursor}) insertComposerTag(
  String text,
  int cursor,
  ComposerTrigger trigger,
  String value,
) {
  final at = cursor.clamp(0, text.length);
  final active = activeComposerToken(text, at);
  if (active != null && active.trigger == trigger) {
    return applyComposerSuggestion(text, active, value);
  }
  final before = text.substring(0, at);
  final needsSpace = before.isNotEmpty && !_isSpace(before[before.length - 1]);
  final insert = '${needsSpace ? ' ' : ''}${trigger.symbol}$value ';
  var tail = text.substring(at);
  if (tail.startsWith(' ')) tail = tail.substring(1);
  return (text: '$before$insert$tail', cursor: before.length + insert.length);
}

/// `@` handle for a display name: spaces removed so it stays one word.
String mentionHandle(String displayName) =>
    displayName.replaceAll(RegExp(r'\s+'), '');

/// Handles of members who have posted in [messages], newest first, excluding
/// the AI/system lines and [selfAuthorId].
List<String> memberHandles(
  Iterable<RoomMessage> messages, {
  String? selfAuthorId,
}) {
  final seen = <String>{};
  final handles = <String>[];
  for (final m in messages.toList().reversed) {
    if (m.fromAi || m.isSystem || m.authorId == selfAuthorId) continue;
    final name = m.nametag?.displayName.trim() ?? '';
    if (name.isEmpty) continue;
    final handle = mentionHandle(name);
    if (seen.add(handle.toLowerCase())) handles.add(handle);
  }
  return handles;
}

/// Suggestions for [token]: matches are case-insensitive and prefix matches
/// come before contains matches.
List<String> composerSuggestions(
  ComposerToken token, {
  required List<String> memberHandles,
  int limit = 8,
}) {
  final pool = token.trigger == ComposerTrigger.mention
      ? <String>[kGuideHandle, ...memberHandles]
      : kChatTopics;
  final q = token.query.toLowerCase();
  if (q.isEmpty) return pool.take(limit).toList();
  final prefix = pool.where((s) => s.toLowerCase().startsWith(q));
  final inner = pool.where(
    (s) => !s.toLowerCase().startsWith(q) && s.toLowerCase().contains(q),
  );
  return [...prefix, ...inner].take(limit).toList();
}
