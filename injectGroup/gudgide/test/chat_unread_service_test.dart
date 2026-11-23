import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/chat_unread_service.dart';

void main() {
  group('chatRoomIsUnread', () {
    final t0 = DateTime.utc(2026, 1, 1);
    final t1 = DateTime.utc(2026, 1, 1, 1);

    test('true for newer foreign message after watermark', () {
      expect(
        chatRoomIsUnread(
          lastMessageAt: t1,
          lastMessageAuthorId: 'peer',
          lastReadAt: t0,
          viewerUid: 'me',
        ),
        isTrue,
      );
    });

    test('false for own last message', () {
      expect(
        chatRoomIsUnread(
          lastMessageAt: t1,
          lastMessageAuthorId: 'me',
          lastReadAt: t0,
          viewerUid: 'me',
        ),
        isFalse,
      );
    });

    test('false without watermark (history baseline)', () {
      expect(
        chatRoomIsUnread(
          lastMessageAt: t1,
          lastMessageAuthorId: 'peer',
          lastReadAt: null,
          viewerUid: 'me',
        ),
        isFalse,
      );
    });
  });
}
