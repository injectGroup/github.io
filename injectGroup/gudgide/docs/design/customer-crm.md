# Admin Customers CRM (role-scoped privacy)

**Status:** implemented  
**Code:** [`lib/core/customer_privacy.dart`](../../lib/core/customer_privacy.dart) · [`lib/features/admin/customers_directory_panel.dart`](../../lib/features/admin/customers_directory_panel.dart) · [`lib/features/admin/customer_profile_screen.dart`](../../lib/features/admin/customer_profile_screen.dart) · [`lib/services/customer_directory_service.dart`](../../lib/services/customer_directory_service.dart)  
**Tests:** `test/customer_privacy_test.dart`

## Goal

Staff can browse customers and open per-member service stats from Dashboard registrations and safety queues. **Super admin** sees full personal registration detail. **Staff** see ops-safe fields only so App Store review and privacy expectations hold.

## Visual layout

Company stats and the pushed customer profile use a **bento KPI grid** (large numbers, soft icon badges, identity progress bar/ring) aligned with Admin Dashboard KPI chrome — not flat key-value chips. Personal registration remains a gated `AppSectionCard`.

## Role matrix

| Surface | Super admin | Staff |
| --- | --- | --- |
| Legal name, email, photo | Yes | No (opaque `M-XXXX` code) |
| Phone, address, NIN, passport, UK ID | Yes | No |
| Plan, corridor, pathway, identity %, verified bool | Yes | Yes |
| Journey / workspace / safety counts | Yes | Yes |
| Email search | Yes | Disabled |

## Entry points

- Dashboard → **Customers** module
- Registrations KPI · Recent registrations rows
- Across the console → Customers
- `AdminMemberLabel` taps (flags / HITL)
- Deep links: `admin.dashboard.customers`, `admin.dashboard.customers.<uid>`, `admin.customer.<uid>`

## App Store note

The staff console deliberately omits personal registration fields. Employment identity stays on **Staff profile**; member CRM is a separate pushed customer profile. Server-side field stripping for staff reads of `users/{uid}` remains a hardening follow-up (UI gate ships first).
