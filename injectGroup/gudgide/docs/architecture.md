# gudgide — System Design (HLD / LLD)

**Product:** gudgide Community (`gudgide`)  
**Company:** Recapture Me Ltd (UK, 15110753) and RECAPTURE LTD (Nigeria, RC 7734270) — same company, dual registration; trading name **GudGuide**  
**Firebase:** `gudgide` / `771833180978`  
**SDLC:** Phase 3 design pack — [docs/sdlc/03-design.md](./sdlc/03-design.md) · index [docs/sdlc/README.md](./sdlc/README.md)

## High-level architecture

- **Clients:** Single Flutter codebase → iOS, Android, Web
- **Backend:** Firebase Auth, Cloud Firestore, Cloud Storage, Cloud Functions, Hosting (`https://gudgide.web.app`)
- **AI:** RAG via Cloud Functions; answers must cite GOV.UK (or approved primary sources); personalised immigration advice freezes automation and opens HITL escalation
- **Payments:** Stripe (UK users) · Paystack (Nigeria users)

```
Flutter (mobile/web)
  → Auth / Firestore / Storage
  → Callable Functions (ragChat, escalateHitl, moderateMessage)
Firebase Hosting ← Flutter web build
```

## Information architecture

1. **Onboarding (AI chat)** — location NG|UK → pathway category → readiness stage → assign travel agent → Journey
2. **Chat** — community room (100% identity) + AI/CS; moderation + VPN lock
3. **Discover** — geo directory for current region; Meet & Greet = coming soon + feedback
4. **Journey** — pathway milestones, badges, advisor paywall hooks
5. **Profile** — identity level, corridor flag, settings
6. **Admin** — superAdmin invites staff/partners; flagged users; feedback inbox

## Bot characters (LLD)

- **General agent:** square face, blinking eyes, looks at typing bubble
- **Travel agent:** circle face, same micro-interactions
- Honour `MediaQuery.disableAnimations` / reduced motion (static frames)

## Firestore collections

| Collection | Purpose |
| --- | --- |
| `users/{uid}` | profile, corridor (`NG`\|`UK`), identityLevel 0–100, roles, banStrikes, device fingerprints |
| `identityVerification/{uid}` | NIN/passport/phone verification status (minimise raw PII) |
| `chatRooms/{roomId}` | community rooms |
| `chatRooms/{roomId}/messages/{id}` | messages; moderation meta |
| `moderationFlags/{id}` | keyword/fraud flags for CS |
| `directoryListings/{id}` | geo listings (hubs WC1/EC1, B1, M1, EH1, CF10 + NG) |
| `journeys/{uid}` | pathway, stage, milestones, badges |
| `feedback/{id}` | per-menu feedback |
| `escalations/{id}` | HITL tickets |
| `adminInvites/{id}` | staff/partner invites |

## RBAC

| Role | Capabilities |
| --- | --- |
| `user` | own profile, join chat if identity 100, discover, journey |
| `staff` | CS dashboard, flags, feedback |
| `partner` | limited partner listings / referral views |
| `superAdmin` | invite roles, ban, configure |

## RAG + HITL contract

1. Retrieve only from indexed GOV.UK / UKVI / NHS primary sources (timestamped)
2. Every AI reply includes clickable citations + checklist steps
3. **Freeze + escalate** when: tailored legal advice requested; prior refusal disclosed; distress keywords; confidence below threshold
4. Escalation writes `escalations` + notifies staff dashboard; AI discloses “connecting you to a human”

## Security notes

- VPN detected → lock UI until disabled
- Ban: 2 warnings then block uid + linked IP/geo/device fields
- Community chat requires `identityLevel == 100`
- No contact-detail exfiltration; AI warns and flags
- ICO registration + DPIA before production high-risk PII

## Out of MVP design scope

ISO certification ops; live IAA marketplace; remittance/cargo/investments; physical Meet & Greet venues.
