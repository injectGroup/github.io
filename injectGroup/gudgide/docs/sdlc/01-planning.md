# Phase 1 · Planning and Feasibility

**Phase id:** `sdlc-1-planning`  
**Anchor:** `sdlc-anchor-1-planning`  
**Status intent:** Completed (GO recorded for greenfield Flutter + Firebase `gudgide`)

## Purpose

Confirm gudgide MVP scope, non-goals, timeline, corporate/compliance launch gates, and technical feasibility before requirements freeze.

## Inputs

- Owner brief (Nigeria ↔ UK corridor community + AI guidance)
- Existing Firebase Hosting site `gudgide` / empty app workspace
- Recapture Me Ltd / RECAPTURE LTD entity facts
- Auto Mode host/ship prefs

## Outputs

| Artefact | Board card / doc |
| --- | --- |
| Scope + non-goals + GO | `sdlc-anchor-1-planning` |
| Corporate snapshot (entity, address, SIC, ICO/DPIA) | `gudgide-corporate-snapshot` |
| Firebase + Flutter/web feasibility | `gudgide-feasibility-firebase-flutter` |

## Scope (in)

- Greenfield Flutter iOS / Android / Web on Firebase `gudgide`
- Menus: Chat, Discover, Journey (+ onboarding AI, Profile, Admin)
- RAG grounded on GOV.UK lists/guides + HITL escalation
- Payments: UK corridor (GBP) / Nigeria corridor (NGN)
- Identity levels, VPN lock, NG/UK corridor flags

## Non-goals (planning)

- Full ISO 27001 / 42001 certification programmes
- Live IAA-regulated adviser marketplace (hidden in v1 until the Apple App Store gate)
- Company / partner directory listings in v1 (hidden until the Apple gate)
- Live Meet & Greet venues
- Remittance / cargo / investments cross-sell

## Corporate / compliance gates

| Gate | Detail |
| --- | --- |
| Company (UK reg.) | Recapture Me Ltd · 15110753 · Suit 15 Woodfield Business Centre, Doncaster |
| Company (NG reg.) | RECAPTURE LTD · RC 7734270 · Yaba — separate company serving Nigeria web customers (ownership to confirm with counsel) |
| Current SIC | 70229, 79110, 82190 |
| Planned SIC (revenue-gated) | 85609, 78109 / 78300 |
| Launch gates | ICO registration + DPIA before high-risk PII production |
| Partners | ISO / IAA marked **revenue-gated** — not MVP blockers |

## Timeline sketch

~6-week MVP corridor: connect Firebase → scaffold → auth/identity → onboarding → Chat/Discover/Journey → RAG/HITL → payments → admin → test → Hosting deploy → ops doc.

## Feasibility decision

| Dimension | Finding |
| --- | --- |
| Technical | Flutter multi-platform + Firebase Auth/Firestore/Functions/Hosting is viable; site already exists |
| Financial | MVP uses existing Firebase project; AI cost is metered per member (free starter credits, Plus allowance) — see [pricing-and-billing.md](../design/pricing-and-billing.md); advisor billing waits for the Apple gate |
| Risk | Identity/VPN, moderation, RAG hallucination, compliance (ICO/DPIA) |
| Decision | **GO** |

## Done when

- [x] Scope and non-goals written
- [x] Corporate snapshot on board
- [x] Feasibility + GO recorded on anchor
- [x] Phase plan visible in Yuzu
