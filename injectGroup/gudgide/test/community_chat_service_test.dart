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
}
