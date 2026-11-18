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
| Moderation | Keyword/fraud flag triggers; 3-strike → ban transitions and Trust Score penalty (`test/strike_policy_test.dart`, `functions/test/strikes.test.js`) |
| Journey | Pathway stage machine; milestone unlock rules; britishCitizen pack |
| Payments routing | UK → GBP path; NG → NGN path (pure helpers) |
| VPN risk | Flag / GPS↔IP mismatch locks; clear network passes |
| Onboarding conflicts | UK GPS + NG residence clarification |

## Integration

- Firestore rules: user can read/write own docs; staff can read flags/feedback; unauthenticated denied
- Auth: signed-in vs signed-out surfaces
- Callable Function stubs/mocks for RAG citation shape (no live secret leakage in CI)

## Smoke

- [x] `flutter test` widget suite — AI launch → access gate (incl. VPN) → NG corridor → pathway
- [x] `flutter test` UK GPS + Nigeria residence clarification path
- [x] Hosting production URL https://gudgide.web.app loads after dual-nationality + citizen pack deploy
- [ ] One mobile target (`ios` or `android`) debug smoke — **deferred**: no device/simulator in this session; web + unit evidence stands in until TestFlight/Play internal tracks ship

## UAT checklist (NG vs UK)

| Step | NG | UK | Evidence (2026-11-15) |
| --- | --- | --- | --- |
| Location confirm | NG GPS fixture (Lagos) | UK GPS fixture (London) | Widget tests `FakeLocationGate` NG + UK |
| Pathway + readiness | ✓ Student path + go-back | ✓ British citizen when GB held | Widget + catalog tests |
| Dual nationality / travel passport | ✓ NG+GB multi-select | ✓ Travel passport clarify | Shipped onboarding + tests |
| Strict VPN gate | ✓ Fake clear advances | ✓ Fake VPN locks | `VPN risk detection locks…` widget test |
| Identity prompts | NIN/passport/phone | UK-appropriate docs/phone | Profile registration flow (shipped earlier) |
| Discover hubs | NG mirror | WC1/EC1, B1, M1, EH1, CF10 | Directory seed (prior slice) |
| Payment rail | NGN | GBP | Unit helpers (prior slice) |
| AI citation present | ✓ | ✓ | ragChat Vertex path |
| Personalised advice → HITL | ✓ | ✓ | escalateHitl (prior slice) |
| Feedback form → admin inbox | ✓ | ✓ | submitFeedback (prior slice) |

## Done when

- [x] Critical unit tests exist for moderation/payments/onboarding widgets (as shipped)
- [ ] Rules integration suite documented or automated
- [x] UAT checklist executed for onboarding NG/UK paths (mobile deferred with reason)
- [x] LLM-driven onboarding: policy-gate unit tests (`test/onboarding_actions_test.dart`, `functions/test/onboardingActions.test.js`) and scripted-guide widget tests (`test/support/scripted_rag_client.dart`) cover corrections, read-back, outage + Retry, hallucinated values, under-18, OTP resend / change email
