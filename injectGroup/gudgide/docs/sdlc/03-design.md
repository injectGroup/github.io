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
| Chat data tiers (cost-aware) | [chat-data-tiers.md](../design/chat-data-tiers.md) — Firestore 30d + BigQuery + communityWisdom |
| AI verification cache | [ai-verification-cache.md](../design/ai-verification-cache.md) — two-speed gate, volatility TTL, watcher |
| Community trust gamification | [community-trust-gamification.md](../design/community-trust-gamification.md) — dual-axis badges, peer+AI trust, Player Card, tier unlocks |
| Gudgide Gamification Standard (GDS-001) | [gudgide-gamification-standard.md](../design/gudgide-gamification-standard.md) — governing policy: three meters, guardrails, as-built vs remaining |
| Legal documents and subscriptions | [legal-and-subscriptions.md](../design/legal-and-subscriptions.md) — Terms, Customer Protection, Privacy Policy, 14-day refund decision, billing requirements |
| Shell section cards | [shell-section-cards.md](../design/shell-section-cards.md) — Profile / Journey / Discover titled `AppSectionCard` chrome (anti-flat-stream) |

## HLD summary

```
Flutter (iOS / Android / Web) — cache-first chat
  → Firebase Auth / Firestore (30d messages) / Storage
  → Callable Functions (ragChat two-speed gate, escalateHitl, moderateMessage)
  → BigQuery stream + GCS archive (lifetime)
Firebase Hosting ← Flutter web build (gudgide.web.app)
Payments: UK (GBP) · Nigeria (NGN)
```

## Information architecture

1. Onboarding AI chat → location → pathway → readiness → Journey
2. Tab shell: **Chat** · **Discover** · **Journey** · **Profile**
3. Admin surfaces for staff / partner / superAdmin
4. Feedback entry points on every primary menu

## Data model (collections)

`users` (+ `reputation` snapshot / `pinnedBadgeIds`), `reputationEvents`, `identityVerification`, `chatRooms` (+ `messages` with soft-delete + `expireAt` + reactions/aiAudit later), `moderationFlags`, `directoryListings`, `partners` (+ `activity`; staff-read, Functions-write — [design/partners.md](../design/partners.md)), `ragCorpus`, `verifiedRules`, `communityWisdom`, `config/aiAllowlist`, `journeys`, `feedback`, `escalations`, `adminInvites`, keyword analytics collections — see architecture.md. Off-Firestore: BigQuery message stream, GCS archive.

## RAG + HITL (contract)

1. Single **Vertex Gemini** agent (`ragChat`); General/Agency are personas, not separate models
2. Keyword companion router is a **hint** for the LLM (mirrored in Functions)
3. **Two-speed verification:** internal `ragCorpus` / `verifiedRules` first; volatility TTL 7/30/180; live allowlisted grounding only on miss/expired
4. Every reply includes clickable citations + checklist steps; high-stakes claims need verified date
5. Onboarding: stage machine authoritative; LLM reply + field extract only (no password/OTP to model)
6. **Freeze + escalate** on tailored legal advice, prior refusal, distress, low confidence, or corpus conflict quarantine → `escalations`
7. Discover reads `directoryListings`; partner rows appear only when a super admin activates the partner


## Security sketch

- VPN detected → lock until disabled
- Ban: 2 warnings then block uid + linked IP/geo/device fields
- Private AI requires `identityLevel ≥ 80`; peer community chat requires `identityLevel == 100`
- ICO + DPIA before production high-risk PII

## Done when

- [x] Architecture doc published
- [x] Design deliverable cards on board
- [x] Implementation can start without guessing schema/IA
