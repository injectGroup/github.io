# Account deletion (UK GDPR anonymization)

**Status:** Implemented — soft-delete + scheduled hard anonymization  
**Related:** [architecture.md](../architecture.md) · [operations.md](../operations.md)

## Goal

Honour the UK GDPR **Right to Erasure** without annihilating community chat continuity or anonymized journey/AI metrics. Strategy: **anonymization over annihilation** (practical crypto-shredding of identity + media; retain statistical data).

## User flow

1. **Settings → Delete account** (under Sign out) → full-screen copy + password re-auth.
2. Callable `requestAccountDeletion` sets `users/{uid}.accountStatus = scheduled_for_deletion`, due +30 days, hides mentorship listing, emails cooling-off notice.
3. App signs the user out. Logging in (or restoring a persisted Auth session) during the grace period calls `cancelAccountDeletion`.
4. Daily scheduler `processScheduledAccountDeletions` (04:15 UTC) hard-anonymizes due accounts.

## Erasure map

| Erased / shredded | Retained & anonymized | Retained locked |
| --- | --- | --- |
| Firebase Auth user | Chat message text (PII-scrubbed); author → `Former Member` / `anon_*` | `paymentEvents` (HMRC; email detached) |
| Profile PII on `users/{uid}` (name, email, phones, addresses, ID numbers/URLs, photo) | Journey stage/timeline metrics; vault URLs removed | — |
| Storage `users/{uid}/`, `journeys/{uid}/` | `journeyInsights` / `communityWisdom` with anon `userId` | — |
| `identityVerification`, OTPs, dossier invites/index, workspace notes/calendar | Feedback / escalations / moderation / reputation events with stripped PII snapshots | — |

## Audit

- Firestore `accountDeletionEvents/{id}`: `{ requestId, status, fulfilledAt }` — **no email or name**.
- BigQuery `gudgide_iso.account_deletion_events` — same PII-free fields.

## Out of scope

- CRM/Mailchimp purge (not linked)
- Per-user DEK crypto-shredding
- Rewriting planned-but-unbuilt BigQuery chat archives
- FaceID (email/password re-auth only)
