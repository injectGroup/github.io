# Admin privileges (super-admin assignable)

**Status:** implemented (App Store gate)  
**Code:** [`lib/core/admin_privileges.dart`](../../lib/core/admin_privileges.dart) · [`lib/features/admin/team_privileges_panel.dart`](../../lib/features/admin/team_privileges_panel.dart) · `functions/lib/adminOps.js` (`setAdminPrivileges`)  
**Tests:** `test/admin_privileges_test.dart`

## Goal

Super admin grants staff access via **named packs** and toggles. **Default deny** — unset or empty `adminPrivileges` means no Admin modules.

## Assignable privileges

| Id | Area |
| --- | --- |
| `dashboard` | Dashboard Home KPIs |
| `customers` | Customers directory (ops-safe) |
| `customerContactPii` | Email, legal name, phone |
| `customerIdentityPii` | Address, ID docs, photo, DOB |
| `deletions` | Account deletion queue |
| `feedback` | Feedback inbox |
| `safety` | Flags · reports · HITL |
| `knowledge` | Knowledge reviews / topics / library |
| `partners` | Partners CRM |
| `insights` | Keywords · journey · relocation |
| `team` | View Team invites |

Legacy `customerPii` expands to both contact + identity when saved.

## Packs

Safety agent · Knowledge · CS lite · Partners · Insights · On-call CS · Onboarding (7-day `expiresAt`)

## Temporary grants

`users/{uid}.adminPrivilegeMeta.{privId}.expiresAt` — hourly schedule strips expired ids.

## Always super-admin only

- Ops (plan grants / email smoke)
- Member reinstate
- Invite / revoke staff
- Editing privileges / roles
- MFA required for those callables

## Persistence

- `adminPrivileges: string[]` + `adminPrivilegeMeta` (Functions-owned)
- Callable: `setAdminPrivileges` `{ userId, privileges, privilegeMeta? }`
- Audit: `adminAudit` action `setAdminPrivileges` with `payload.before` / `payload.after`

## Auto-grant on staff invite accept

When a staff invite includes `suggestedPrivilegePackId` (snapshotted from the department catalog at invite time), `acceptStaffInvite` applies that pack on accept:

- Writes `adminPrivileges` + optional `expiresAt` meta (e.g. Onboarding 7 days)
- Enrols matching Training sessions (same as manual grant)
- Audits `privilege_auto_grant` with pack id

Super admin can still tighten or expand grants on Team → Privileges afterward.
