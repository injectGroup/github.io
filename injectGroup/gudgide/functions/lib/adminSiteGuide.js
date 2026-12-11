/**
 * Admin console catalog for staff_ops ragChat.
 * Keep ids aligned with lib/core/admin_nav_catalog.dart.
 */

const SECTIONS = [
  {
    id: "admin.dashboard.home",
    tab: "dashboard",
    module: "home",
    title: "Dashboard home",
    privilege: "dashboard",
    why: "Company KPIs and jump tiles into open queues.",
    how: "Open Admin → Dashboard → Home. Pull to refresh KPIs.",
  },
  {
    id: "admin.dashboard.customers",
    tab: "dashboard",
    module: "customers",
    title: "Customers directory",
    privilege: "customers",
    why: "Browse members and ops-safe profiles.",
    how: "Dashboard → Customers. Contact/identity PII need separate grants.",
  },
  {
    id: "admin.dashboard.deletions",
    tab: "dashboard",
    module: "deletions",
    title: "Account deletions",
    privilege: "deletions",
    why: "Scheduled account erasure queue.",
    how: "Dashboard → Deletions.",
  },
  {
    id: "admin.dashboard.feedback",
    tab: "dashboard",
    module: "feedback",
    title: "Feedback inbox",
    privilege: "feedback",
    why: "Member product feedback.",
    how: "Dashboard → Feedback.",
  },
  {
    id: "admin.dashboard.ops",
    tab: "dashboard",
    module: "ops",
    title: "Ops tools",
    privilege: null,
    superAdminOnly: true,
    why: "Super-admin maintenance utilities.",
    how: "Dashboard → Ops (super admin only).",
  },
  {
    id: "admin.notifications",
    tab: "dashboard",
    title: "Admin alerts",
    privilege: null,
    why: "Bell inbox for corpus reviews and ops alerts.",
    how: "Tap the bell on the Admin header.",
  },
  {
    id: "admin.safety.flags",
    tab: "safety",
    module: "flags",
    title: "Moderation flags",
    privilege: "safety",
    why: "Contact leak and solicitation flags.",
    how: "Safety → Flags.",
  },
  {
    id: "admin.safety.reports",
    tab: "safety",
    module: "reports",
    title: "Member reports",
    privilege: "safety",
    why: "Member-filed report cases.",
    how: "Safety → Reports.",
  },
  {
    id: "admin.safety.escalations",
    tab: "safety",
    module: "escalations",
    title: "HITL escalations",
    privilege: "safety",
    why: "Human review from the AI guide.",
    how: "Safety → HITL.",
  },
  {
    id: "admin.safety.rights",
    tab: "safety",
    module: "rights",
    title: "Rights desk",
    privilege: "deletions",
    why: "UK GDPR / NDPA subject-access and related requests.",
    how: "Safety → Rights. Export, legal hold, Art 19, close.",
  },
  {
    id: "admin.safety.reinstate",
    tab: "safety",
    module: "reinstate",
    title: "Reinstate member",
    privilege: null,
    superAdminOnly: true,
    why: "Lift bans after review.",
    how: "Safety → Reinstate (super admin only).",
  },
  {
    id: "admin.knowledge.overview",
    tab: "knowledge",
    module: "overview",
    title: "Knowledge Overview",
    privilege: "knowledge",
    why: "Coverage and reading stats.",
    how: "Knowledge → Overview.",
  },
  {
    id: "admin.knowledge.training",
    tab: "knowledge",
    module: "training",
    title: "Staff training",
    privilege: "knowledge",
    why: "Privilege-based training sessions.",
    how: "Knowledge → Training.",
  },
  {
    id: "admin.knowledge.guide",
    tab: "knowledge",
    module: "guide",
    title: "Staff AI Guide",
    privilege: "knowledge",
    why: "Ask how to run Admin; get deep-link chips.",
    how: "Knowledge → Guide.",
  },
  {
    id: "admin.knowledge.reviews",
    tab: "knowledge",
    module: "reviews",
    title: "Corpus reviews",
    privilege: "knowledge",
    why: "Approve Tier 1 official page changes.",
    how: "Knowledge → Reviews.",
  },
  {
    id: "admin.knowledge.topics",
    tab: "knowledge",
    module: "topics",
    title: "Topic research",
    privilege: "knowledge",
    why: "Staff AI briefs per chat topic.",
    how: "Knowledge → Topics.",
  },
  {
    id: "admin.knowledge.library",
    tab: "knowledge",
    module: "library",
    title: "Knowledge library",
    privilege: "knowledge",
    why: "System tutorials + ISO grounding inventory.",
    how: "Knowledge → Library.",
  },
  {
    id: "admin.knowledge.briefs",
    tab: "knowledge",
    module: "briefs",
    title: "Diaspora Lounge briefs",
    privilege: "knowledge",
    why: "AI watches news/social channels and drafts Lounge briefs; staff approve before publish (App Store gate).",
    how: "Knowledge → Briefs. Review AI drafts, approve (AI schedules next free calendar day — morning or evening), or compose manually.",
  },
  {
    id: "admin.partners.crm",
    tab: "partners",
    module: "crm",
    title: "Partner CRM",
    privilege: "partners",
    why: "Partner pipeline and activation.",
    how: "Partners → CRM.",
  },
  {
    id: "admin.insights.keywords",
    tab: "insights",
    module: "keywords",
    title: "Keyword analytics",
    privilege: "insights",
    why: "Aggregate chat topic demand.",
    how: "Insights → Keywords.",
  },
  {
    id: "admin.insights.journey",
    tab: "insights",
    module: "journey",
    title: "Journey insights",
    privilege: "insights",
    why: "Where members stall on Journey.",
    how: "Insights → Journey.",
  },
  {
    id: "admin.insights.journey_rd",
    tab: "insights",
    module: "journey_rd",
    title: "Journey R&D",
    privilege: "insights",
    why: "JRN-001 phased roadmap and retention risks; metrics after ≥20 Journey members.",
    how: "Insights → Journey R&D. Refresh metrics or update phase/risk follow-ups.",
  },
  {
    id: "admin.insights.relocation",
    tab: "insights",
    module: "relocation",
    title: "Relocation insights",
    privilege: "insights",
    why: "Aggregated relocation profile patterns.",
    how: "Insights → Relocation.",
  },
  {
    id: "admin.insights.ask",
    tab: "insights",
    module: "ask",
    title: "Ask Insights",
    privilege: "insights",
    why: "Grounded analyst over clusters, journey, and safety signals.",
    how: "Insights → Ask.",
  },
  {
    id: "admin.insights.build",
    tab: "insights",
    module: "keywords",
    title: "Build Solution queue",
    privilege: "insights",
    why: "Developer loop: ready_to_build clusters → Yuzu → ship → prove.",
    how: "Insights → Keywords → Build Solution filter.",
  },
  {
    id: "admin.team.invites",
    tab: "team",
    module: "invites",
    title: "Staff invites",
    privilege: "team",
    why: "Invite staff by email.",
    how: "Team → Invites.",
  },
  {
    id: "admin.team.departments",
    tab: "team",
    module: "departments",
    title: "Departments catalog",
    privilege: "team",
    why: "Canonical department and team labels for invites and Staff ID.",
    how: "Team → Departments. Live org chart stays behind the Organization flag.",
  },
  {
    id: "admin.team.privileges",
    tab: "team",
    module: "privileges",
    title: "Team privileges",
    privilege: null,
    superAdminOnly: true,
    why: "Grant or revoke module privileges.",
    how: "Team → Privileges (super admin only).",
  },
  {
    id: "admin.team.audit",
    tab: "team",
    module: "audit",
    title: "Team audit",
    privilege: null,
    superAdminOnly: true,
    why: "Recent staff PII views and privilege changes.",
    how: "Team → Audit (super admin only).",
  },
  {
    id: "admin.team.security",
    tab: "team",
    module: "security",
    title: "Staff Security settings",
    privilege: null,
    why: "Enroll passkey preference and TOTP for Admin sign-in 2FA.",
    how: "Staff profile → Settings → Security. Prefer passkey; TOTP required.",
  },
  {
    id: "admin.team.people",
    tab: "team",
    module: "people",
    title: "People directory",
    privilege: "team",
    requiresOrganization: true,
    why: "Staff roster with department and privilege summary.",
    how: "Team → People (Organization hub).",
  },
  {
    id: "admin.team.meetings",
    tab: "team",
    module: "meetings",
    title: "Staff meetings",
    privilege: "team",
    requiresOrganization: true,
    why: "Company rituals — not member Workspace calendars.",
    how: "Team → Meetings (Organization hub).",
  },
  {
    id: "admin.team.targets",
    tab: "team",
    module: "targets",
    title: "Targets / OKRs",
    privilege: "team",
    requiresOrganization: true,
    why: "Canonical metrics for org KPIs.",
    how: "Team → Targets (Organization hub).",
  },
  {
    id: "admin.team.promotions",
    tab: "team",
    module: "promotions",
    title: "Promotions evidence",
    privilege: null,
    superAdminOnly: true,
    requiresOrganization: true,
    why: "Career evidence packs (never auto-grants privileges).",
    how: "Team → Promotions (Organization hub).",
  },
  {
    id: "admin.team.employment",
    tab: "team",
    module: "employment",
    title: "Employment checklist",
    privilege: null,
    superAdminOnly: true,
    requiresOrganization: true,
    why: "Counsel/ops gate before flipping Organization in production.",
    how: "Team → Employment (Organization hub).",
  },
];

function listAdminActionIds() {
  return SECTIONS.map((s) => s.id);
}

function visibleSections({ organizationEnabled } = {}) {
  const orgOn =
    organizationEnabled ?? require("./featureFlags").ORGANIZATION_ENABLED;
  return SECTIONS.filter((s) => !s.requiresOrganization || orgOn);
}

function getAdminGuide(topic) {
  const t = String(topic || "all").toLowerCase().trim();
  const base = visibleSections();
  const filtered =
    t === "all" || !t
      ? base
      : base.filter(
          (s) =>
            s.tab === t ||
            s.id.includes(t) ||
            String(s.module || "") === t ||
            s.title.toLowerCase().includes(t)
        );
  return {
    topic: t || "all",
    tabs: [
      "dashboard",
      "safety",
      "knowledge",
      "partners",
      "insights",
      "team",
    ],
    sections: filtered.length ? filtered : base,
    appActionIds: base.map((s) => s.id),
  };
}

/**
 * Keep admin.* targets the caller can open (privilege / superAdmin / org flag).
 */
function normalizeAdminAppActions(
  raw,
  {
    privileges = [],
    isSuperAdmin = false,
    organizationEnabled = require("./featureFlags").ORGANIZATION_ENABLED,
  } = {}
) {
  const priv = new Set(
    (Array.isArray(privileges) ? privileges : [])
      .map((p) => String(p).trim())
      .filter(Boolean)
  );
  const allowed = new Set(listAdminActionIds());
  const out = [];
  if (!Array.isArray(raw)) return out;
  for (const item of raw) {
    if (!item || typeof item !== "object") continue;
    const target = String(item.target || "").trim();
    if (!allowed.has(target)) continue;
    const section = SECTIONS.find((s) => s.id === target);
    if (!section) continue;
    if (section.requiresOrganization && !organizationEnabled) continue;
    if (section.superAdminOnly && !isSuperAdmin) continue;
    if (section.privilege && !isSuperAdmin && !priv.has(section.privilege)) {
      continue;
    }
    const label = String(item.label || section.title || target).trim();
    out.push({ target, label });
    if (out.length >= 5) break;
  }
  return out;
}

module.exports = {
  SECTIONS,
  getAdminGuide,
  listAdminActionIds,
  normalizeAdminAppActions,
};
