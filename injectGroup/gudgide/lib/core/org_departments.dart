/// Canonical GudGide company departments and squads (teams).
///
/// Why: Staff invites and employment labels need stable ids before the full
/// Organization hub (`FeatureFlags.organization`) ships. Keep this catalog as
/// the source of truth for Team → Invites / Departments and Staff settings.
library;

/// Squad inside a [OrgDepartment] (e.g. Flags & reports under Trust & Safety).
class OrgTeam {
  const OrgTeam({
    required this.id,
    required this.label,
    required this.blurb,
  });

  final String id;
  final String label;
  final String blurb;
}

/// First-class company department for invites and Staff ID.
class OrgDepartment {
  const OrgDepartment({
    required this.id,
    required this.label,
    required this.owns,
    required this.adminSurface,
    required this.teams,
    this.suggestedPrivilegePackId,
  });

  final String id;
  final String label;

  /// What the department owns (ops summary).
  final String owns;

  /// Primary Admin console surface (Safety, Knowledge, …).
  final String adminSurface;

  final List<OrgTeam> teams;

  /// Optional [AdminPrivilegePacks] id to hint after invite.
  final String? suggestedPrivilegePackId;
}

/// Seeded GudGide org chart — departments + teams.
abstract final class GudGideOrg {
  static const trustSafety = OrgDepartment(
    id: 'trust_safety',
    label: 'Trust & Safety',
    owns: 'Flags, reports, strikes, reinstate policy',
    adminSurface: 'Safety',
    suggestedPrivilegePackId: 'safety',
    teams: [
      OrgTeam(
        id: 'ts_flags',
        label: 'Flags & reports',
        blurb: 'Member reports and moderation flags queue.',
      ),
      OrgTeam(
        id: 'ts_hitl',
        label: 'HITL escalations',
        blurb: 'Human-in-the-loop chat and distress alerts.',
      ),
      OrgTeam(
        id: 'ts_reinstate',
        label: 'Reinstate review',
        blurb: 'Appeals and reinstate with super-admin when needed.',
      ),
    ],
  );

  static const knowledgeCompliance = OrgDepartment(
    id: 'knowledge_compliance',
    label: 'Knowledge / Compliance',
    owns: 'Corpus, ISO TTLs, training completion',
    adminSurface: 'Knowledge',
    suggestedPrivilegePackId: 'knowledge',
    teams: [
      OrgTeam(
        id: 'kc_corpus',
        label: 'Corpus reviews',
        blurb: 'Guide drafts, topic reviews, and library freshness.',
      ),
      OrgTeam(
        id: 'kc_training',
        label: 'Staff training',
        blurb: 'Training sessions and completion gates.',
      ),
      OrgTeam(
        id: 'kc_iso',
        label: 'ISO grounding',
        blurb: 'Source inventory and citation policy.',
      ),
    ],
  );

  static const customerSuccess = OrgDepartment(
    id: 'customer_success',
    label: 'Customer Success',
    owns: 'Feedback, deletions, customer ops',
    adminSurface: 'Dashboard',
    suggestedPrivilegePackId: 'csLite',
    teams: [
      OrgTeam(
        id: 'cs_feedback',
        label: 'Feedback desk',
        blurb: 'In-app feedback and follow-up.',
      ),
      OrgTeam(
        id: 'cs_deletions',
        label: 'Rights & deletions',
        blurb: 'Scheduled deletions and rights desk.',
      ),
      OrgTeam(
        id: 'cs_support',
        label: 'Member support',
        blurb: 'Customer directory and ops-safe profiles.',
      ),
    ],
  );

  static const partnerships = OrgDepartment(
    id: 'partnerships',
    label: 'Partnerships',
    owns: 'Pipeline, activation, partner users',
    adminSurface: 'Partners',
    suggestedPrivilegePackId: 'partners',
    teams: [
      OrgTeam(
        id: 'pt_pipeline',
        label: 'Pipeline',
        blurb: 'Partner CRM stages and outreach.',
      ),
      OrgTeam(
        id: 'pt_activation',
        label: 'Activation',
        blurb: 'Onboarding partner operators.',
      ),
    ],
  );

  static const productInsights = OrgDepartment(
    id: 'product_insights',
    label: 'Product / Insights',
    owns: 'Keyword clusters, Journey gaps',
    adminSurface: 'Insights',
    suggestedPrivilegePackId: 'insights',
    teams: [
      OrgTeam(
        id: 'pi_keywords',
        label: 'Keywords',
        blurb: 'Search and intent clusters.',
      ),
      OrgTeam(
        id: 'pi_journey',
        label: 'Journey gaps',
        blurb: 'Stage friction and relocation signals.',
      ),
    ],
  );

  static const peopleOps = OrgDepartment(
    id: 'people_ops',
    label: 'People / Ops',
    owns: 'Invites, departments, meetings, promotions',
    adminSurface: 'Team',
    suggestedPrivilegePackId: 'onboarding',
    teams: [
      OrgTeam(
        id: 'po_people',
        label: 'People',
        blurb: 'Staff directory and employment labels.',
      ),
      OrgTeam(
        id: 'po_access',
        label: 'Access',
        blurb: 'Invites and privilege packs with super admin.',
      ),
    ],
  );

  static const platform = OrgDepartment(
    id: 'platform',
    label: 'Platform',
    owns: 'Ops tools, bootstrap, hosting',
    adminSurface: 'Ops (super admin)',
    teams: [
      OrgTeam(
        id: 'pl_ops',
        label: 'Ops tools',
        blurb: 'Break-glass, mail smoke, hosting checks.',
      ),
      OrgTeam(
        id: 'pl_bootstrap',
        label: 'Bootstrap',
        blurb: 'Admin claim and platform config.',
      ),
    ],
  );

  static const List<OrgDepartment> departments = [
    trustSafety,
    knowledgeCompliance,
    customerSuccess,
    partnerships,
    productInsights,
    peopleOps,
    platform,
  ];

  static OrgDepartment? departmentById(String? id) {
    final key = (id ?? '').trim();
    if (key.isEmpty) return null;
    for (final d in departments) {
      if (d.id == key) return d;
    }
    return null;
  }

  static OrgTeam? teamById(String? departmentId, String? teamId) {
    final dept = departmentById(departmentId);
    if (dept == null) return null;
    final key = (teamId ?? '').trim();
    if (key.isEmpty) return null;
    for (final t in dept.teams) {
      if (t.id == key) return t;
    }
    return null;
  }

  /// Resolve a display label from id, falling back to [fallback] or the id.
  static String departmentLabel(String? id, {String fallback = ''}) {
    return departmentById(id)?.label ??
        (fallback.trim().isNotEmpty ? fallback.trim() : (id ?? '').trim());
  }

  static String teamLabel(
    String? departmentId,
    String? teamId, {
    String fallback = '',
  }) {
    return teamById(departmentId, teamId)?.label ??
        (fallback.trim().isNotEmpty ? fallback.trim() : (teamId ?? '').trim());
  }
}
