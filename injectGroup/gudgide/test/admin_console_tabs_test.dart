import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/session_state.dart';
import 'package:gudgide/core/user_profile.dart';
import 'package:gudgide/features/admin/admin_screen.dart';
import 'package:gudgide/services/admin_access_service.dart';

void main() {
  test('staff roles get full Admin console tabs including Team', () {
    expect(
      adminTabsForRoles(['staff']),
      [
        AdminConsoleTab.overview,
        AdminConsoleTab.safety,
        AdminConsoleTab.knowledge,
        AdminConsoleTab.partners,
        AdminConsoleTab.insights,
        AdminConsoleTab.team,
      ],
    );
  });

  test('partner-only roles get Partners tab only', () {
    expect(
      adminTabsForRoles(['partner']),
      [AdminConsoleTab.partners],
    );
  });

  test('superAdmin includes Team', () {
    expect(adminTabsForRoles(['superAdmin']), contains(AdminConsoleTab.team));
  });

  test('FakeAdminAccess revokeInvite removes email', () async {
    final store = InMemoryAdminStore();
    store.reset();
    final access = FakeAdminAccess(store: store);
    final superS = SessionState();
    superS.applyProfile(
      UserProfile(uid: 'boss', email: 'boss@gudgide.com', emailVerified: true),
    );
    superS.applyAdminAccess(
      roles: const ['superAdmin'],
      bootstrapClaimed: true,
      canSeeAdminSwitch: true,
      isAdmin: true,
    );
    store.superAdminUid = 'boss';
    store.rolesByUid['boss'] = ['superAdmin'];

    final invite = await access.inviteStaff(
      superS,
      email: 'staff@gudgide.com',
    );
    expect(invite.ok, isTrue);

    final revoke = await access.revokeInvite(
      superS,
      email: 'staff@gudgide.com',
    );
    expect(revoke.ok, isTrue);
    expect(superS.staffEmails.contains('staff@gudgide.com'), isFalse);
  });
}
