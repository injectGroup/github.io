# Durable process checkpoints

**Status:** Phase 3 complete (App Store–safe)  
**Related:** [profile-data-policy.md](./profile-data-policy.md) · `AuthService` lean writers · `SessionState.guideHydrated`

## Goal

Glitches, slow networks, and crashes must not rewind or erase completed work. Each long-running member process has a durable checkpoint and a resume rule.

## Phases shipped

| Phase | Status | Delivered |
| --- | --- | --- |
| 1 | Done | Omit unloaded guide null/`[]`; `guideHydrated` gate; finished accounts skip intake resume |
| 2 | Done | Email OTP session-only; `onboardingComplete` write-once-to-true; rules refuse emptying nationality lists; Journey heal for pathway/readiness; Settings guide-incomplete banner |
| 3 | Done (App Store–safe) | Lean writers for access gate, coach tour, Discover saves, honour badges, Chat setup identity sync; design closed with explicit deferrals |

## Domain checkpoints

| Process | Durable truth | Transient (session only) | Writer / resume |
| --- | --- | --- | --- |
| Registration / access gate | `onboardingComplete` (write-once-to-true) + `locationGranted` / `legalAgeConfirmed` / `vpnAttestedClear` | Composer step, AI copy | `persistAccessGateFlags`; incomplete → first missing gate |
| Guide intake | Partial guide patches; omit unloaded empties | Arrays before `guideHydrated` | `persistProfile` only when hydrated / intentional Profile·Settings edits |
| Email OTP login | Unchanged `onboardingComplete` | `loginOtpPending` | AppShell holds onboarding UI; no durable flip |
| Chat setup / Lounge unlock | Server `identityLevel` via `syncIdentityLevel` | Composer draft | `persistIdentityLevelForChat` → callable — never client-write the field |
| Coach tour | `shellTourComplete` | Overlay index | `persistShellTourComplete` |
| Discover saves | `savedListingIds` | Local toggle | `persistSavedListingIds` |
| Journey honour badges | `pinnedBadgeIds` | In-memory shelf | `persistPinnedBadgeIds` |
| Payments / plan | Functions-owned `planTier` / `planExpiresAt` (IAP `confirmApplePurchase`, webhooks) | Checkout UI | Client never writes entitlement; displays server truth |
| Journey curriculum | `journeys/{uid}` + tasks | Scroll / expand | Heal pathway/readiness onto user doc when wiped |

## Anti-wipe rules

1. **Client:** `guideFieldsForPersist` omits null scalars and empty lists unless an intentional clear opt-in is set.
2. **Client:** `persistProfile` skips the guide merge when `!guideHydrated`.
3. **Client:** `persistProfile` writes `onboardingComplete: true` only when true.
4. **Client:** incidental surfaces use lean writers (access gate, tour, listings, badges, chat identity).
5. **Server:** `firestore.rules` `guideFieldsNotWiped()` rejects emptying a non-empty `nationalities` / `travelPassportNationalities` list.
6. **Heal:** heavy restore mirrors `pathway` / `readinessStage` from `journeys/{uid}` when missing (never invents nationalities/household).

## Honesty meters

- **Profile readiness (`identityLevel`)** — identity / contact / ID only.
- **Guide intake** — `SessionState.guideIntakeIncomplete` drives a Settings banner when pathway, readiness, nationalities, passports, residence, or household is missing after onboarding.

## Server-owned identityLevel (shipped)

- Formula: `functions/lib/identityLevel.js` mirrors `UserProfile.computeIdentityLevel`
- Callable: `syncIdentityLevel` (client Chat unlock / after profile persist)
- Also recomputed after AI setup `applyProfileEdit`
- Rules: client create may only seed `0`; updates cannot change `identityLevel`
- Client `persistProfile` / lean chat path no longer write the field directly

## Still deferred (not required for wipe or Lounge forge)

| Item | Why deferred | Tracking |
| --- | --- | --- |
| `guideRevision` + guideAudit | Extra transaction failures / rules budget; YAGNI until multi-device races appear | — |
| Intake `stepId` Cloud Functions | Idempotent registration retries; separate from wipe/forge | — |

## Call-site contract

| Surface | Allowed writer |
| --- | --- |
| Profile / Settings intentional edits | `persistProfile` (hydrated) |
| Onboarding “Start exploring” | `persistProfile` after `completeOnboarding` |
| Access gate mid-flow | `persistAccessGateFlags` |
| Chat setup refresh / Lounge unlock | `persistIdentityLevelForChat` |
| Coach tour Done/Skip | `persistShellTourComplete` |
| Discover save | `persistSavedListingIds` |
| Journey honour badge sync | `persistPinnedBadgeIds` |
| Notification / AI agency toggles | Existing lean prefs writers |
