# Staff Knowledge Hub + AI Guide

**Status:** shipped  
**Admin tab:** Knowledge  
**Yuzu:** `task-1795260826094`

## Goal

Give staff a categorised Knowledge hub with coverage/reading stats, privilege-based training, and a staff-only AI Guide that can deep-link every Admin menu — without putting Admin into member Help or member `ragChat`.

## Modules

| Module | Purpose |
| --- | --- |
| Overview | KPIs: tutorials completed / reading / missing; ISO overdue; topic coverage; jumps |
| Training | Sessions assigned from privileges; mark tutorials complete |
| Guide | `ragChat` surface `staff_ops` |
| Reviews | Tier 1 corpus HITL (existing) |
| Topics | Topic research briefs (existing) |
| Library | System tutorials → module manuals → ISO sources/rules |

Default module: **overview**.

## Catalogs

| Layer | Path |
| --- | --- |
| Tutorials | `lib/core/staff_knowledge_catalog.dart` |
| Training sessions | `lib/features/admin/staff_training_catalog.dart` |
| Admin nav (Dart) | `lib/core/admin_nav_catalog.dart` |
| Admin nav (Functions) | `functions/lib/adminSiteGuide.js` |

Keep Dart and JS Admin nav ids aligned when adding modules.

## Progress schema

Firestore `staffTraining/{uid}`:

```text
uid
updatedAt
libraryProgress: { [tutorialId]: { openedAt, completedAt } }
sessions: {
  [sessionId]: {
    status: assigned | in_progress | completed
    assignedAt, completedAt
    tutorialProgress: { [tutorialId]: { openedAt, completedAt } }
  }
}
```

Rules: staff read/write own doc; super admin may read all. Functions also assign sessions when privileges change (`adminOps.setAdminPrivileges`).

## Staff AI contract (`staff_ops`)

- Auth: `requireStaffUid`
- Quotas: does **not** consume member AI credits
- Tools: `get_admin_guide`, `retrieve_sources`, `lookup_directory`, escalation/moderation
- `appActions`: `admin.*` ids via `normalizeAdminAppActions`, filtered by caller privileges (super admin sees all)
- Member surfaces still use `siteGuide.normalizeAppActions` (Admin excluded)

## Shell

Use `AppSectionIntro` + `AppSectionCard` per `docs/design/shell-section-cards.md`.

Layout language matches Admin Dashboard Home: `KnowledgeFocusCard` (Today’s Focus + progress), bento `KnowledgeKpiTile` wrap, status filter pills, summary count cards, and task-style `KnowledgeItemCard` rows — shared in `lib/features/admin/knowledge_hub_chrome.dart` (GudGide cream/gold, not a separate purple theme).

## Out of scope

- Member Help / member `ragChat` Admin entries
- CommunityWisdom / knowledgeVersions browsers
- Tools that dump customer PII into the model
