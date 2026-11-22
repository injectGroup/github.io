# Account deletion (UK GDPR anonymization)

**Status:** Implemented — soft-delete + scheduled hard anonymization  
**Related:** [architecture.md](../architecture.md) · [operations.md](../operations.md)

## Goal

Honour the UK GDPR **Right to Erasure** without annihilating community chat continuity or anonymized journey/AI metrics. Strategy: **anonymization over annihilation** (practical crypto-shredding of identity + media; retain statistical data).

## User flow

1. **Settings → Delete account** (under Sign out) → full-screen copy, **exit survey**, follow-up choice, password re-auth.
2. Callable `requestAccountDeletion` validates the survey, sets `users/{uid}.accountStatus = scheduled_for_deletion`, due +30 days, hides mentorship listing, writes `accountDeletionRequests/{id}` and sends two separate emails (see [Follow-up](#follow-up-and-team-reporting)).
3. App signs the user out. Logging in (or restoring a persisted Auth session) during the grace period calls `cancelAccountDeletion`.
4. Daily scheduler `processScheduledAccountDeletions` (04:15 UTC) hard-anonymizes due accounts.

## Follow-up and team reporting

The team calls every member who deletes, to learn why and to help if they can.

| Survey field | Rule |
| --- | --- |
| Reason | One of `DELETION_REASONS` (`functions/lib/deletionSurvey.js`); required in the app, `not_given` if a legacy client omits it |
| Detail | Optional free text, capped at 1000 characters |
| Contact | `phone` (default) or `email`. Phone uses the number on the profile; if none is on file the app asks for one (UK or Nigeria dial code). Choosing email needs no number |
| Legacy clients | No preference sent → treated as `email`, so an erasure request is never blocked |

| Recipient | Email | Notes |
| --- | --- | --- |
| Member only | `buildAccountDeletionCoolingOffEmail` | Says a team member will call (number shown as its last 3 digits) or email. **Not** BCC'd to the team |
| `team@gudgide.com` only | `buildAccountDeletionOpsReportEmail` | Subject `[PRIORITY] Account deletion · …`, high-priority headers, reason, contact action |

Both use the looping panic-office hero (`gudgide-email-panic-office-hero.gif`; its first frame is the still for clients that do not animate).

**Admin dashboard:** `DeletionRequestsPanel` (Admin → Deletions) streams `accountDeletionRequests` where `status == scheduled`, soonest deletion first, with the call/email action, reason and dates. It reads Firestore, so it still shows a request if the report email fails.

| Staff action | Callable | Effect |
| --- | --- | --- |
| Mark contacted | `markDeletionContacted` | Sets `staffContactedAt`; request stays in the queue |
| Dismiss | `dismissDeletionRequest` | Status → `dismissed`; leaves Admin queue; **does not** clear `users.accountStatus` — `processScheduledAccountDeletions` still erases when due |
| Convinced to stay | `cancelDeletionConvincedToStay` | Cancels soft-delete (same as grace login cancel) with `cancelledBy: staff_retention`; only offered after Mark contacted |
| Erase now | `adminEraseAccountNow` | Immediate hard anonymization |

**Retention:** the request doc holds name, email, phone and survey text only while open. Cancel and hard anonymization both remove `email`, `fullLegalName`, `phone` and `reasonDetail`; `reasonCode` and `contactPreference` stay as non-identifying statistics.

## Erasure map

| Erased / shredded | Retained & anonymized | Retained locked |
| --- | --- | --- |
| Firebase Auth user | Chat message text (PII-scrubbed); author → `Former Member` / `anon_*` | `paymentEvents` (HMRC; email detached) |
| Profile PII on `users/{uid}` (name, email, phones, addresses, ID numbers/URLs, photo) | Journey stage/timeline metrics; vault URLs removed | — |
| Storage `users/{uid}/`, `journeys/{uid}/` | `journeyInsights` / `communityWisdom` with anon `userId` | — |
| `identityVerification`, OTPs, dossier invites/index, workspace notes/calendar/documents (+ Storage `users/{uid}/workspaceDocs/`) | Feedback / escalations / moderation / reputation events with stripped PII snapshots | — |
| `publicProfiles/{uid}` (name, photo, reputation card): removed when deletion is scheduled and again at hard anonymization ([public-profile.md](./public-profile.md)) | — | — |

## Banned members

Deleting an account must not clear a ban. For a member whose chat access was removed, keep only the `bans/{id}` record (raw IP, raw email, hashes, rule id, decision date) for the period in [reporting-and-risk.md](./reporting-and-risk.md) section 7 (ban in force plus 12 months, outer limit 6 years). `processScheduledAccountDeletions` must skip that collection when P4 ships. The member is told in Terms section 7 and Customer Protection section 5. Legal basis for the retained record needs DPO and counsel confirmation.

## Audit

- Firestore `accountDeletionEvents/{id}`: `{ requestId, status, fulfilledAt }` — **no email or name**.
- BigQuery `gudgide_iso.account_deletion_events` — same PII-free fields.

## Admin erase-now (skip grace)

Staff with the `deletions` privilege (or superAdmin) may call `adminEraseAccountNow` to run `hardAnonymizeAccount` immediately — same anonymization map, no second wipe. Requires typed confirm + reason + identity checkbox. Open `accountDeletionRequests` are marked `fulfilled` with `fulfilledBy: admin_immediate`. Cancel-on-login cannot reverse a completed erase. Blocked while a linked rights case has `legalHold: true`.

## Rights desk link

Subject-access / other rights: [compliance-perimeter.md](./compliance-perimeter.md) · collections `accountRightsRequests` / `accountRightsEvents`.

## Out of scope

- CRM/Mailchimp purge (not linked)
- Per-user DEK crypto-shredding
- Rewriting planned-but-unbuilt BigQuery chat archives
- FaceID (email/password re-auth only)
- Path B OISC advice features ([assisted-applications.md](./assisted-applications.md))
