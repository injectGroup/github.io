/// Granular Admin console privileges (super admin assigns on staff).
///
/// Why: all-or-nothing `staff` is too coarse for App Store privacy and ops
/// least privilege. Super admin keeps full access; staff only see modules
/// listed on `users/{uid}.adminPrivileges`.
library;

/// Persistable privilege ids (string values match Firestore).
abstract final class AdminPrivilege {
  static const dashboard = 'dashboard';
  static const customers = 'customers';
  static const customerPii = 'customerPii';
  static const deletions = 'deletions';
  static const feedback = 'feedback';
  static const safety = 'safety';
  static const knowledge = 'knowledge';
  static const partners = 'partners';
  static const insights = 'insights';
  static const team = 'team';

  /// Privileges super admin may grant/revoke on staff (not Ops/reinstate/invite).
  static const List<String> assignable = [
    dashboard,
    customers,
    customerPii,
    deletions,
    feedback,
    safety,
    knowledge,
    partners,
    insights,
    team,
  ];

  /// Backward-compatible staff baseline when `adminPrivileges` is unset.
  /// Omits [customerPii] so personal registration stays super-admin by default.
  static const List<String> staffDefaults = [
    dashboard,
    customers,
    deletions,
    feedback,
    safety,
    knowledge,
    partners,
    insights,
    team,
  ];

  static String label(String id) => switch (id) {
        dashboard => 'Dashboard home',
        customers => 'Customers directory',
        customerPii => 'Customer personal details (PII)',
        deletions => 'Account deletions',
        feedback => 'Feedback inbox',
        safety => 'Safety (flags · reports · HITL)',
        knowledge => 'Knowledge',
        partners => 'Partners CRM',
        insights => 'Insights',
        team => 'Team (view)',
        _ => id,
      };

  static String blurb(String id) => switch (id) {
        dashboard => 'Company KPIs and recent activity on Dashboard Home.',
        customers => 'Browse customers and ops-safe profiles.',
        customerPii =>
          'See email, name, phone, address, and IDs on customer profiles.',
        deletions => 'Scheduled account deletion queue.',
        feedback => 'Member feedback inbox.',
        safety => 'Moderation flags, member reports, and HITL queues.',
        knowledge =>
          'Knowledge hub: tutorials, training, Guide, reviews, topics, library.',
        partners => 'Partner pipeline and activation.',
        insights => 'Keywords, journey, and relocation insights.',
        team => 'View Team invites (invite/revoke stay super admin).',
        _ => '',
      };
}

/// Resolve effective privileges for the signed-in Admin session.
List<String> effectiveAdminPrivileges({
  required Iterable<String> roles,
  List<String>? storedPrivileges,
}) {
  final roleSet = roles.map((r) => r.trim()).where((r) => r.isNotEmpty).toSet();
  if (roleSet.contains('superAdmin')) {
    return List<String>.from(AdminPrivilege.assignable);
  }
  if (!roleSet.contains('staff') && roleSet.contains('partner')) {
    return const [AdminPrivilege.partners];
  }
  if (!roleSet.contains('staff')) {
    return const [];
  }
  if (storedPrivileges == null) {
    return List<String>.from(AdminPrivilege.staffDefaults);
  }
  final allowed = AdminPrivilege.assignable.toSet();
  return storedPrivileges
      .map((e) => e.trim())
      .where((e) => allowed.contains(e))
      .toSet()
      .toList()
    ..sort();
}

bool hasAdminPrivilege(
  Iterable<String> privileges,
  String privilege,
) =>
    privileges.map((e) => e.trim()).contains(privilege);

/// Parse Firestore `adminPrivileges` — null means “use staff defaults”.
List<String>? parseStoredAdminPrivileges(dynamic raw) {
  if (raw == null) return null;
  if (raw is! List) return null;
  return raw.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList();
}
