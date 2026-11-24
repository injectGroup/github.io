/**
 * Server mirror of lib/core/org_departments.dart + AdminPrivilegePacks.
 * Why: invite/accept callables must snapshot pack ids without trusting the client.
 */

const DEPARTMENTS = [
  {
    id: "trust_safety",
    label: "Trust & Safety",
    owns: "Flags, reports, strikes, reinstate policy",
    adminSurface: "Safety",
    suggestedPrivilegePackId: "safety",
    teams: [
      { id: "ts_flags", label: "Flags & reports" },
      { id: "ts_hitl", label: "HITL escalations" },
      { id: "ts_reinstate", label: "Reinstate review" },
    ],
  },
  {
    id: "knowledge_compliance",
    label: "Knowledge / Compliance",
    owns: "Corpus, ISO TTLs, training completion",
    adminSurface: "Knowledge",
    suggestedPrivilegePackId: "knowledge",
    teams: [
      { id: "kc_corpus", label: "Corpus reviews" },
      { id: "kc_training", label: "Staff training" },
      { id: "kc_iso", label: "ISO grounding" },
    ],
  },
  {
    id: "customer_success",
    label: "Customer Success",
    owns: "Feedback, deletions, customer ops",
    adminSurface: "Dashboard",
    suggestedPrivilegePackId: "csLite",
    teams: [
      { id: "cs_feedback", label: "Feedback desk" },
      { id: "cs_deletions", label: "Rights & deletions" },
      { id: "cs_support", label: "Member support" },
    ],
  },
  {
    id: "partnerships",
    label: "Partnerships",
    owns: "Pipeline, activation, partner users",
    adminSurface: "Partners",
    suggestedPrivilegePackId: "partners",
    teams: [
      { id: "pt_pipeline", label: "Pipeline" },
      { id: "pt_activation", label: "Activation" },
    ],
  },
  {
    id: "product_insights",
    label: "Product / Insights",
    owns: "Keyword clusters, Journey gaps",
    adminSurface: "Insights",
    suggestedPrivilegePackId: "insights",
    teams: [
      { id: "pi_keywords", label: "Keywords" },
      { id: "pi_journey", label: "Journey gaps" },
    ],
  },
  {
    id: "people_ops",
    label: "People / Ops",
    owns: "Invites, departments, meetings, promotions",
    adminSurface: "Team",
    suggestedPrivilegePackId: "onboarding",
    teams: [
      { id: "po_people", label: "People" },
      { id: "po_access", label: "Access" },
    ],
  },
  {
    id: "platform",
    label: "Platform",
    owns: "Ops tools, bootstrap, hosting",
    adminSurface: "Ops (super admin)",
    suggestedPrivilegePackId: null,
    teams: [
      { id: "pl_ops", label: "Ops tools" },
      { id: "pl_bootstrap", label: "Bootstrap" },
    ],
  },
];

const PRIVILEGE_PACKS = {
  safety: {
    id: "safety",
    label: "Safety agent",
    privileges: ["dashboard", "safety"],
  },
  knowledge: {
    id: "knowledge",
    label: "Knowledge",
    privileges: ["knowledge"],
  },
  csLite: {
    id: "csLite",
    label: "CS lite",
    privileges: ["feedback", "customers", "deletions"],
  },
  partners: {
    id: "partners",
    label: "Partners",
    privileges: ["partners"],
  },
  insights: {
    id: "insights",
    label: "Insights",
    privileges: ["insights"],
  },
  onCallCs: {
    id: "onCallCs",
    label: "On-call CS",
    privileges: [
      "dashboard",
      "customers",
      "customerContactPii",
      "deletions",
      "feedback",
      "safety",
    ],
  },
  onboarding: {
    id: "onboarding",
    label: "Onboarding (7d)",
    privileges: ["dashboard", "knowledge", "team"],
    defaultExpiryDays: 7,
  },
};

function departmentById(id) {
  const key = String(id || "").trim();
  return DEPARTMENTS.find((d) => d.id === key) || null;
}

function teamById(departmentId, teamId) {
  const dept = departmentById(departmentId);
  if (!dept) return null;
  const key = String(teamId || "").trim();
  if (!key) return null;
  return dept.teams.find((t) => t.id === key) || null;
}

function packById(id) {
  const key = String(id || "").trim();
  return PRIVILEGE_PACKS[key] || null;
}

module.exports = {
  DEPARTMENTS,
  PRIVILEGE_PACKS,
  departmentById,
  teamById,
  packById,
};
