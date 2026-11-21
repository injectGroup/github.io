/// Privilege-keyed automated training sessions for staff.
///
/// Why: New privileges should enrol staff into the matching how-to path without
/// a separate LMS product. Tutorial ids come from [StaffKnowledgeCatalog].
library;

import 'package:gudgide/core/admin_privileges.dart';

class StaffTrainingSessionDef {
  const StaffTrainingSessionDef({
    required this.id,
    required this.title,
    required this.summary,
    required this.tutorialIds,
    this.requiredPrivilege,
    this.allStaff = false,
  });

  final String id;
  final String title;
  final String summary;

  /// Ordered tutorial ids from [StaffKnowledgeCatalog].
  final List<String> tutorialIds;

  /// When set, assign if the staff member has this privilege.
  final String? requiredPrivilege;

  /// Assign to every staff / super admin (system onboarding).
  final bool allStaff;
}

abstract final class StaffTrainingCatalog {
  static const List<StaffTrainingSessionDef> all = [
    StaffTrainingSessionDef(
      id: 'session.system',
      title: 'System onboarding',
      summary:
          'Console layout, privileges, 2FA/passkeys, Guide, and dual-hat conduct.',
      allStaff: true,
      tutorialIds: [
        'sys.console',
        'sys.privileges',
        'sys.guide',
        'sys.mfa.why',
        'sys.mfa.passkey',
        'sys.mfa.totp',
        'sys.mfa.signin',
        'sys.mfa.recovery',
      ],
    ),
    StaffTrainingSessionDef(
      id: 'session.dashboard',
      title: 'Dashboard home',
      summary: 'Company KPIs and queue jumps.',
      requiredPrivilege: AdminPrivilege.dashboard,
      tutorialIds: ['dash.home'],
    ),
    StaffTrainingSessionDef(
      id: 'session.customers',
      title: 'Customers directory',
      summary: 'Ops-safe CRM and opaque member codes.',
      requiredPrivilege: AdminPrivilege.customers,
      tutorialIds: ['dash.customers'],
    ),
    StaffTrainingSessionDef(
      id: 'session.customerContact',
      title: 'Customer contact PII',
      summary: 'Email, name, and phone — audit logged.',
      requiredPrivilege: AdminPrivilege.customerContactPii,
      tutorialIds: ['dash.customers', 'sys.privileges'],
    ),
    StaffTrainingSessionDef(
      id: 'session.customerIdentity',
      title: 'Customer identity PII',
      summary: 'IDs, address, and photo — named on-call only.',
      requiredPrivilege: AdminPrivilege.customerIdentityPii,
      tutorialIds: ['dash.customers', 'sys.privileges'],
    ),
    StaffTrainingSessionDef(
      id: 'session.deletions',
      title: 'Account deletions & rights',
      summary:
          'Verify identity, follow up cooling-off, erase-now, and rights desk SLA.',
      requiredPrivilege: AdminPrivilege.deletions,
      tutorialIds: ['dash.deletions', 'safety.rights'],
    ),
    StaffTrainingSessionDef(
      id: 'session.feedback',
      title: 'Feedback inbox',
      summary: 'Close member feedback with notes.',
      requiredPrivilege: AdminPrivilege.feedback,
      tutorialIds: ['dash.feedback'],
    ),
    StaffTrainingSessionDef(
      id: 'session.safety',
      title: 'Safety queues',
      summary: 'Flags, reports, and HITL escalations.',
      requiredPrivilege: AdminPrivilege.safety,
      tutorialIds: [
        'safety.flags',
        'safety.reports',
        'safety.escalations',
      ],
    ),
    StaffTrainingSessionDef(
      id: 'session.knowledge',
      title: 'Knowledge hub',
      summary: 'Overview, training, reviews, topics, and library.',
      requiredPrivilege: AdminPrivilege.knowledge,
      tutorialIds: [
        'know.overview',
        'know.training',
        'know.reviews',
        'know.topics',
        'know.library',
        'iso.sources',
        'iso.rules',
      ],
    ),
    StaffTrainingSessionDef(
      id: 'session.partners',
      title: 'Partners CRM',
      summary: 'Partner pipeline and activation.',
      requiredPrivilege: AdminPrivilege.partners,
      tutorialIds: ['partners.crm'],
    ),
    StaffTrainingSessionDef(
      id: 'session.insights',
      title: 'Insights',
      summary: 'Keywords, Journey, and relocation patterns.',
      requiredPrivilege: AdminPrivilege.insights,
      tutorialIds: [
        'insights.keywords',
        'insights.journey',
        'insights.relocation',
      ],
    ),
    StaffTrainingSessionDef(
      id: 'session.team',
      title: 'Team access',
      summary: 'Departments, invites, and privilege assignment.',
      requiredPrivilege: AdminPrivilege.team,
      tutorialIds: ['team.invites', 'team.departments', 'team.privileges'],
    ),
  ];

  static StaffTrainingSessionDef? byId(String id) {
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// Sessions that should be assigned for the given privilege set.
  static List<StaffTrainingSessionDef> sessionsForPrivileges({
    required Iterable<String> privileges,
    required bool isSuperAdmin,
  }) {
    final priv = privileges.map((e) => e.trim()).where((e) => e.isNotEmpty).toSet();
    return all.where((s) {
      if (s.allStaff) return true;
      final need = s.requiredPrivilege;
      if (need == null) return false;
      if (isSuperAdmin) return true;
      return priv.contains(need);
    }).toList(growable: false);
  }
}
