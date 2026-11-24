# Organization layer (behind FeatureFlags.organization)

**Status:** implemented behind flag — `FeatureFlags.organization = false` (App Store Path A)  
**Yuzu:** `task-1795262773310` + Team Layer A/B slices  
**Server:** `GUDGIDE_FEATURE_ORGANIZATION=1` mirrors the Flutter flag (keep unset/false in review deploys)

## Intent

Separate **company ops** (people, departments, meetings, targets, promotions) from **product Admin** (Safety · Knowledge · Partners · CRM). Dual identity (member + staff) stays.

## Layer A (ships in review build)

| Surface | Behaviour |
| --- | --- |
| Team → Invites | MFA-gated `inviteStaff` / `resendStaffInvite`; branded email; 14-day expiry; pack snapshot |
| Accept | `acceptStaffInvite` stamps employment, dual-writes `staffProfiles`, **auto-applies** suggested privilege pack + `privilege_auto_grant` audit |
| Team → Departments | **Catalog** (Dart `GudGideOrg`) — not a live org chart |
| Team → Privileges / Audit | Packs + named audit filters (Layer A) |

## Layer B (code present; UI only when flag true)

Do **not** flip the flag in production until the employment-law checklist below is owned.

| Collection | Purpose |
| --- | --- |
| `staffProfiles/{uid}` | Employment fields (dual-write with `users.staffDepartmentId` / `staffTeamId`) |
| `departments/{id}` (+ `teams/{teamId}`) | Live catalog seed via `seedOrgCatalog` |
| `orgMeetings/{id}` | Staff rituals (design `org/meetings` → flat collection) |
| `metrics/{id}` | KPI / OKR source of truth |
| `promotionCases/{id}` | Evidence packs — **never** auto-grant privilege packs |

Team modules when flag true: Live Departments roster · People · Meetings · Targets · Promotions · Employment checklist. Still **no seventh Admin bottom tab**.

## Seeded catalog (always — `lib/core/org_departments.dart`)

Used by Invites / Catalog Departments and Staff settings when flag is false:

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

Staff impersonation · bulk PII export without audit · outbound email-from-Admin outside invite + existing queues.

## Employment law checklist (counsel/ops — flip gate)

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
