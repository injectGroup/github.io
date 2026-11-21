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

## Seeded catalog (pre-gate — `lib/core/org_departments.dart`)

Used by Team → Invites / Departments and Staff settings (ids on
`adminInvites` + `users.staffDepartmentId` / `staffTeamId`):

| Department | Teams (examples) |
| --- | --- |
| Trust & Safety | Flags & reports · HITL · Reinstate |
| Knowledge / Compliance | Corpus · Training · ISO |
| Customer Success | Feedback · Deletions · Support |
| Partnerships | Pipeline · Activation |
| Product / Insights | Keywords · Journey gaps |
| People / Ops | People · Access |
| Platform | Ops tools · Bootstrap |

## Explicit never

Staff impersonation · bulk PII export without audit · outbound email-from-Admin outside queues.

## Employment law checklist (deferred — counsel/ops)

When UK staff or workers are hired (not required for App Store Path A):

| Item | Notes |
| --- | --- |
| Right to work (Immigration Act 2014) | Check before start; retain copy + date; repeat before permission ends |
| Written statement of particulars (ERA 1996 s.1) | Day one for employees/workers |
| Worker vs employee vs contractor | Document classification; avoid disguised employment / IR35 risk |
| Working Time / NMW / pension auto-enrolment | If eligible UK workers |
| Equality Act | Reasonable adjustments for staff |
| Staff data retention | Separate from member CRM; RTW 2y after end; payroll 6y HMRC |
| Nigerian staff (RECAPTURE LTD) | Local Labour Act / PENCOM / FIRS + NDPA; UK↔NG transfer mechanism if they access UK member data |

Do not unlock `FeatureFlags.organization` until this checklist and contracts are owned.
