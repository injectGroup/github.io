import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/community_chat_service.dart';
import 'package:gudgide/services/reputation_scoring.dart';

void main() {
  test('default rooms cover UK topics and NG general', () {
    expect(kDefaultChatRooms.any((r) => r.id == 'uk_visas'), isTrue);
    expect(kDefaultChatRooms.any((r) => r.id == 'ng_general'), isTrue);
  });

  test('nametag guide label reflects tier', () {
    const member = AuthorNametag(displayName: 'Ada', level: 2);
    expect(member.guideLabel, 'Level 2 Guide');
    const gold = AuthorNametag(
      displayName: 'Ada',
      level: 8,
      tier: ReputationTier.gold,
    );
    expect(gold.guideLabel.contains('Gold'), isTrue);
  });

  test('chat image quality targets smaller payloads', () {
    expect(chatImageQualityForBytes(900000), lessThan(50));
    expect(chatImageQualityForBytes(100000), greaterThan(70));
  });

  test('sortRoomMessages is chronological', () {
    final a = RoomMessage(
      id: 'a',
      authorId: 'u',
      text: 'first',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
    );
    final b = RoomMessage(
      id: 'b',
      authorId: 'u',
      text: 'second',
      createdAt: DateTime(2026, 1, 2),
      status: 'active',
      clientId: 'c2',
    );
    final sorted = sortRoomMessages([b, a]);
    expect(sorted.first.id, 'a');
    expect(sorted.last.id, 'b');
  });

  test('mergeMessagesById upserts without dropping siblings', () {
    final a = RoomMessage(
      id: 'm1',
      authorId: 'u',
      text: 'first',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
    );
    final b = RoomMessage(
      id: 'm2',
      authorId: 'u',
      text: 'second',
      createdAt: DateTime(2026, 1, 2),
      status: 'active',
      clientId: 'c2',
    );
    final merged = mergeMessagesById([a], b);
    expect(merged.map((m) => m.id), containsAll(['m1', 'm2']));
    final replaced = mergeMessagesById(merged, RoomMessage(
      id: 'm1',
      authorId: 'u',
      text: 'edited',
      createdAt: DateTime(2026, 1, 1),
      status: 'active',
      clientId: 'c1',
    ));
    expect(replaced.where((m) => m.id == 'm1').single.text, 'edited');
  });

  test('mergeMessagesById replaces local AI optimistic with server twin', () {
    final local = RoomMessage(
      id: 'local-ai-guide-1',
      authorId: 'gudgide_ai',
      text: 'Here is the NHS surcharge info 💙',
      createdAt: DateTime(2026, 1, 2),
      status: 'active',
      clientId: 'ai-guide-1',
      fromAi: true,
      citations: const [
        {'title': 'GOV.UK', 'url': 'https://www.gov.uk'},
      ],
    );
    final server = RoomMessage(
      id: 'server-99',
      authorId: 'gudgide_ai',
      text: 'Here is the NHS surcharge info 💙',
      createdAt: DateTime(2026, 1, 2, 0, 0, 1),
      status: 'active',
      clientId: 'ai-guide-1',
      fromAi: true,
    );
    final merged = mergeMessagesById([local], server);
    expect(merged, hasLength(1));
    expect(merged.single.id, 'server-99');
    expect(merged.single.citations, isNotEmpty);
  });
}
