import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/community_chat_service.dart';

void main() {
  group('private AI room ids', () {
    test('builds and parses pai_{uid}', () {
      expect(privateAiRoomIdFor('abc123'), 'pai_abc123');
      expect(isPrivateAiRoomId('pai_abc123'), isTrue);
      expect(isPrivateAiRoomId(kPrivateAiChatId), isTrue);
      expect(isPrivateAiRoomId('uk_general'), isFalse);
      expect(privateAiOwnerUid('pai_abc123'), 'abc123');
      expect(privateAiOwnerUid('uk_general'), isNull);
    });

    test('intro copy is stable', () {
      expect(
        kPrivateAiIntroText,
        contains('This is your private chat with me — only you see it.'),
      );
      expect(kPrivateAiIntroText, contains('Community Lounge'));
      expect(
        kPrivateAiIntroText,
        contains('every gudgide AI guide'),
      );
      expect(kPrivateAiIntroText, contains('AI app help'));
      expect(kPrivateAiIntroText, contains('Ask for anything'));
    });

    test('privateAiRoomInfo marks privateAi kind', () {
      final info = privateAiRoomInfo(roomId: 'pai_x', corridor: 'UK');
      expect(info.isPrivateAi, isTrue);
      expect(info.isLounge, isFalse);
      expect(
        roomAccessForStage(userStage: 1, room: info, isPlus: false),
        RoomAccess.home,
      );
    });
  });
}
