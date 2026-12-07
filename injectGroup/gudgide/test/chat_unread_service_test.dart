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

  group('chatRoomUnreadCount', () {
    final t0 = DateTime.utc(2026, 1, 1);
    final t1 = DateTime.utc(2026, 1, 1, 1);

    test('uses messageCount delta when unread', () {
      expect(
        chatRoomUnreadCount(
          lastMessageAt: t1,
          lastMessageAuthorId: 'peer',
          lastReadAt: t0,
          viewerUid: 'me',
          messageCount: 15,
          lastReadMessageCount: 12,
        ),
        3,
      );
    });

    test('falls back to 1 when seq is missing', () {
      expect(
        chatRoomUnreadCount(
          lastMessageAt: t1,
          lastMessageAuthorId: 'peer',
          lastReadAt: t0,
          viewerUid: 'me',
        ),
        1,
      );
    });

    test('returns 0 when not unread', () {
      expect(
        chatRoomUnreadCount(
          lastMessageAt: t1,
          lastMessageAuthorId: 'me',
          lastReadAt: t0,
          viewerUid: 'me',
          messageCount: 15,
          lastReadMessageCount: 12,
        ),
        0,
      );
    });

    test('returns 0 when seq caught up even if timestamps still unread', () {
      expect(
        chatRoomUnreadCount(
          lastMessageAt: t1,
          lastMessageAuthorId: 'peer',
          lastReadAt: t0,
          viewerUid: 'me',
          messageCount: 15,
          lastReadMessageCount: 15,
        ),
        0,
      );
      expect(
        chatRoomUnreadCount(
          lastMessageAt: t1,
          lastMessageAuthorId: 'peer',
          lastReadAt: t0,
          viewerUid: 'me',
          messageCount: 10,
          lastReadMessageCount: 12,
        ),
        0,
      );
    });

    test('caps at 99', () {
      expect(
        chatRoomUnreadCount(
          lastMessageAt: t1,
          lastMessageAuthorId: 'peer',
          lastReadAt: t0,
          viewerUid: 'me',
          messageCount: 200,
          lastReadMessageCount: 50,
        ),
        99,
      );
    });
  });

  group('formatChatUnreadLabel', () {
    test('empty for zero', () {
      expect(formatChatUnreadLabel(0), '');
    });

    test('plain number under 100', () {
      expect(formatChatUnreadLabel(7), '7');
    });

    test('99+ when over cap', () {
      expect(formatChatUnreadLabel(100), '99+');
    });
  });

  group('actionableChatUnreadTotal', () {
    test('Free excludes Plus-locked lounge unread from shell/OS totals', () {
      expect(
        actionableChatUnreadTotal(
          byRoom: const {
            'uk_general': 3,
            'pai_member1': 1,
          },
          isPlus: false,
          corridor: 'UK',
        ),
        1,
      );
    });

    test('Plus counts lounge + private AI', () {
      expect(
        actionableChatUnreadTotal(
          byRoom: const {
            'uk_general': 2,
            'pai_member1': 1,
          },
          isPlus: true,
          corridor: 'UK',
        ),
        3,
      );
    });

    test('primaryActionableUnreadRoomId skips locked Free rooms', () {
      expect(
        primaryActionableUnreadRoomId(
          byRoom: const {
            'uk_general': 5,
            'pai_member1': 1,
          },
          isPlus: false,
          corridor: 'UK',
        ),
        'pai_member1',
      );
      expect(
        primaryActionableUnreadRoomId(
          byRoom: const {'uk_general': 5},
          isPlus: false,
          corridor: 'UK',
        ),
        isNull,
      );
    });
  });

  group('chatUnreadBaselineGate', () {
    test('shouldBaselineWatermarks requires reads ready and full room set', () {
      expect(
        chatUnreadShouldBaseline(
          alreadyBaselined: false,
          readsReady: false,
          roomSnapCount: 3,
          roomIdCount: 3,
        ),
        isFalse,
      );
      expect(
        chatUnreadShouldBaseline(
          alreadyBaselined: false,
          readsReady: true,
          roomSnapCount: 2,
          roomIdCount: 3,
        ),
        isFalse,
      );
      expect(
        chatUnreadShouldBaseline(
          alreadyBaselined: true,
          readsReady: true,
          roomSnapCount: 3,
          roomIdCount: 3,
        ),
        isFalse,
      );
      expect(
        chatUnreadShouldBaseline(
          alreadyBaselined: false,
          readsReady: true,
          roomSnapCount: 3,
          roomIdCount: 3,
        ),
        isTrue,
      );
    });
  });
}
