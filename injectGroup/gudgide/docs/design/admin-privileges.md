# Admin privileges (super-admin assignable)

**Status:** implemented  
**Code:** [`lib/core/admin_privileges.dart`](../../lib/core/admin_privileges.dart) · [`lib/features/admin/team_privileges_panel.dart`](../../lib/features/admin/team_privileges_panel.dart) · `functions/lib/adminOps.js` (`setAdminPrivileges`)  
**Tests:** `test/admin_privileges_test.dart`

## Goal

Super admin can grant or revoke staff access to key Admin modules instead of all-or-nothing `staff` access.

## Assignable privileges

| Id | Area |
| --- | --- |
| `dashboard` | Dashboard Home KPIs |
| `customers` | Customers directory (ops-safe) |
| `customerPii` | Customer personal registration fields |
| `deletions` | Account deletion queue |
| `feedback` | Feedback inbox |
| `safety` | Flags · reports · HITL |
| `knowledge` | Knowledge reviews / topics / library |
| `partners` | Partners CRM |
| `insights` | Keywords · journey · relocation |
| `team` | View Team invites |

## Always super-admin only (not assignable)

- Ops (plan grants / email smoke)
- Member reinstate
- Invite / revoke staff
- Editing privileges themselves

## Defaults

When `users/{uid}.adminPrivileges` is **unset**, staff get `staffDefaults` (full console except `customerPii`). Once super admin saves a list, that list is authoritative (may be empty).

## Persistence

- Field: `users/{uid}.adminPrivileges: string[]` (Functions-owned; blocked in client rules)
- Callable: `setAdminPrivileges` `{ userId, privileges }`
