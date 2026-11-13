import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/services/admin_access_service.dart';

void main() {
  late InMemoryAdminStore store;
  late FakeAdminAccess access;

  setUp(() {
    store = InMemoryAdminStore();
    store.reset();
    access = FakeAdminAccess(store: store);
  });

  SessionState sessionFor({
    required String uid,
    required String email,
  }) {
    final session = SessionState();
    session.applyProfile(
      UserProfile(uid: uid, email: email, emailVerified: true),
    );
    return session;
  }

  test('first switch-on claims superAdmin', () async {
    final first = sessionFor(uid: 'u1', email: 'owner@gudgide.com');
    await access.refreshAccess(first);
    expect(first.canSeeAdminSwitch, isTrue);

    final result = await access.setAdminEnabled(first, enabled: true);
    expect(result.ok, isTrue);
    expect(first.roles, contains('superAdmin'));
    expect(first.isAdmin, isTrue);
    expect(first.adminBootstrapClaimed, isTrue);
    expect(store.superAdminUid, 'u1');
  });

  test('after claim, other users cannot see the admin switch', () async {
    final first = sessionFor(uid: 'u1', email: 'owner@gudgide.com');
    await access.setAdminEnabled(first, enabled: true);

    final other = sessionFor(uid: 'u2', email: 'customer@gudgide.com');
    await access.refreshAccess(other);
    expect(other.canSeeAdminSwitch, isFalse);
    expect(other.isAdmin, isFalse);

    final denied = await access.setAdminEnabled(other, enabled: true);
    expect(denied.ok, isFalse);
    expect(denied.message, contains('locked'));
  });

  test('invited email sees the switch and can enable staff admin', () async {
    final first = sessionFor(uid: 'u1', email: 'owner@gudgide.com');
    await access.setAdminEnabled(first, enabled: true);

    final invite = await access.inviteStaff(
      first,
      email: 'Staff@gudgide.com',
    );
    expect(invite.ok, isTrue);
    expect(first.staffEmails, contains('staff@gudgide.com'));

    final staff = sessionFor(uid: 'u3', email: 'staff@gudgide.com');
    await access.refreshAccess(staff);
    expect(staff.canSeeAdminSwitch, isTrue);

    final enabled = await access.setAdminEnabled(staff, enabled: true);
    expect(enabled.ok, isTrue);
    expect(staff.roles, contains('staff'));
    expect(staff.isAdmin, isTrue);
  });

  test('non-superAdmin cannot invite', () async {
    final customer = sessionFor(uid: 'u2', email: 'customer@gudgide.com');
    final result =
        await access.inviteStaff(customer, email: 'x@gudgide.com');
    expect(result.ok, isFalse);
  });
}
