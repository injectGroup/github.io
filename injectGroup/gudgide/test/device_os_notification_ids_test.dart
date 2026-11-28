import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/device_os_notifications.dart';

void main() {
  test('chat unread uses a single stable OS id', () {
    expect(osChatUnreadNotificationId(), 920001);
  });

  test('inbox summary uses a stable OS id outside Workspace locals', () {
    expect(osInboxSummaryNotificationId(), 930001);
    expect(osInboxSummaryNotificationId(), greaterThan(179));
  });

  test('inbox item ids are stable and stay in the inbox band', () {
    final a = osInboxItemNotificationId('notif_abc');
    final b = osInboxItemNotificationId('notif_abc');
    final c = osInboxItemNotificationId('notif_other');
    expect(a, b);
    expect(a, isNot(c));
    expect(a, greaterThanOrEqualTo(930010));
    expect(a, lessThan(940000));
  });

  test('empty inbox id falls back to summary', () {
    expect(osInboxItemNotificationId(''), osInboxSummaryNotificationId());
    expect(osInboxItemNotificationId('   '), osInboxSummaryNotificationId());
  });
}
