/// Granular Admin console privileges (super admin assigns on staff).
///
/// Why: App Store least privilege — default deny until a pack is assigned;
/// contact vs identity PII are separate; temporary grants use expiresAt meta.
library;

/// Persistable privilege ids (string values match Firestore).
abstract final class AdminPrivilege {
  static const dashboard = 'dashboard';
  static const customers = 'customers';
  static const customerContactPii = 'customerContactPii';
  static const customerIdentityPii = 'customerIdentityPii';

  /// Legacy id — migrated to [customerContactPii] + [customerIdentityPii].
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
    customerContactPii,
    customerIdentityPii,
    deletions,
    feedback,
    safety,
    knowledge,
    partners,
    insights,
    team,
  ];

  /// @Deprecated Prefer empty deny; kept for migration / tests naming only.
  static const List<String> staffDefaults = <String>[];

  static String label(String id) => switch (id) {
        dashboard => 'Dashboard home',
        customers => 'Customers directory',
        customerContactPii => 'Customer contact (email · name · phone)',
        customerIdentityPii => 'Customer identity docs · address · photo',
        customerPii => 'Customer PII (legacy)',
        deletions => 'Account deletions & rights desk',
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
        customerContactPii =>
          'See email, legal name, and phone for support / deletion verify.',
        customerIdentityPii =>
          'See address, government IDs, and profile photo (named on-call only).',
        customerPii => 'Legacy combined PII — prefer contact + identity splits.',
        deletions =>
          'Scheduled deletion queue, erase-now, and rights desk fulfilment.',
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

/// Named privilege packs for compact Team → Privileges chips.
class AdminPrivilegePack {
  const AdminPrivilegePack({
    required this.id,
    required this.label,
    required this.privileges,
    this.defaultExpiryDays,
  });

  final String id;
  final String label;
  final List<String> privileges;

  /// When set, applying the pack writes expiresAt this many days out.
  final int? defaultExpiryDays;
}

abstract final class AdminPrivilegePacks {
  static const safetyAgent = AdminPrivilegePack(
    id: 'safety',
    label: 'Safety agent',
    privileges: [AdminPrivilege.dashboard, AdminPrivilege.safety],
  );

  static const knowledge = AdminPrivilegePack(
    id: 'knowledge',
    label: 'Knowledge',
    privileges: [AdminPrivilege.knowledge],
  );

  static const csLite = AdminPrivilegePack(
    id: 'csLite',
    label: 'CS lite',
    privileges: [
      AdminPrivilege.feedback,
      AdminPrivilege.customers,
      AdminPrivilege.deletions,
    ],
  );

  static const partners = AdminPrivilegePack(
    id: 'partners',
    label: 'Partners',
    privileges: [AdminPrivilege.partners],
  );

  static const insights = AdminPrivilegePack(
    id: 'insights',
    label: 'Insights',
    privileges: [AdminPrivilege.insights],
  );

  static const onCallCs = AdminPrivilegePack(
    id: 'onCallCs',
    label: 'On-call CS',
    privileges: [
      AdminPrivilege.dashboard,
      AdminPrivilege.customers,
      AdminPrivilege.customerContactPii,
      AdminPrivilege.deletions,
      AdminPrivilege.feedback,
      AdminPrivilege.safety,
    ],
  );

  /// Narrow bootstrap pack — auto-expires in 7 days.
  static const onboarding = AdminPrivilegePack(
    id: 'onboarding',
    label: 'Onboarding (7d)',
    privileges: [
      AdminPrivilege.dashboard,
      AdminPrivilege.knowledge,
      AdminPrivilege.team,
    ],
    defaultExpiryDays: 7,
  );

  static const List<AdminPrivilegePack> all = [
    safetyAgent,
    knowledge,
    csLite,
    partners,
    insights,
    onCallCs,
    onboarding,
  ];

  static AdminPrivilegePack? byId(String id) {
    for (final p in all) {
      if (p.id == id) return p;
    }
    return null;
  }
}

/// Normalize legacy `customerPii` into contact + identity ids.
List<String> expandLegacyPrivileges(Iterable<String> raw) {
  final out = <String>{};
  for (final e in raw) {
    final id = e.trim();
    if (id.isEmpty) continue;
    if (id == AdminPrivilege.customerPii) {
      out.add(AdminPrivilege.customerContactPii);
      out.add(AdminPrivilege.customerIdentityPii);
      continue;
    }
    out.add(id);
  }
  return out.toList()..sort();
}

/// Drop privileges whose meta expiresAt is in the past.
List<String> applyPrivilegeExpiry({
  required Iterable<String> privileges,
  Map<String, DateTime?>? metaExpiresAt,
  DateTime? now,
}) {
  final clock = now ?? DateTime.now();
  final meta = metaExpiresAt ?? const {};
  final out = <String>[];
  for (final id in privileges) {
    final exp = meta[id];
    if (exp != null && !exp.isAfter(clock)) continue;
    out.add(id);
  }
  return out;
}

/// Resolve effective privileges for the signed-in Admin session.
///
/// Staff with unset or empty `adminPrivileges` get **nothing** (default deny).
List<String> effectiveAdminPrivileges({
  required Iterable<String> roles,
  List<String>? storedPrivileges,
  Map<String, DateTime?>? privilegeMetaExpiresAt,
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
  // Why: App Store default-deny — unset and empty both mean no modules.
  if (storedPrivileges == null || storedPrivileges.isEmpty) {
    return const [];
  }
  final allowed = AdminPrivilege.assignable.toSet();
  final expanded = expandLegacyPrivileges(storedPrivileges);
  final filtered = expanded.where(allowed.contains).toList();
  return applyPrivilegeExpiry(
    privileges: filtered,
    metaExpiresAt: privilegeMetaExpiresAt,
  )..sort();
}

bool hasAdminPrivilege(
  Iterable<String> privileges,
  String privilege,
) =>
    privileges.map((e) => e.trim()).contains(privilege);

/// Parse Firestore `adminPrivileges` — null/empty means default deny.
List<String>? parseStoredAdminPrivileges(dynamic raw) {
  if (raw == null) return null;
  if (raw is! List) return null;
  return raw.map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList();
}

/// Parse `adminPrivilegeMeta` map → privilege id → expiresAt.
Map<String, DateTime?> parsePrivilegeMeta(dynamic raw) {
  if (raw is! Map) return {};
  final out = <String, DateTime?>{};
  for (final e in raw.entries) {
    final key = '${e.key}'.trim();
    if (key.isEmpty) continue;
    final v = e.value;
    if (v is Map) {
      final exp = v['expiresAt'];
      if (exp is DateTime) {
        out[key] = exp;
      } else if (exp != null) {
        // Firestore Timestamp via dynamic — callers with Timestamp use toDate.
        try {
          out[key] = (exp as dynamic).toDate() as DateTime?;
        } catch (_) {
          out[key] = null;
        }
      } else {
        out[key] = null;
      }
    }
  }
  return out;
}
