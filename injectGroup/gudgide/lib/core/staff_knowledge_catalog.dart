/// Staff Knowledge Hub tutorials (Admin ops manuals).
///
/// Why: System tutorials + per-module how-tos live outside the member Help
/// catalog and outside ISO `ragCorpus`. Progress is tracked in
/// `staffTraining/{uid}` — see `docs/design/staff-knowledge-hub.md`.
library;

import 'package:gudgide/core/admin_privileges.dart';

/// Browse category for Library + Overview coverage.
enum StaffKnowledgeCategory {
  systemTutorials,
  dashboard,
  safety,
  knowledgeOps,
  partners,
  insights,
  team,
  isoGrounding,
}

extension StaffKnowledgeCategoryX on StaffKnowledgeCategory {
  String get id => switch (this) {
        StaffKnowledgeCategory.systemTutorials => 'system',
        StaffKnowledgeCategory.dashboard => 'dashboard',
        StaffKnowledgeCategory.safety => 'safety',
        StaffKnowledgeCategory.knowledgeOps => 'knowledge',
        StaffKnowledgeCategory.partners => 'partners',
        StaffKnowledgeCategory.insights => 'insights',
        StaffKnowledgeCategory.team => 'team',
        StaffKnowledgeCategory.isoGrounding => 'iso',
      };

  String get label => switch (this) {
        StaffKnowledgeCategory.systemTutorials => 'System tutorials',
        StaffKnowledgeCategory.dashboard => 'Dashboard',
        StaffKnowledgeCategory.safety => 'Safety',
        StaffKnowledgeCategory.knowledgeOps => 'Knowledge ops',
        StaffKnowledgeCategory.partners => 'Partners',
        StaffKnowledgeCategory.insights => 'Insights',
        StaffKnowledgeCategory.team => 'Team',
        StaffKnowledgeCategory.isoGrounding => 'ISO grounding',
      };
}

/// One staff tutorial / reading unit.
class StaffTutorial {
  const StaffTutorial({
    required this.id,
    required this.category,
    required this.title,
    required this.summary,
    required this.body,
    this.adminDeepLink,
    this.requiredPrivilege,
    this.estimatedMinutes = 3,
  });

  final String id;
  final StaffKnowledgeCategory category;
  final String title;
  final String summary;
  final String body;

  /// `admin.<tab>[.<module>]` deep link when the tutorial maps to a console module.
  final String? adminDeepLink;

  /// Privilege required to *open* the linked module (null = any staff).
  final String? requiredPrivilege;
  final int estimatedMinutes;
}

/// Canonical staff tutorial catalog (one entry per Admin module chip + hub intros).
abstract final class StaffKnowledgeCatalog {
  static const List<StaffKnowledgeCategory> categoryOrder = [
    StaffKnowledgeCategory.systemTutorials,
    StaffKnowledgeCategory.dashboard,
    StaffKnowledgeCategory.safety,
    StaffKnowledgeCategory.knowledgeOps,
    StaffKnowledgeCategory.partners,
    StaffKnowledgeCategory.insights,
    StaffKnowledgeCategory.team,
    StaffKnowledgeCategory.isoGrounding,
  ];

  static const List<StaffTutorial> all = [
    // ——— System tutorials ———
    StaffTutorial(
      id: 'sys.console',
      category: StaffKnowledgeCategory.systemTutorials,
      title: 'Admin console overview',
      summary: 'Six bottom sections and how module chips work.',
      body:
          'Admin is a segmented ops console: Dashboard, Safety, Knowledge, '
          'Partners, Insights, and Team. Each section uses module chips so you '
          'focus on one panel at a time. Your photo opens Staff identity (not '
          'the member Profile). The bell opens Admin Alerts. Privileges control '
          'which sections you see — super admins see everything.',
      adminDeepLink: 'admin.dashboard.home',
      estimatedMinutes: 4,
    ),
    StaffTutorial(
      id: 'sys.privileges',
      category: StaffKnowledgeCategory.systemTutorials,
      title: 'Privileges and least access',
      summary: 'How staff module access is assigned.',
      body:
          'Super admins grant privileges on Team → Privileges. Each privilege '
          'unlocks a console area (Safety, Knowledge, Customers, and so on). '
          'Customer personal details need the separate customerPii privilege. '
          'When you receive a new privilege, Training auto-assigns the matching '
          'session so you learn that area before working live queues.',
      adminDeepLink: 'admin.team.privileges',
      requiredPrivilege: AdminPrivilege.team,
      estimatedMinutes: 3,
    ),
    StaffTutorial(
      id: 'sys.guide',
      category: StaffKnowledgeCategory.systemTutorials,
      title: 'Staff AI Guide',
      summary: 'Ask the Guide for directions and deep links across Admin.',
      body:
          'Open the floating Staff Guide from any Admin tab (sparkle control), '
          'or Knowledge → Guide. Ask where to handle flags, reviews, MFA, or '
          'partner CRM. The Guide knows every Admin menu and can offer Open chips '
          'that jump you there. It will not invent customer PII. Member-facing '
          'chat still cannot mention Admin — this Guide is staff-only.',
      adminDeepLink: 'admin.knowledge.guide',
      requiredPrivilege: AdminPrivilege.knowledge,
      estimatedMinutes: 2,
    ),
    StaffTutorial(
      id: 'sys.mfa.why',
      category: StaffKnowledgeCategory.systemTutorials,
      title: 'Why Admin needs 2FA',
      summary: 'Sign-in second factor protects privileged ops and customer PII.',
      body:
          'Staff and super admins must enroll Firebase Auth MFA before using '
          'Admin queues. Privilege edits, reinstate, plan grants, and customer '
          'contact/identity views require a real second factor on the ID token. '
          'There is no soft “Confirm MFA session” button — enroll once in Staff '
          'settings → Security, then sign in with authenticator or passkey each '
          'session when Auth asks.',
      adminDeepLink: 'admin.team.security',
      estimatedMinutes: 3,
    ),
    StaffTutorial(
      id: 'sys.mfa.passkey',
      category: StaffKnowledgeCategory.systemTutorials,
      title: 'Enroll a passkey',
      summary: 'Prefer platform passkey / password manager when available.',
      body:
          'In Staff settings → Security tap Add passkey. On supported browsers '
          'this registers a platform authenticator preference and opens your '
          'password manager for the TOTP secret. Passkeys are preferred UX; the '
          'Auth second factor remains the authenticator (TOTP) until Flutter '
          'Identity Platform passkey MFA ships. Keep a backup authenticator.',
      adminDeepLink: 'admin.team.security',
      estimatedMinutes: 3,
    ),
    StaffTutorial(
      id: 'sys.mfa.totp',
      category: StaffKnowledgeCategory.systemTutorials,
      title: 'Enroll authenticator (TOTP)',
      summary: 'Scan the QR, verify a 6-digit code, stay protected.',
      body:
          'Staff settings → Security → Add authenticator. Scan the QR with '
          'Google Authenticator, 1Password, or Apple Passwords, or use Open in '
          'password manager. Enter the 6-digit code to finish. You need at least '
          'one enrolled factor before Admin unlocks queues.',
      adminDeepLink: 'admin.team.security',
      estimatedMinutes: 3,
    ),
    StaffTutorial(
      id: 'sys.mfa.signin',
      category: StaffKnowledgeCategory.systemTutorials,
      title: 'Sign-in second-factor challenge',
      summary: 'After password, enter the authenticator code in the app dialog.',
      body:
          'When you sign in with email and password, Auth may ask for a second '
          'factor. Enter the latest 6-digit code in the Verify it’s you dialog — '
          'never paste codes into the Staff Guide chat. Cancel leaves you signed '
          'out. Re-auth for password or email changes uses the same challenge.',
      estimatedMinutes: 2,
    ),
    StaffTutorial(
      id: 'sys.mfa.recovery',
      category: StaffKnowledgeCategory.systemTutorials,
      title: 'MFA recovery / break-glass',
      summary:
          'Use backup codes first; Console break-glass only if codes are gone.',
      body:
          'After Add authenticator, save the Copy backup codes (also emailed when '
          'mail works). On Verify it’s you, choose Use a backup code instead — each '
          'code works once. Regenerate anytime under Staff settings → Security '
          '(old unused codes die). If codes and authenticator are both lost, recover '
          'via Firebase Console (project gudgide) with a GCP owner: reset Auth MFA '
          'factors or promote a verified recovery operator, then document the ops '
          'log. Prefer two enrolled super admins. See docs/operations.md.',
      adminDeepLink: 'admin.team.security',
      estimatedMinutes: 3,
    ),

    // ——— Dashboard ———
    StaffTutorial(
      id: 'dash.home',
      category: StaffKnowledgeCategory.dashboard,
      title: 'Dashboard home KPIs',
      summary: 'Company snapshot and queue jump tiles.',
      body:
          'Home shows registrations, open targets, and section summaries. Tap a '
          'tile to jump into Flags, Knowledge reviews, Feedback, or other queues. '
          'Pull to refresh. Staff identity and QR live under the header photo.',
      adminDeepLink: 'admin.dashboard.home',
      requiredPrivilege: AdminPrivilege.dashboard,
    ),
    StaffTutorial(
      id: 'dash.customers',
      category: StaffKnowledgeCategory.dashboard,
      title: 'Customers directory',
      summary: 'Browse member profiles with privacy gates.',
      body:
          'Customers lists members for ops. Without contact/identity PII you see '
          'ops-safe fields only (opaque M-code, plan, corridor). Open a profile '
          'for journey status, relocation gaps, and open queue counts. HITL and '
          'Feedback rows show a ticket briefing and Open customer. Deep links: '
          'admin.dashboard.customers.<uid> or admin.customer.<uid>.',
      adminDeepLink: 'admin.dashboard.customers',
      requiredPrivilege: AdminPrivilege.customers,
    ),
    StaffTutorial(
      id: 'dash.deletions',
      category: StaffKnowledgeCategory.dashboard,
      title: 'Account deletions',
      summary: 'Scheduled deletion queue.',
      body:
          'Deletions lists accounts scheduled for erasure. Call members during the '
          '30-day cooling-off. Erase now runs the same server anonymization without '
          'waiting — type ERASE NOW after identity verify. Legal hold on a rights '
          'case blocks erasure. Never invent a client-side wipe.',
      adminDeepLink: 'admin.dashboard.deletions',
      requiredPrivilege: AdminPrivilege.deletions,
    ),
    StaffTutorial(
      id: 'dash.feedback',
      category: StaffKnowledgeCategory.dashboard,
      title: 'Feedback inbox',
      summary: 'Member product feedback.',
      body:
          'Feedback collects member reports about the product. Triage open items, '
          'close with a short note when done, and escalate Safety issues to the '
          'Safety tab instead of burying them here.',
      adminDeepLink: 'admin.dashboard.feedback',
      requiredPrivilege: AdminPrivilege.feedback,
    ),
    StaffTutorial(
      id: 'dash.ops',
      category: StaffKnowledgeCategory.dashboard,
      title: 'Ops tools (super admin)',
      summary: 'Privileged operational utilities.',
      body:
          'Ops is super-admin only. Use it for privileged maintenance tools. Prefer '
          'documented runbooks in docs/operations.md and never expose secrets in '
          'chat or tickets.',
      adminDeepLink: 'admin.dashboard.ops',
    ),

    // ——— Safety ———
    StaffTutorial(
      id: 'safety.flags',
      category: StaffKnowledgeCategory.safety,
      title: 'Moderation flags',
      summary: 'Contact leak and off-platform solicitation flags.',
      body:
          'Flags open when chat or the AI detects contact-detail leaks or similar '
          'risks. Review the snippet, decide keep/hide/strike per policy, and leave '
          'a short rationale. Prefer least privilege on customer PII.',
      adminDeepLink: 'admin.safety.flags',
      requiredPrivilege: AdminPrivilege.safety,
    ),
    StaffTutorial(
      id: 'safety.reports',
      category: StaffKnowledgeCategory.safety,
      title: 'Member reports',
      summary: 'Reports members raise about other members or content.',
      body:
          'Reports are member-filed cases. Read the AI first-pass suggestion if '
          'present, then decide the outcome yourself — staff override wins. Link '
          'related customers when useful.',
      adminDeepLink: 'admin.safety.reports',
      requiredPrivilege: AdminPrivilege.safety,
    ),
    StaffTutorial(
      id: 'safety.escalations',
      category: StaffKnowledgeCategory.safety,
      title: 'HITL escalations',
      summary: 'Human-in-the-loop queue from the AI guide.',
      body:
          'HITL escalations open when the guide needs a human for personalised '
          'immigration advice, distress, or low confidence. Respond with official '
          'sources and clear next steps; resolve when the member is unblocked.',
      adminDeepLink: 'admin.safety.escalations',
      requiredPrivilege: AdminPrivilege.safety,
    ),
    StaffTutorial(
      id: 'safety.rights',
      category: StaffKnowledgeCategory.safety,
      title: 'Rights desk',
      summary: 'Subject-access and related UK GDPR / NDPA requests.',
      body:
          'Open cases have a one-month due date (extend by two months with notice). '
          'Verify identity, fulfil exports securely, set legal hold when a dispute '
          'is live, record Art 19 recipient notifications or why they are '
          'disproportionate, and never erase while hold is on. Erase-now on the '
          'Deletions queue uses the same anonymization map as the nightly job.',
      adminDeepLink: 'admin.safety.rights',
      requiredPrivilege: AdminPrivilege.deletions,
    ),
    StaffTutorial(
      id: 'safety.reinstate',
      category: StaffKnowledgeCategory.safety,
      title: 'Reinstate member (super admin)',
      summary: 'Lift bans after review.',
      body:
          'Reinstate is super-admin only. Confirm the ban history and reason before '
          'lifting. Document why reinstatement is safe for the community.',
      adminDeepLink: 'admin.safety.reinstate',
    ),

    // ——— Knowledge ops ———
    StaffTutorial(
      id: 'know.overview',
      category: StaffKnowledgeCategory.knowledgeOps,
      title: 'Knowledge Overview stats',
      summary: 'Coverage, reading, and backlog at a glance.',
      body:
          'Overview shows tutorials completed vs missing, reading in progress, ISO '
          'overdue sources, topic research coverage, and pending corpus reviews. '
          'Use the jump chips to open Training, Library, Reviews, or Topics.',
      adminDeepLink: 'admin.knowledge.overview',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    StaffTutorial(
      id: 'know.training',
      category: StaffKnowledgeCategory.knowledgeOps,
      title: 'Automated training sessions',
      summary: 'Privilege-based learning paths.',
      body:
          'Training assigns sessions from your privileges. Open a session, work '
          'through each tutorial, and mark complete. New privileges enqueue the '
          'matching session automatically.',
      adminDeepLink: 'admin.knowledge.training',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    StaffTutorial(
      id: 'know.reviews',
      category: StaffKnowledgeCategory.knowledgeOps,
      title: 'Corpus change reviews',
      summary: 'Approve Tier 1 official page diffs.',
      body:
          'When the daily corpus watcher finds a Tier 1 change, the source waits '
          'here. Compare the official page, Approve to ground chat again, or Leave '
          'for now. Never approve content you have not checked.',
      adminDeepLink: 'admin.knowledge.reviews',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    StaffTutorial(
      id: 'know.topics',
      category: StaffKnowledgeCategory.knowledgeOps,
      title: 'Topic research briefs',
      summary: 'Staff-only chat-topic research (not member grounding).',
      body:
          'Topics track AI research briefs per chat #tag bucket. Refresh overdue '
          'topics. These briefs help staff; they do not ground member ragChat.',
      adminDeepLink: 'admin.knowledge.topics',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    StaffTutorial(
      id: 'know.briefs',
      category: StaffKnowledgeCategory.knowledgeOps,
      title: 'Diaspora Lounge briefs',
      summary: 'AI watches channels; you approve before Lounge publish.',
      body:
          'The AI watches official, news, and social channels and opens draft '
          'Lounge briefs here. Approve (the AI schedules the next free calendar day — '
          'morning 08:00 or evening 18:00 UTC — if you did not set a time) or Dismiss. '
          'The queue stretches one brief per day so Lounges always have a daily opener. '
          'Never approve immigration/policy without an official citation.',
      adminDeepLink: 'admin.knowledge.briefs',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    StaffTutorial(
      id: 'know.library',
      category: StaffKnowledgeCategory.knowledgeOps,
      title: 'Library browse',
      summary: 'System tutorials plus ISO grounding inventory.',
      body:
          'Library lists staff tutorials by category and the ISO sources/rules the '
          'member AI may cite. Mark tutorials as read. Overdue official sources '
          'sort first under ISO grounding.',
      adminDeepLink: 'admin.knowledge.library',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),

    // ——— Partners ———
    StaffTutorial(
      id: 'partners.crm',
      category: StaffKnowledgeCategory.partners,
      title: 'Partner CRM',
      summary: 'Pipeline, notes, and activation.',
      body:
          'Partners CRM tracks partner organisations through the pipeline. Update '
          'status and notes carefully — activation affects Discover listings and '
          'Tier 2 rules. Partners who only have the partners role see this tab alone.',
      adminDeepLink: 'admin.partners.crm',
      requiredPrivilege: AdminPrivilege.partners,
    ),

    // ——— Insights ———
    StaffTutorial(
      id: 'insights.keywords',
      category: StaffKnowledgeCategory.insights,
      title: 'Keyword analytics',
      summary: 'What members ask about in chat.',
      body:
          'Keywords summarise topic demand from community chat. Use it to prioritise '
          'topic research and Journey content — not to identify individual members.',
      adminDeepLink: 'admin.insights.keywords',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    StaffTutorial(
      id: 'insights.journey',
      category: StaffKnowledgeCategory.insights,
      title: 'Journey insights',
      summary: 'Aggregate Journey progress signals.',
      body:
          'Journey insights show where members stall or complete stages. Use trends '
          'to improve curriculum — avoid drilling into personal dossiers unless you '
          'have a legitimate ops reason.',
      adminDeepLink: 'admin.insights.journey',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    StaffTutorial(
      id: 'insights.journey_rd',
      category: StaffKnowledgeCategory.insights,
      title: 'Journey R&D roadmap',
      summary: 'JRN-001 phased research board and gated funnel metrics.',
      body:
          'Journey R&D tracks Phases 0–3 and ordered risks (binge-then-churn, proof '
          'fraud, revision rage, notification loss, read cost). Funnel metrics stay '
          'paused until 20 unique Journey members — same north-star as Build Solution. '
          'Use Refresh metrics after a cohort grows; update phase/risk status as you validate.',
      adminDeepLink: 'admin.insights.journey_rd',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    StaffTutorial(
      id: 'insights.relocation',
      category: StaffKnowledgeCategory.insights,
      title: 'Relocation profiles',
      summary: 'Aggregated relocation profile fields.',
      body:
          'Relocation insights surface corridor and pathway patterns from progressive '
          'profiles. Treat fields as sensitive; follow customer privacy rules.',
      adminDeepLink: 'admin.insights.relocation',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    StaffTutorial(
      id: 'insights.ask',
      category: StaffKnowledgeCategory.insights,
      title: 'Ask Insights',
      summary: 'Grounded analyst over clusters and journey signals.',
      body:
          'Ask Insights cites Firestore tools only. It drafts build-specs and '
          'knowledge reviews but never marks clusters shipped or creates Yuzu '
          'tickets. North-star: 20 unique members in 30 days before Build Solution.',
      adminDeepLink: 'admin.insights.ask',
      requiredPrivilege: AdminPrivilege.insights,
    ),
    StaffTutorial(
      id: 'insights.build',
      category: StaffKnowledgeCategory.insights,
      title: 'Build Solution (developers)',
      summary: 'Turn ready_to_build clusters into shipped features.',
      body:
          'Filter Keywords to the Build Solution queue. Export a cluster spec, '
          'create a Yuzu card, mark the cluster in_progress with the task id, '
          'ship the feature, mark shipped, then watch unique mentions for 30 days.',
      adminDeepLink: 'admin.insights.build',
      requiredPrivilege: AdminPrivilege.insights,
    ),

    // ——— Team ———
    StaffTutorial(
      id: 'team.invites',
      category: StaffKnowledgeCategory.team,
      title: 'Staff invites',
      summary: 'Invite staff by email into a department and team.',
      body:
          'Invites require a department (Trust & Safety, Knowledge, CS, '
          'Partnerships, Insights, People/Ops, or Platform) and an optional team. '
          'The invitee gets an email, then accepts from Settings → Staff / admin. '
          'Employment labels copy onto their Staff ID and the department’s '
          'suggested privilege pack applies automatically on accept.',
      adminDeepLink: 'admin.team.invites',
      requiredPrivilege: AdminPrivilege.team,
    ),
    StaffTutorial(
      id: 'team.departments',
      category: StaffKnowledgeCategory.team,
      title: 'Departments & teams',
      summary: 'Company structure used on invites and Staff ID.',
      body:
          'Team → Departments is the catalog of seven GudGide departments and '
          'their squads (not a live org chart). Use the same labels when '
          'inviting or editing Staff settings. Live roster, meetings, targets, '
          'and promotions stay behind the Organization flag.',
      adminDeepLink: 'admin.team.departments',
      requiredPrivilege: AdminPrivilege.team,
    ),
    StaffTutorial(
      id: 'team.privileges',
      category: StaffKnowledgeCategory.team,
      title: 'Assign privileges',
      summary: 'Grant or revoke module access on staff.',
      body:
          'Privileges is super-admin only for grant/revoke. Pick the least set the '
          'person needs. Accepting an invite auto-applies the suggested pack; '
          'you can still tighten or expand grants here. Granting Safety or '
          'Knowledge also assigns the matching Training session.',
      adminDeepLink: 'admin.team.privileges',
      // Why: deep link is super-only; non-super Open Module remaps with a notice.
      requiredPrivilege: AdminPrivilege.team,
    ),
    StaffTutorial(
      id: 'team.audit',
      category: StaffKnowledgeCategory.team,
      title: 'Team audit',
      summary: 'Review PII views and privilege changes (super admin).',
      body:
          'Team → Audit (super admin) lists recent adminAudit events with actor '
          'and target names when available. Filter by action family. Privilege '
          'grants show before/after when the payload is present.',
      adminDeepLink: 'admin.team.audit',
      requiredPrivilege: AdminPrivilege.team,
    ),

    // ——— ISO grounding (meta — how the inventory works) ———
    StaffTutorial(
      id: 'iso.sources',
      category: StaffKnowledgeCategory.isoGrounding,
      title: 'Official sources (ragCorpus)',
      summary: 'What member chat may cite from the corpus.',
      body:
          'Official sources are ISO-controlled documents in ragCorpus. Chat uses a '
          'source only when it is active and verified. Tier 1 changes wait in Reviews. '
          'The daily watcher renews verification dates; overdue items need attention.',
      adminDeepLink: 'admin.knowledge.library',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
    StaffTutorial(
      id: 'iso.rules',
      category: StaffKnowledgeCategory.isoGrounding,
      title: 'Verified rules',
      summary: 'Partner and corridor rules that ground chat.',
      body:
          'Verified rules supplement the corpus for logistics (Tier 2/3). Inactive '
          'rules are not used by chat. Check partnerId and country when reviewing.',
      adminDeepLink: 'admin.knowledge.library',
      requiredPrivilege: AdminPrivilege.knowledge,
    ),
  ];

  static StaffTutorial? byId(String id) {
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }

  static List<StaffTutorial> forCategory(StaffKnowledgeCategory category) =>
      all.where((t) => t.category == category).toList(growable: false);
}
