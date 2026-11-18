# Phase 4 · Coding / Implementation

**Phase id:** `sdlc-4-implementation`  
**Anchor:** `sdlc-anchor-4-implementation`  
**Rule:** One vertical-slice Yuzu card per slice; create-and-sync before edits (UI-first gate).

## Purpose

Ship the MVP as vertical slices against design and coding guidelines (Flutter + Firebase `gudgide`).

## Vertical slices (stable task ids)

| Task id | Slice | Intent |
| --- | --- | --- |
| `gudgide-firebase-connect` | Firebase connect | Register iOS/Android/Web on `gudgide`; `.firebaserc` / `firebase.json`; flutterfire; Auth/Firestore/Storage/Hosting; empty Hosting stub; auto-mode host/ship |
| `gudgide-scaffold-flutter-web` | Scaffold | Multi-platform Flutter app; brand tokens; Recapture Me Ltd legal footer; UK/NG locale routing stub |
| `gudgide-auth-identity` | Auth + identity | Auth; identity levels; VPN lock; profile completeness gates |
| `gudgide-onboarding-ai` | Onboarding AI | Location → pathway → readiness → agent hand-off into Journey |
| `gudgide-chat-moderation` | Chat | Community chat; AI keyword/fraud flags; 3-strike ban; ID/geo/IP linkage; guidelines |
| `gudgide-discover-directory` | Discover | Geo directory (5 UK hubs + NG mirror); Meet & Greet coming-soon + feedback |
| `gudgide-journey-gamification` | Journey | Pathway milestones/badges; advisor gate placeholders |
| `gudgide-rag-hitl` | RAG + HITL | Functions grounded on GOV.UK; citation UI; HITL ticket escalation |
| `gudgide-payments` | Payments | UK (GBP) + Nigeria (NGN) for Plus / advisor fees |
| `gudgide-admin-dashboards` | Admin | Super-admin invite; staff/partner roles; flagged users; feedback inbox |
| `profile-data-policy` | Profile data policy | Locked / once-only / cooldown fields (app + Firestore rules), confirm gating, shared input validation, change email / password — [design/profile-data-policy.md](../design/profile-data-policy.md) |

## UI anti-slop (implementation)

- No purple clichés; no emoji UI
- 4/8 grid; lucide-style icons
- Honour reduced motion for bot micro-interactions
- Brand-first shell; sans-serif type stack

## Coding standards

- Search first; minimal localized edits
- Fix related lint/analyze in the same patch
- No secrets in source; Firebase configs via flutterfire / CI secrets as appropriate
- Leave-behind: document non-obvious compliance/VPN/RAG trade-offs

## Suggested order

1. Firebase connect  
2. Scaffold  
3. Auth/identity  
4. Onboarding AI  
5. Chat → Discover → Journey (can parallelize after auth)  
6. RAG/HITL  
7. Payments  
8. Admin dashboards  

## Done when

- [x] MVP menus runnable on web (and mobile targets buildable)
- [x] Slice cards exist on board with statuses reflecting reality
- [ ] Residual polish tracked as separate cards (e.g. welcome image sequence)
