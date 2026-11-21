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
