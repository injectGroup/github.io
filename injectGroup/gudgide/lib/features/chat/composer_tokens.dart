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

/// Always offered first after `@` — the AI guide answers when mentioned.
const kGuideHandle = 'gudgide';

/// Handles that address the AI guide, not a member inbox alert.
const kGuideMentionHandles = <String>{
  kGuideHandle,
  'ai',
  'guide',
};

/// Cap client-stamped mention uids so one message cannot spam the inbox.
const kMaxMessageMentions = 5;

bool _isSpace(String ch) => ch.trim().isEmpty;

bool isGuideMentionHandle(String handle) =>
    kGuideMentionHandles.contains(handle.trim().toLowerCase());

/// `@handles` in [text] (word-start `@` only — emails stay ignored).
List<String> extractMentionHandles(String text) {
  // Why: avoid lookbehind — walk the char before `@` so `a@b.com` is skipped.
  final re = RegExp(r'@([A-Za-z0-9][A-Za-z0-9_-]{0,63})\b');
  final seen = <String>{};
  final out = <String>[];
  for (final match in re.allMatches(text)) {
    if (match.start > 0) {
      final prev = text[match.start - 1];
      if (RegExp(r'[\w.]').hasMatch(prev)) continue;
    }
    final handle = match.group(1)?.trim() ?? '';
    if (handle.isEmpty) continue;
    final key = handle.toLowerCase();
    if (seen.add(key)) out.add(handle);
  }
  return out;
}

/// Newest-first handle → authorId for room posters (excludes AI / self optional).
Map<String, String> memberHandleAuthorIds(
  Iterable<RoomMessage> messages, {
  String? selfAuthorId,
}) {
  final out = <String, String>{};
  for (final m in messages.toList().reversed) {
    if (m.fromAi || m.isSystem) continue;
    if (selfAuthorId != null && m.authorId == selfAuthorId) continue;
    final name = m.nametag?.displayName.trim() ?? '';
    if (name.isEmpty || m.authorId.trim().isEmpty) continue;
    final key = mentionHandle(name).toLowerCase();
    out.putIfAbsent(key, () => m.authorId.trim());
  }
  return out;
}

/// Resolves `@handles` in [text] to member uids for the message `mentions` field.
List<String> resolveMentionUids({
  required String text,
  required Map<String, String> handleToAuthorId,
  required String selfAuthorId,
  int max = kMaxMessageMentions,
}) {
  final self = selfAuthorId.trim();
  final seen = <String>{};
  final out = <String>[];
  for (final handle in extractMentionHandles(text)) {
    if (isGuideMentionHandle(handle)) continue;
    final uid = handleToAuthorId[handle.toLowerCase()]?.trim() ?? '';
    if (uid.isEmpty || uid == self) continue;
    if (uid.contains('/') || uid.length > 128) continue;
    if (!seen.add(uid)) continue;
    out.add(uid);
    if (out.length >= max) break;
  }
  return out;
}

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
/// come before contains matches. [topicTags] is the ranked `#` list from
/// `rankedTopicTags` (stage- and corridor-aware).
List<String> composerSuggestions(
  ComposerToken token, {
  required List<String> memberHandles,
  required List<String> topicTags,
  int limit = 8,
}) {
  final pool = token.trigger == ComposerTrigger.mention
      ? <String>[kGuideHandle, ...memberHandles]
      : topicTags;
  final q = token.query.toLowerCase();
  if (q.isEmpty) return pool.take(limit).toList();
  final prefix = pool.where((s) => s.toLowerCase().startsWith(q));
  final inner = pool.where(
    (s) => !s.toLowerCase().startsWith(q) && s.toLowerCase().contains(q),
  );
  return [...prefix, ...inner].take(limit).toList();
}
