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
      summary: 'Console layout, privileges, and the Staff AI Guide.',
      allStaff: true,
      tutorialIds: ['sys.console', 'sys.privileges', 'sys.guide'],
    ),
    StaffTrainingSessionDef(
      id: 'session.dashboard',
      title: 'Dashboard & customers',
      summary: 'KPIs, customers, deletions, and feedback.',
      requiredPrivilege: AdminPrivilege.dashboard,
      tutorialIds: [
        'dash.home',
        'dash.customers',
        'dash.deletions',
        'dash.feedback',
      ],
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
      summary: 'Invites and privilege assignment.',
      requiredPrivilege: AdminPrivilege.team,
      tutorialIds: ['team.invites', 'team.privileges'],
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
