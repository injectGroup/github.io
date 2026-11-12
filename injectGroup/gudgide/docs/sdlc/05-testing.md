# Phase 5 · Testing

**Phase id:** `sdlc-5-testing`  
**Anchor:** `sdlc-anchor-5-testing`

## Purpose

Prove MVP quality with unit tests, Auth/Firestore rules integration checks, web + one mobile smoke, and a UAT checklist covering NG vs UK onboarding paths.

## Board cards

| Card id | Focus |
| --- | --- |
| `gudgide-test-unit-gates` | Identity gates, moderation keyword rules, journey state machine |
| `gudgide-test-integration-rules` | Auth + Firestore security rules integration |
| `gudgide-test-smoke-uat` | Web smoke + one mobile smoke; NG vs UK UAT checklist |

## Unit coverage targets

| Area | Assertions |
| --- | --- |
| Identity gates | Level thresholds for chat join; profile completeness |
| Moderation | Keyword/fraud flag triggers; strike → ban transitions |
| Journey | Pathway stage machine; milestone unlock rules |
| Payments routing | UK → Stripe path; NG → Paystack path (pure helpers) |

## Integration

- Firestore rules: user can read/write own docs; staff can read flags/feedback; unauthenticated denied
- Auth: signed-in vs signed-out surfaces
- Callable Function stubs/mocks for RAG citation shape (no live secret leakage in CI)

## Smoke

- [ ] `flutter run -d chrome` — onboarding → tabs
- [ ] One mobile target (`ios` or `android`) debug smoke
- [ ] Hosting production URL loads after deploy

## UAT checklist (NG vs UK)

| Step | NG | UK |
| --- | --- | --- |
| Location confirm | NG | UK |
| Pathway + readiness | ✓ | ✓ |
| Identity prompts | NIN/passport/phone | UK-appropriate docs/phone |
| Discover hubs | NG mirror | WC1/EC1, B1, M1, EH1, CF10 |
| Payment rail | Paystack | Stripe |
| AI citation present | ✓ | ✓ |
| Personalised advice → HITL | ✓ | ✓ |
| Feedback form → admin inbox | ✓ | ✓ |

## Done when

- [x] Critical unit tests exist for moderation/payments/onboarding widgets (as shipped)
- [ ] Rules integration suite documented or automated
- [ ] UAT checklist executed or explicitly deferred with owner note
