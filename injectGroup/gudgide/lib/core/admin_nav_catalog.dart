/// Admin console navigation catalog for staff AI Guide deep links.
///
/// Why: Member [AppNavCatalog] excludes Admin on purpose. Staff `ragChat`
/// surface `staff_ops` uses this catalog + Functions `adminSiteGuide.js`.
library;

import 'package:gudgide/core/admin_privileges.dart';
import 'package:gudgide/core/feature_flags.dart';

/// One Admin deep-link target (`admin.<tab>[.<module>]`).
class AdminNavEntry {
  const AdminNavEntry({
    required this.id,
    required this.tab,
    required this.title,
    required this.whyItExists,
    required this.howToUse,
    this.module,
    this.requiredPrivilege,
    this.superAdminOnly = false,
    this.requiresOrganization = false,
  });

  /// Stable id for AI `appActions[].target` (e.g. `admin.safety.flags`).
  final String id;

  /// Console section key (`dashboard`, `safety`, …).
  final String tab;

  final String? module;
  final String title;
  final String whyItExists;
  final String howToUse;

  /// Privilege needed to open (null = any signed-in staff/admin).
  final String? requiredPrivilege;
  final bool superAdminOnly;

  /// Hidden while [FeatureFlags.organization] is false (App Store Path A).
  final bool requiresOrganization;

  String get actionLabel => title;
}

/// Result of resolving an Admin deep link for the current build/roles.
class AdminDeepLinkResolution {
  const AdminDeepLinkResolution({
    required this.link,
    this.notice,
    this.openSecurity = false,
  });

  /// Possibly remapped deep link that is safe to open now.
  final String link;

  /// User-facing reason when the original target was unavailable.
  final String? notice;

  final bool openSecurity;
}

/// Canonical Admin catalog (staff Guide only — never member Help).
abstract final class AdminNavCatalog {
  static const List<AdminNavEntry> all = [
    AdminNavEntry(
      id: 'admin.dashboard.home',
      tab: 'dashboard',
      module: 'home',
      title: 'Dashboard home',
      whyItExists:
          'Every Admin section’s key stats on one board — focus band, bento KPIs, and jumps into open queues.',
      howToUse:
          'Open Admin → Dashboard → Home. Pull to refresh. Tap any tile to open that module.',
      requiredPrivilege: AdminPrivilege.dashboard,
    ),
    AdminNavEntry(
      id: 'admin.dashboard.customers',
      tab: 'dashboard',
      module: 'customers',
      title: 'Customers directory',
      whyItExists: 'Browse members and ops-safe profiles.',
      howToUse:
          'Dashboard → Customers. Contact/identity PII need separate grants.',
      requiredPrivilege: AdminPrivilege.customers,
    ),
    AdminNavEntry(
      id: 'admin.dashboard.deletions',
      tab: 'dashboard',
      module: 'deletions',
      title: 'Account deletions',
      whyItExists: 'Scheduled account erasure queue.',
      howToUse: 'Dashboard → Deletions. Confirm identity before irreversible steps.',
      requiredPrivilege: AdminPrivilege.deletions,
    ),
    AdminNavEntry(
      id: 'admin.dashboard.feedback',
      tab: 'dashboard',
      module: 'feedback',
      title: 'Feedback inbox',
      whyItExists: 'Member product feedback.',
      howToUse: 'Dashboard → Feedback. Close items with a short note.',
      requiredPrivilege: AdminPrivilege.feedback,
    ),
    AdminNavEntry(
      id: 'admin.dashboard.ops',
      tab: 'dashboard',
      module: 'ops',
      title: 'Ops tools',
      whyItExists: 'Super-admin maintenance utilities.',
      howToUse: 'Dashboard → Ops (super admin only).',
      superAdminOnly: true,
    ),
    AdminNavEntry(
      id: 'admin.notifications',
      tab: 'dashboard',
      title: 'Admin alerts',
      whyItExists: 'Bell inbox for corpus reviews and ops alerts.',
      howToUse: 'Tap the bell on the Admin header.',
    ),
    AdminNavEntry(
      id: 'admin.safety.flags',
      tab: 'safety',
      module: 'flags',
      title: 'Moderation flags',
      whyItExists: 'Contact leak and solicitation flags.',
      howToUse: 'Safety → Flags. Review snippet and decide outcome.',
      requiredPrivilege: AdminPrivilege.safety,
    ),
    AdminNavEntry(
      id: 'admin.safety.reports',
      tab: 'safety',
      module: 'reports',
      title: 'Member reports',
      whyItExists: 'Member-filed report cases.',
      howToUse: 'Safety → Reports. Staff override wins over AI first pass.',
      requiredPrivilege: AdminPrivilege.safety,
    ),
    AdminNavEntry(
      id: 'admin.safety.escalations',
      tab: 'safety',
      module: 'escalations',
      title: 'HITL escalations',
      whyItExists: 'Human review from the AI guide.',
      howToUse: 'Safety → HITL. Resolve with official sources.',
      requiredPrivilege: AdminPrivilege.safety,
    ),
    AdminNavEntry(
      id: 'admin.safety.privateAi',
      tab: 'safety',
      module: 'privateAi',
      title: 'Member Private AI',
      whyItExists:
          '1:1 staff↔member Private AI threads after team engagement — '
          'not the staff person’s own Chat Private AI.',
      howToUse:
          'Safety → Private AI. Open a thread to reply; Lounge/Journey '
          'stay for public room answers.',
      requiredPrivilege: AdminPrivilege.safety,
    ),
    AdminNavEntry(
      id: 'admin.safety.rights',
      tab: 'safety',
      module: 'rights',
      title: 'Rights desk',
      whyItExists:
          'UK GDPR / NDPA subject-access and related requests with deadlines.',
      howToUse:
          'Safety → Rights. Fulfil export, set legal hold, Art 19 notes, or close.',
      requiredPrivilege: AdminPrivilege.deletions,
    ),
    AdminNavEntry(
      id: 'admin.safety.reinstate',
      tab: 'safety',
      module: 'reinstate',
      title: 'Reinstate member',
      whyItExists: 'Lift bans after review.',
      howToUse: 'Safety → Reinstate (super admin only).',
      superAdminOnly: true,
    ),
    AdminNavEntry(
      id: 'admin.knowledge.overview',
      tab: 'knowledge',
      module: 'overview',
      title: 'Knowledge Overview',
      whyItExists: 'Coverage and reading stats for staff learning + ISO ops.',
      howToUse: 'Knowledge → Overview.',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    AdminNavEntry(
      id: 'admin.knowledge.training',
      tab: 'knowledge',
      module: 'training',
      title: 'Staff training',
      whyItExists: 'Privilege-based automated training sessions.',
      howToUse: 'Knowledge → Training. Continue and mark complete.',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    AdminNavEntry(
      id: 'admin.knowledge.guide',
      tab: 'knowledge',
      module: 'guide',
      title: 'Staff AI Guide',
      whyItExists: 'Ask how to run Admin; get deep-link chips.',
      howToUse: 'Knowledge → Guide. Ask for a menu or procedure.',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    AdminNavEntry(
      id: 'admin.knowledge.reviews',
      tab: 'knowledge',
      module: 'reviews',
      title: 'Corpus reviews',
      whyItExists: 'Approve Tier 1 official page changes.',
      howToUse: 'Knowledge → Reviews. Approve or leave for now.',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    AdminNavEntry(
      id: 'admin.knowledge.topics',
      tab: 'knowledge',
      module: 'topics',
      title: 'Topic research',
      whyItExists: 'Staff AI briefs per chat topic (not member grounding).',
      howToUse: 'Knowledge → Topics. Refresh overdue tags.',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    AdminNavEntry(
      id: 'admin.knowledge.library',
      tab: 'knowledge',
      module: 'library',
      title: 'Knowledge library',
      whyItExists: 'System tutorials + ISO grounding inventory.',
      howToUse: 'Knowledge → Library. Mark tutorials as read.',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    AdminNavEntry(
      id: 'admin.partners.crm',
      tab: 'partners',
      module: 'crm',
      title: 'Partner CRM',
      whyItExists: 'Partner pipeline and activation.',
      howToUse: 'Partners → CRM.',
      requiredPrivilege: AdminPrivilege.partners,
    ),
    AdminNavEntry(
      id: 'admin.insights.keywords',
      tab: 'insights',
      module: 'keywords',
      title: 'Keyword analytics',
      whyItExists: 'Aggregate chat topic demand.',
      howToUse: 'Insights → Keywords.',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    AdminNavEntry(
      id: 'admin.insights.journey',
      tab: 'insights',
      module: 'journey',
      title: 'Journey insights',
      whyItExists: 'Where members stall or complete Journey stages.',
      howToUse: 'Insights → Journey.',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    AdminNavEntry(
      id: 'admin.insights.journey_rd',
      tab: 'insights',
      module: 'journey_rd',
      title: 'Journey R&D',
      whyItExists:
          'JRN-001 phased roadmap and retention risks; metrics after ≥20 Journey members.',
      howToUse: 'Insights → Journey R&D.',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    AdminNavEntry(
      id: 'admin.insights.relocation',
      tab: 'insights',
      module: 'relocation',
      title: 'Relocation insights',
      whyItExists: 'Aggregated relocation profile patterns.',
      howToUse: 'Insights → Relocation.',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    AdminNavEntry(
      id: 'admin.insights.ask',
      tab: 'insights',
      module: 'ask',
      title: 'Ask Insights',
      whyItExists: 'Grounded analyst over clusters, journey, and safety signals.',
      howToUse: 'Insights → Ask.',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    AdminNavEntry(
      id: 'admin.insights.build',
      tab: 'insights',
      module: 'keywords',
      title: 'Build Solution queue',
      whyItExists:
          'Developer loop: ready_to_build / in_progress clusters → Yuzu → ship.',
      howToUse: 'Insights → Keywords → Build Solution filter.',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    AdminNavEntry(
      id: 'admin.team.invites',
      tab: 'team',
      module: 'invites',
      title: 'Staff invites',
      whyItExists: 'Invite staff by email.',
      howToUse: 'Team → Invites (super admin sends).',
      requiredPrivilege: AdminPrivilege.team,
    ),
    AdminNavEntry(
      id: 'admin.team.departments',
      tab: 'team',
      module: 'departments',
      title: 'Departments catalog',
      whyItExists:
          'Canonical department and team labels for invites and Staff ID.',
      howToUse:
          'Team → Departments. Live org chart stays behind the Organization flag.',
      requiredPrivilege: AdminPrivilege.team,
    ),
    AdminNavEntry(
      id: 'admin.team.privileges',
      tab: 'team',
      module: 'privileges',
      title: 'Team privileges',
      whyItExists: 'Grant or revoke module privileges on staff.',
      howToUse: 'Team → Privileges (super admin only).',
      superAdminOnly: true,
    ),
    AdminNavEntry(
      id: 'admin.team.audit',
      tab: 'team',
      module: 'audit',
      title: 'Team audit',
      whyItExists: 'Recent staff PII views and privilege changes.',
      howToUse: 'Team → Audit (super admin only).',
      superAdminOnly: true,
    ),
    AdminNavEntry(
      id: 'admin.team.security',
      tab: 'team',
      module: 'security',
      title: 'Staff Security settings',
      whyItExists: 'Enroll passkey preference and TOTP for Admin 2FA.',
      howToUse: 'Staff profile → Settings → Security (or Admin gate card).',
    ),
    AdminNavEntry(
      id: 'admin.team.people',
      tab: 'team',
      module: 'people',
      title: 'People directory',
      whyItExists: 'Staff roster with department and privilege summary.',
      howToUse: 'Team → People (Organization hub).',
      requiredPrivilege: AdminPrivilege.team,
      requiresOrganization: true,
    ),
    AdminNavEntry(
      id: 'admin.team.meetings',
      tab: 'team',
      module: 'meetings',
      title: 'Staff meetings',
      whyItExists: 'Company rituals — not member Workspace calendars.',
      howToUse: 'Team → Meetings (Organization hub).',
      requiredPrivilege: AdminPrivilege.team,
      requiresOrganization: true,
    ),
    AdminNavEntry(
      id: 'admin.team.targets',
      tab: 'team',
      module: 'targets',
      title: 'Targets / OKRs',
      whyItExists: 'Canonical metrics for org KPIs.',
      howToUse: 'Team → Targets (Organization hub).',
      requiredPrivilege: AdminPrivilege.team,
      requiresOrganization: true,
    ),
    AdminNavEntry(
      id: 'admin.team.promotions',
      tab: 'team',
      module: 'promotions',
      title: 'Promotions evidence',
      whyItExists: 'Career evidence packs (never auto-grants privileges).',
      howToUse: 'Team → Promotions (Organization hub).',
      superAdminOnly: true,
      requiresOrganization: true,
    ),
    AdminNavEntry(
      id: 'admin.team.employment',
      tab: 'team',
      module: 'employment',
      title: 'Employment checklist',
      whyItExists: 'Counsel/ops gate before flipping Organization in production.',
      howToUse: 'Team → Employment (Organization hub).',
      superAdminOnly: true,
      requiresOrganization: true,
    ),
  ];

  /// Team module ids that only mount when Organization is on.
  static const organizationTeamModules = {
    'people',
    'meetings',
    'targets',
    'promotions',
    'employment',
  };

  static AdminNavEntry? byId(String id) {
    for (final e in all) {
      if (e.id == id) return e;
    }
    return null;
  }

  static List<String> get allIds =>
      all.map((e) => e.id).toList(growable: false);

  /// Whether [privileges] (and optional superAdmin) may open this entry.
  static bool canOpen(
    AdminNavEntry entry, {
    required Iterable<String> privileges,
    required bool isSuperAdmin,
    bool? organizationEnabled,
  }) {
    final orgOn = organizationEnabled ?? FeatureFlags.organization;
    if (entry.requiresOrganization && !orgOn) return false;
    if (entry.superAdminOnly && !isSuperAdmin) return false;
    final need = entry.requiredPrivilege;
    if (need == null) return true;
    if (isSuperAdmin) return true;
    return hasAdminPrivilege(privileges, need);
  }

  /// Entries the Guide / training may offer for this actor + build.
  static List<AdminNavEntry> openableEntries({
    required Iterable<String> privileges,
    required bool isSuperAdmin,
    bool? organizationEnabled,
  }) {
    return all
        .where(
          (e) => canOpen(
            e,
            privileges: privileges,
            isSuperAdmin: isSuperAdmin,
            organizationEnabled: organizationEnabled,
          ),
        )
        .toList(growable: false);
  }

  /// Remap unavailable Team deep links to a finished module + notice.
  static AdminDeepLinkResolution resolveDeepLink(
    String raw, {
    required Iterable<String> privileges,
    required bool isSuperAdmin,
    bool? organizationEnabled,
  }) {
    final link = raw.trim();
    final entry = byId(link);
    if (entry == null) {
      // Unknown admin.* — still request; AdminFocus may parse tab-only links.
      return AdminDeepLinkResolution(link: link);
    }
    if (canOpen(
      entry,
      privileges: privileges,
      isSuperAdmin: isSuperAdmin,
      organizationEnabled: organizationEnabled,
    )) {
      return AdminDeepLinkResolution(
        link: link,
        openSecurity: entry.module == 'security',
      );
    }
    final orgOn = organizationEnabled ?? FeatureFlags.organization;
    if (entry.requiresOrganization && !orgOn) {
      return const AdminDeepLinkResolution(
        link: 'admin.team.departments',
        notice:
            'Organization hub is not enabled in this build. Opening Departments catalog.',
      );
    }
    if (entry.superAdminOnly && !isSuperAdmin) {
      return const AdminDeepLinkResolution(
        link: 'admin.team.invites',
        notice: 'Only the super admin can open that Team module.',
      );
    }
    return const AdminDeepLinkResolution(
      link: 'admin.team.invites',
      notice: 'You do not have access to that Admin module.',
    );
  }
}
