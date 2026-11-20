import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/features/chat/community_rules.dart';
import 'package:gudgide/features/chat/composer_tokens.dart';
import 'package:gudgide/services/community_chat_service.dart';

const _topicTags = ['visa', 'housing', 'school'];

RoomMessage _msg(String id, String author, {String? name, bool ai = false}) =>
    RoomMessage(
      id: id,
      authorId: author,
      text: 'hi',
      createdAt: DateTime.utc(2026, 1, 1),
      status: 'active',
      clientId: id,
      fromAi: ai,
      nametag: name == null ? null : AuthorNametag(displayName: name),
    );

void main() {
  group('activeComposerToken', () {
    test('finds @ and # words under the cursor', () {
      final at = activeComposerToken('hello @gu', 9)!;
      expect(at.trigger, ComposerTrigger.mention);
      expect(at.query, 'gu');
      expect(at.start, 6);

      final topic = activeComposerToken('#hou', 4)!;
      expect(topic.trigger, ComposerTrigger.topic);
      expect(topic.query, 'hou');
    });

    test('ignores emails and finished words', () {
      expect(activeComposerToken('a@b.com', 7), isNull);
      expect(activeComposerToken('@gudgide hello', 14), isNull);
      expect(activeComposerToken('plain text', 5), isNull);
    });
  });

  test('applyComposerSuggestion replaces the word and moves the cursor', () {
    final token = activeComposerToken('ask @gu now', 7)!;
    final applied = applyComposerSuggestion('ask @gu now', token, 'gudgide');
    expect(applied.text, 'ask @gudgide now');
    expect(applied.cursor, 13);
  });

  group('insertComposerTag', () {
    test('adds a separating space after text and moves the cursor', () {
      final r = insertComposerTag('hello', 5, ComposerTrigger.mention, 'Ada');
      expect(r.text, 'hello @Ada ');
      expect(r.cursor, 11);
    });

    test('inserts at the start of an empty composer without a space', () {
      final r = insertComposerTag('', 0, ComposerTrigger.topic, 'visa');
      expect(r.text, '#visa ');
      expect(r.cursor, 6);
    });

    test('completes a half-typed tag instead of duplicating the symbol', () {
      final r = insertComposerTag(
        'ask @gu',
        7,
        ComposerTrigger.mention,
        'gudgide',
      );
      expect(r.text, 'ask @gudgide ');
    });

    test('keeps text after the cursor', () {
      final r = insertComposerTag('a b', 1, ComposerTrigger.topic, 'jobs');
      expect(r.text, 'a #jobs b');
    });
  });

  test('composerSuggestions with a high limit lists every topic given', () {
    final topic = activeComposerToken('#', 1)!;
    expect(
      composerSuggestions(
        topic,
        memberHandles: const [],
        topicTags: _topicTags,
        limit: 100,
      ),
      _topicTags,
    );
  });

  test('memberHandles skips AI, self and duplicates, newest first', () {
    final handles = memberHandles([
      _msg('1', 'a', name: 'Ada Obi'),
      _msg('2', 'b', name: 'Tunde'),
      _msg('3', 'gudgide_ai', name: 'gudgide AI', ai: true),
      _msg('4', 'me', name: 'Me Myself'),
      _msg('5', 'a', name: 'Ada Obi'),
    ], selfAuthorId: 'me');
    expect(handles, ['AdaObi', 'Tunde']);
  });

  test('composerSuggestions offers the guide first and filters', () {
    final mention = activeComposerToken('@', 1)!;
    expect(
      composerSuggestions(
        mention,
        memberHandles: ['Tunde'],
        topicTags: _topicTags,
      ).take(2),
      ['gudgide', 'Tunde'],
    );
    final topic = activeComposerToken('#ho', 3)!;
    expect(
      composerSuggestions(
        topic,
        memberHandles: const [],
        topicTags: _topicTags,
      ),
      [
        'housing', // prefix match first
        'school', // then contains match
      ],
    );
  });

  test(
    'intro shows the welcome first, then rules without a second welcome',
    () {
      final intro = communityIntroMessages();
      expect(intro.map((m) => m.id), [
        kCommunityWelcomeMessageId,
        kCommunityRulesMessageId,
      ]);
      expect(intro.every((m) => m.fromAi), isTrue);
      expect(intro.first.text, startsWith('Welcome to the community'));
      final rules = intro.last.text;
      expect(rules, startsWith('## Community rules'));
      expect(rules.toLowerCase(), isNot(contains('welcome')));
      expect(rules, contains('@gudgide'));
      expect(rules, contains('#housing'));
      expect(rules, contains('Do not share contact details'));
    },
  );
}
