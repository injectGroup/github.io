# Admin Customers CRM (role-scoped privacy)

**Status:** implemented (App Store gate — server path)  
**Code:** [`lib/core/customer_privacy.dart`](../../lib/core/customer_privacy.dart) · [`lib/services/customer_directory_service.dart`](../../lib/services/customer_directory_service.dart) · `functions/lib/customerSafe.js`  
**Tests:** `test/customer_privacy_test.dart` · `test/admin_privileges_test.dart`

## Goal

Staff browse customers via **Functions callables** (`listCustomersSafe`, `getCustomerSafe`). Clients do **not** read raw `users/{uid}` for staff. Contact and identity PII are separate privileges and are **audit-logged**.

## Role matrix

| Surface | Ops (`customers`) | Contact PII | Identity PII | Super admin |
| --- | --- | --- | --- | --- |
| Opaque `M-XXXX`, plan, corridor, journey/safety counts | Yes | Yes | Yes | Yes |
| Email, name, phone | No | Yes | — | Yes |
| Address, IDs, photo | No | No | Yes | Yes |
| Email search | No | When contact returned | — | Yes |

## Rules

`users/{uid}` client read: owner or **superAdmin** only. Staff CRM = callables only.

## Audit

`adminAudit` rows: `viewCustomerContactPii` / `viewCustomerIdentityPii` / `piiViewRateAnomaly` (>20/hour).

## Self / colleague block

`getCustomerSafe` and Safety actions deny `targetUid == actor` and deny staff→staff unless super admin.

## Entry points

- Dashboard → **Customers**
- Registrations KPI · Safety labels
- Deep links: `admin.dashboard.customers`, `admin.customer.<uid>`
- Safety → HITL escalations · Feedback inbox → **Open customer** (passes audit `reason`)

## Ticket user snapshots (HITL + feedback)

`writeEscalation` and `submitFeedback` denormalise a `user` map via `buildTicketUserSnapshot` (`functions/lib/customerSafe.js`):

| Layer | Fields |
| --- | --- |
| Ops-safe | `opaqueCode`, `planTier`, `corridor`, `pathway`, `readinessStage`, `identityLevel`, `banned`, `banStrikes`, `accountStatus` |
| Contact (stored; UI filters) | `fullLegalName`, `email`, `phone` / `phoneUk` / `phoneNg` |

Staff without `customerContactPii` / superAdmin see **ops-safe briefing only** on ticket rows (`CustomerTicketSummary`). Contact remains on the doc for ops email and privileged viewers.

## Customer dossier extras (`getCustomerSafe`)

Beyond ops row + gated PII:

- `journey` active stage / pathway / readiness (+ stage/badge counts)
- `relocationProfile` summary (Journey companion gap keys)
- open `moderationFlags` / `escalations` / `feedback` counts
- `workspace` streak / fallingBehind
- `reputationPoints`
- **`menus`** — five shell-tab rollups for the dossier scorecards:

| Menu | Headline signals |
| --- | --- |
| `chat` | Open flags / escalations, reputation points · trust · level · helpful / AI verified |
| `discover` | Saved listing count, Near Me anchor present |
| `journey` | Stages completed, active stage, pathway, readiness, tasks, badges, relocation gap count |
| `workspace` | Streak, falling behind, notes / documents / goals counts |
| `profile` | Identity %, plan, corridor, verification, bans, open feedback, anonymised “on file” booleans |

Flutter: dossier uses a **2-column Admin KPI grid** (Staff/Home language) for the five menus, with up to three horizontal mini sub-stats inside each tile. Tap opens a **full screen** (`CustomerMenuDetailScreen`) with a horizontal summary strip then 2-column section grids — not a popup and not a vertical list of menu rows. Contact/ID **values** only when `canViewContact` / `canViewIdentity`; otherwise phone/address/ID show as Yes/No on file.
