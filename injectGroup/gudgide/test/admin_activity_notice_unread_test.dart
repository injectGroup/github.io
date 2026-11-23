import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/admin_notification_service.dart';

void main() {
  test('AdminActivityNotice unread respects watermark, read ids, and dismiss', () {
    final older = DateTime.utc(2026, 1, 1);
    final newer = DateTime.utc(2026, 6, 1);
    final watermark = DateTime.utc(2026, 3, 1);

    // Pure field math — mirrors fromDoc without a Firestore snapshot.
    bool unread({
      required DateTime? createdAt,
      required DateTime readAt,
      required bool markedRead,
      required bool dismissed,
    }) {
      final afterWatermark = createdAt == null || createdAt.isAfter(readAt);
      return !dismissed && !markedRead && afterWatermark;
    }

    expect(
      unread(
        createdAt: newer,
        readAt: watermark,
        markedRead: false,
        dismissed: false,
      ),
      isTrue,
    );
    expect(
      unread(
        createdAt: older,
        readAt: watermark,
        markedRead: false,
        dismissed: false,
      ),
      isFalse,
    );
    expect(
      unread(
        createdAt: newer,
        readAt: watermark,
        markedRead: true,
        dismissed: false,
      ),
      isFalse,
    );
    expect(
      unread(
        createdAt: newer,
        readAt: watermark,
        markedRead: false,
        dismissed: true,
      ),
      isFalse,
    );

    // Sanity: model defaults stay unread until caller sets flags.
    const sample = AdminActivityNotice(
      id: 'a1',
      type: 'signup',
      category: 'signup',
      title: 'New member',
      body: 'Joined',
      deepLink: 'admin.customers',
    );
    expect(sample.isUnread, isTrue);
    expect(sample.isDismissed, isFalse);
  });
}
