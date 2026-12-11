# Durable process checkpoints

**Status:** Phase 2 implemented (client omit + hydrate gate + rules list backstop + OTP session-only)  
**Related:** [profile-data-policy.md](./profile-data-policy.md) · `AuthService.persistProfile` · `SessionState.guideHydrated`

## Goal

Glitches, slow networks, and crashes must not rewind or erase completed work. Each long-running member process has a durable checkpoint and a resume rule.

## Domain checkpoints

| Process | Durable truth | Transient (session only) | Resume rule |
| --- | --- | --- | --- |
| Registration / access gate | `users/{uid}.onboardingComplete` (write-once-to-true) + `locationGranted` / `legalAgeConfirmed` / `vpnAttestedClear` | Composer step, AI copy | If complete → shell. Else first missing gate, then intake |
| Guide intake (pathway, nationalities, …) | Partial patches on `users/{uid}`; omit unloaded null/`[]` | In-memory arrays before `guideHydrated` | Never merge guide fields until hydrated. Finished accounts never re-run intake from empty arrays |
| Email OTP login | Unchanged `onboardingComplete` | `loginOtpPending` | Hold onboarding UI while pending; do not flip durable complete |
| Chat | Lean writes (`persistIdentityLevelForChat`, message docs) | Local composer draft | Never full `persistProfile` from chat for prefs/identity races |
| Payments / plan | Functions-owned `planTier` / `planExpiresAt` (webhooks, IAP) | Checkout UI state | Server entitlement is source of truth; client displays only |
| Journey | `journeys/{uid}` + task docs | Local scroll / expand | Seed/heal from journey when user guide scalars were wiped |

## Anti-wipe rules

1. **Client:** `guideFieldsForPersist` omits null scalars and empty lists unless an intentional clear opt-in is set.
2. **Client:** `persistProfile` skips the guide merge when `!guideHydrated`.
3. **Client:** `persistProfile` writes `onboardingComplete: true` only when true — never merges `false` over a finished account.
4. **Server:** `firestore.rules` `guideFieldsNotWiped()` rejects emptying a non-empty `nationalities` / `travelPassportNationalities` list.
5. **Heal:** heavy restore mirrors `pathway` / `readinessStage` from `journeys/{uid}` when the user doc is missing them (does not invent nationalities or household).

## Honesty meters

- **Profile readiness (`identityLevel`)** — identity / contact / ID only.
- **Guide intake** — `SessionState.guideIntakeIncomplete` drives a Settings banner when pathway, readiness, nationalities, passports, residence, or household is missing after onboarding.

## Out of scope (later)

- `guideRevision` optimistic concurrency / audit log (only if multi-device races remain)
- Server-owned `identityLevel` (separate security card)
- Idempotent intake `stepId` on Cloud Functions
