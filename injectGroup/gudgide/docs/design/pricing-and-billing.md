# Pricing and billing — free tier, AI metering, Plus

**Status:** v1 foundation shipped (metering, caps, server-owned plan tier). **iOS Plus IAP** is live (`com.gudgide.gudgide.plus.monthly` + `confirmApplePurchase`). **`plusForAllUntilPayments` is false** — Free is default; Plus requires Apple purchase (or staff grant). Web Paystack/Stripe and Play Billing remain follow-ups — see [Not in this pass](#not-in-this-pass). Setup: [`asc_media/IAP_SETUP.md`](../../asc_media/IAP_SETUP.md).
**Stack:** Flutter + Cloud Firestore + Cloud Functions + Vertex Gemini
**Related:** [legal-and-subscriptions.md](./legal-and-subscriptions.md) · [assisted-applications.md](./assisted-applications.md) · [architecture.md](../architecture.md) · [operations.md](../operations.md)

## Why this exists

Every AI turn costs money. Free use must stay small, and Plus must cover its own AI, store fees and licences. Cost figures below are **estimates to verify** against the Vertex billing export once real traffic exists.

## Unit costs (estimates)

| Item | Estimate | Note |
| --- | --- | --- |
| Normal guide turn | about $0.006 | Retrieval from the ISO corpus, no live search |
| Grounded turn (Google Search) | about $0.04 | About 7× a normal turn — used sparingly |
| Onboarding registrant | about $0.12 | About 20 short turns, no grounding |

## Tiers

| | Free | Plus (placeholder price) |
| --- | --- | --- |
| Price | £0 | £7.99/month · ₦5,000/month (UI) — prepaid passes are the Nigeria default |
| Community Lounge (peer chat) | Unread meta when account-ready; posting is Plus + identity-100 | Yes (identity-100) |
| Journey chat rooms | No | Yes |
| AI guide messages | **10 starter credits, one time, no refills** — then Lounge stays human-only until Plus | **150 per month**, hard cap (no "fair use" band) |
| Live Google Search grounding | No | Up to **10 grounded turns per month**, only on a knowledge-base miss or expired TTL |
| Document checks, notes, reminders | Basic | Included |
| Advisor sessions / company listings | Hidden in v1 | Hidden in v1 |

No family plan at launch.

## How metering works

- State lives in `users/{uid}/usage/ai` (read-only to the member; written only by Functions).
- `functions/lib/aiQuota.js` holds the pure decision (`decideAiQuota`) and the transactional writers (`consumeAiAllowance`, `consumeOnboardingTurn`). Tests: `functions/test/aiQuota.test.js` (`npm test` in `functions/`).
- Credits are consumed **before** retrieval and Vertex, and **refunded** if Vertex fails.
- Plus allowance resets by UTC calendar month. A prepaid pass counts as Plus only until `planExpiresAt`.
- Exhausted callers get a `resource-exhausted` error with a reason code (`starter_exhausted`, `monthly_exhausted`); the app shows "See plans".

### Unauthenticated onboarding

Registration chat runs before sign-in, so it is capped by hashes only (no raw IPs stored):

| Cap | Value |
| --- | --- |
| Message length | 600 characters |
| Turns per session | 30 |
| Turns per IP per day | 300 (generous: mobile carriers share IPs) |

Docs carry `expireAt`; add a Firestore TTL policy on `onboardingThrottle` and `onboardingSessions`. App Check is the next hardening step (deferred).

**Known trade-off:** a capped person cannot finish registration through the AI chat — there is no deterministic fallback. Caps are therefore well above honest use and the UI explains the limit.

## Server-owned entitlement

`planTier` (`free` | `plus`) and optional `planExpiresAt` are **Functions-owned**:

- `firestore.rules` rejects client writes to both on update, and requires a new profile to start `free` (or absent).
- The Flutter client no longer writes `planTier`.
- Staff can still grant or revoke with `node functions/scripts/grantPlan.js <uid> plus [days]` / `... free` (or Admin → Ops tools) for support / corridors without store billing yet.
- **Team exemption:** users with `roles` containing `staff` or `superAdmin` count as Plus everywhere (`planAccessTier`, Flutter `isPlusMember`, firestore.rules) without buying IAP. Accepting a staff invite or `setStaffRoles` also stamps open-ended `planTier: plus` on the user doc.
- Rules tests: `test/firestore_rules/profile_protection.test.js`.

## Payment rails (design only)

| Market | Rail | Why |
| --- | --- | --- |
| Nigeria | Paystack prepaid passes (30/90 days) on web | Foreign-card subscriptions often fail in Nigeria; a pass needs no recurring mandate |
| UK | Stripe subscription (GBP) on web | Lowest fees |
| In-app (iOS) | Apple IAP | Digital subscriptions must use IAP (30%, 15% under the Small Business Programme) |
| In-app (Android) | Google Play Billing | About 15% on subscriptions |

Refunds: web payments follow [legal-and-subscriptions.md](./legal-and-subscriptions.md); store purchases are refunded by the store.

## Cost controls and runbook

- Set a GCP budget alert on the `gudgide` project and agree the kill-switch before launch (for example revoking the Functions service account's Vertex AI User role stops all AI spend immediately).
- Watch Vertex spend against active Plus members monthly; adjust the 150-message cap before the price.
- Update the placeholders above once real cost per member is measured.

## Not in this pass

Tracked as Yuzu tasks: web Paystack/Stripe, Play Billing, App Check. iOS IAP client + receipt confirm are in tree; ASC product + Secret Manager `APPLE_IAP_SHARED_SECRET` (see [`asc_media/IAP_SETUP.md`](../../asc_media/IAP_SETUP.md)) must be live before Sandbox purchases succeed.

Plan shows CCR-style start-now acknowledgement before Upgrade; Privacy Policy + Terms of Use; Restore purchases; Manage subscription opens Apple’s subscription page. **Free stays listed after Plus** with Switch to Free → Apple Manage (cancel is store-owned; Plus remains until period end). Opening Plan refreshes Apple entitlement; `confirmApplePurchase` revokes to Free when Apple reports `subscription_expired`. Prepaid-pass **3-day expiry nudges** use finish-what-you-started copy + renew GIF — see [plus-renewal-nudges.md](./plus-renewal-nudges.md). DMCCA renewal reminders and web rails remain open.

## Hidden until the Apple gate is passed

Advisor features and company/partner listings are hidden behind `FeatureFlags` (`lib/core/feature_flags.dart`) and its server mirror (`functions/lib/featureFlags.js`, env `GUDGIDE_FEATURE_ADVISORS=1` / `GUDGIDE_FEATURE_COMPANY_LISTINGS=1`). Hide, not delete: flipping the flags restores them. Re-enable plan after approval, then consider **B2B** (see [assisted-applications.md](./assisted-applications.md)).
