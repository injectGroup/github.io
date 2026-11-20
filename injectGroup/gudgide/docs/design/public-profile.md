# Public member profile

**Status:** Implemented — `publicProfiles/{uid}` + `syncPublicProfile` trigger + member card in chat  
**Code:** [`functions/lib/publicProfile.js`](../../functions/lib/publicProfile.js) · [`functions/index.js`](../../functions/index.js) (`syncPublicProfile`) · [`firestore.rules`](../../firestore.rules) (`publicProfiles`) · [`lib/core/public_profile.dart`](../../lib/core/public_profile.dart) · [`lib/services/public_profile_service.dart`](../../lib/services/public_profile_service.dart) · `MemberCardSheet` in [`lib/features/profile/player_card_sheet.dart`](../../lib/features/profile/player_card_sheet.dart)  
**Tests:** `functions/test/publicProfile.test.js`, `test/firestore_rules/public_profiles.test.js`, `test/public_profile_test.dart`, `test/member_card_sheet_test.dart`  
**Companions:** [community-trust-gamification.md](./community-trust-gamification.md) · [profile-data-policy.md](./profile-data-policy.md) · [account-deletion.md](./account-deletion.md) · [moderation-strikes.md](./moderation-strikes.md)

## Problem

Tapping another member's avatar in chat must show *that* member. `users/{uid}` cannot be opened up: it holds legal name, contacts, ID numbers and plan data, and `firestore.rules` makes it owner/staff-only. The card used to fall back to the `authorNametag` copied onto each message, which has two faults: the **client writes it** (a modified client can claim any Trust Score) and it is a **snapshot** from send time.

## Decision

A separate document, **`publicProfiles/{uid}`**, owned by the server.

| Option | Verdict |
| --- | --- |
| Open `users/{uid}` fields to other members via rules | **Reject** — rules cannot hide fields; one new PII field would leak by default |
| Callable that returns a card on demand | **Defer** — adds a cold start per tap and a quota to guard; the trigger gives plain cached reads |
| Client-written public doc | **Reject** — same forgery problem as the nametag |
| Server-written allowlisted projection (trigger) | **Adopt** — a field is public only if someone adds it to the builder |

## What is public

Built by `buildPublicProfile()` in `functions/lib/publicProfile.js`. Fields are listed one by one; the user document is never spread.

| Field | Source | Notes |
| --- | --- | --- |
| `displayName` | `fullLegalName` | Same name chat already shows on every message. Falls back to `Member`, **never the email prefix** |
| `photoUrl` | `profilePhotoUrl` | `http(s)` only; local paths dropped |
| `level`, `tier`, `points` | `reputation` | Functions-owned already |
| `trustScore` | `reputation` | Already lowered by strikes; the strike count itself is **not** published |
| `helpfulCount`, `helpedMembersEstimate`, `hoursSavedEstimate` | `reputation` | Impact tiles |
| `aiAuditedCount`, `aiAccuracyPercent` | `reputation` | Accuracy is capped at 100 and shown as “—” when nothing was audited |
| `pinnedBadgeIds` | `pinnedBadgeIds` | Max 3, de-duplicated; the member chose to pin them |
| `topBadgeId` | first pin, else `reputation.topBadgeId` | |
| `updatedAt` | server | |

**Never public:** email, phone, address, NIN / passport / UK ID data, date of birth, nationalities, journey stage, plan tier, roles, strike count, ban state, account status, mentorship listing (stays hidden with `FeatureFlags.advisors`; publish it with that flag, not before).

## Who sees a card

| State of the member | Public doc | What a viewer sees |
| --- | --- | --- |
| Identity 100, active | Yes | Full card |
| Identity < 100 | No | Message nametag only |
| Banned (3 strikes) | Deleted | Message nametag only |
| Scheduled for deletion (30-day grace) | Deleted at once | Message nametag only |
| Anonymized | Deleted (trigger **and** explicit delete in `hardAnonymizeAccount`) | Messages already show `Former Member` |
| Cancels deletion | Re-created by the trigger | Full card |

## What a viewer can do on another member's card

Designed as a product / trust-and-safety / privacy checklist. Only the rows marked **Built** ship now.

| Action | Status | Notes |
| --- | --- | --- |
| Read tier, level, Trust Score, tier progress | **Built** | Lets members weigh advice |
| Read impact (helped, hours saved, AI accuracy) | **Built** | |
| See pinned badges | **Built** | Read-only chips; no pin controls |
| **Reply** (`@name` + threaded reply) | **Built** | Reuses `_startReply`; hidden when the room is read-only |
| **Report** the message / member | **Built** | Reuses `MemberReportSheet`; the same sheet carries **Block** |
| Block without a message | Not built | Block today needs a message context; revisit if members ask |
| Direct message | **Reject for now** | No DM product, and it raises T&S and Apple 1.2 scope |
| Follow / endorse / rate a member | **Reject** | Peer reactions on messages already feed reputation; a second path invites gaming |
| Show contact details or location | **Reject** | Off-platform contact is a safeguarding risk for this audience |
| Edit anything | **Reject** | Pins, tier unlocks and listings stay on the owner's own card |

## Access rules

```
match /publicProfiles/{profileId} {
  allow get: if signedIn() && (uid() == profileId || isStaff()
                               || userDoc().get('identityLevel', 0) == 100);
  allow list, write: if false;
}
```

- **Identity 100 to read** — the same bar as chat rooms, so a fresh sign-up cannot read cards.
- **`get` only** — a `list` would let any verified member enumerate every member. A card is reachable only from a message's `authorId`.
- **No client write, including the owner** — the owner edits `users/{uid}` and the trigger republishes.

## How it stays fresh

`syncPublicProfile` runs on every `users/{uid}` write and calls `planPublicProfileSync(before, after)`:

- projection unchanged → **skip** (most profile saves, such as an address edit, cost no write);
- member no longer eligible → **delete**;
- otherwise → **set**.

Reputation (reactions, AI audits), strikes, pins, photo and name edits, bans and deletion all flow through `users/{uid}`, so one trigger covers them. A failed write logs `public_profile_sync_failed` (uid, action, error — no PII) and heals on the next user write or the backfill.

The client keeps a 5-minute cache (`PublicProfileService`). A failed read or a missing card is not an error: the card shows the message nametag, never the viewer's data.

## Rollout

1. Deploy rules and functions: `firebase deploy --only firestore:rules,functions:syncPublicProfile,functions:processScheduledAccountDeletions --project gudgide`.
2. Backfill existing members once: `cd functions && node scripts/backfillPublicProfiles.js` (dry run), then `--write`.
3. Ship the app. Older app builds keep the nametag-only card; nothing breaks.

Order matters: ship the app only after the backfill, otherwise cards show the nametag fallback until each member's next profile write.

## Open decisions

- **Display name.** The card uses the full legal name because chat already shows it on every message. If product wants “first name + last initial”, change `displayName` here and in `nametagFromSession` together so the two never disagree.
- **Chat bubbles still trust the client nametag.** Trust Score and level on each bubble are written by the sender's client and can be forged. The card is now authoritative; moving bubbles to the public profile (or stamping the nametag in a Function) is a follow-up.
- **Journey stage / corridor on the card** would help (“Stage 4, UK corridor”) but needs a consent decision first; not published.
- **Mentorship listing** joins the projection when `FeatureFlags.advisors` ships.
