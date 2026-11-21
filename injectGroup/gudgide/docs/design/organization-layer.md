# Organization layer (after Apple gate)

**Status:** deferred — `FeatureFlags.organization = false`  
**Yuzu:** `gudgide-org-*` after-gate tasks

## Intent

Separate **company ops** (people, departments, meetings, targets, promotions) from **product Admin** (Safety · Knowledge · Partners · CRM). Dual identity (member + staff) stays.

## Do not ship in App Store review build

- Departments UI / org chart
- Meetings calendar (`org/meetings` — reuse Workspace **chrome**, not member calendar data)
- Targets / OKRs (canonical `metrics` collection shared with Dashboard)
- Promotions evidence UI (decouple ladder from privilege packs)
- Seventh Admin bottom-tab destination

## Preferred schema (post-gate)

| Collection | Purpose |
| --- | --- |
| `staffProfiles/{uid}` | Employment fields off `users` |
| `departments/{id}` | Dept + leadUid |
| `org/meetings/{id}` | Staff rituals |
| `metrics/{id}` | KPI source of truth |
| `promotionCases/{id}` | Evidence packs |

Grow **Team** modules first; add a seventh tab only if needed later.

## Explicit never

Staff impersonation · bulk PII export without audit · outbound email-from-Admin outside queues.
