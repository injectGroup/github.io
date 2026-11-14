# Phase 3 · System Design

**Phase id:** `sdlc-3-design`  
**Anchor:** `sdlc-anchor-3-design`  
**Canonical design doc:** [../architecture.md](../architecture.md)

## Purpose

Produce HLD/LLD, information architecture, Firestore schema, RBAC/security sketch, RAG+HITL contract, and dual-client notes so implementation slices do not invent structure.

## Inputs

- SRS Must list (phase 2)
- Firebase project `gudgide`
- UI anti-slop rules (brand, grid, motion)

## Board cards (design deliverables)

| Card id | Deliverable |
| --- | --- |
| `gudgide-design-app-shell-ia` | Onboarding → tab IA (Chat / Discover / Journey / Profile) |
| `gudgide-design-bot-ux` | Square/circle bots; blink/look-at-typing; reduced motion |
| `gudgide-design-data-model` | Firestore collections & fields |
| `gudgide-design-security-rbac` | user / staff / partner / superAdmin rules sketch |
| `gudgide-design-rag-hitl` | Citation contract + escalation triggers |
| `gudgide-design-dual-client` | Same Flutter UI; Hosting for web |
| Keyword analytics (post-MVP design) | [keyword-analytics.md](../design/keyword-analytics.md) — taxonomy, 20-unique-user Build Solution engine, admin UI |

## HLD summary

```
Flutter (iOS / Android / Web)
  → Firebase Auth / Firestore / Storage
  → Callable Functions (ragChat, escalateHitl, moderateMessage)
Firebase Hosting ← Flutter web build (gudgide.web.app)
Payments: UK (GBP) · Nigeria (NGN)
```

## Information architecture

1. Onboarding AI chat → location → pathway → readiness → Journey
2. Tab shell: **Chat** · **Discover** · **Journey** · **Profile**
3. Admin surfaces for staff / partner / superAdmin
4. Feedback entry points on every primary menu

## Data model (collections)

`users`, `identityVerification`, `chatRooms` (+ `messages`), `moderationFlags`, `directoryListings`, `journeys`, `feedback`, `escalations`, `adminInvites` — see architecture.md for fields.

## RAG + HITL (contract)

1. Single **Vertex Gemini** agent (`ragChat`); General/Agency are personas, not separate models
2. Keyword companion router is a **hint** for the LLM (mirrored in Functions)
3. Retrieve only from indexed `ragCorpus` (GOV.UK / UKVI / NHS / credit) with **90-day freshness SLA**
4. Every reply includes clickable citations + checklist steps
5. Onboarding: stage machine authoritative; LLM reply + field extract only (no password/OTP to model)
6. **Freeze + escalate** on tailored legal advice, prior refusal, distress, or low confidence → `escalations`
7. Discover reads seeded `directoryListings` (5 UK hubs + NG)

## Security sketch

- VPN detected → lock until disabled
- Ban: 2 warnings then block uid + linked IP/geo/device fields
- Community chat requires `identityLevel == 100`
- ICO + DPIA before production high-risk PII

## Done when

- [x] Architecture doc published
- [x] Design deliverable cards on board
- [x] Implementation can start without guessing schema/IA
