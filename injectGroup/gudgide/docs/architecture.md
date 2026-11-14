# gudgide — System Design (HLD / LLD)

**Product:** gudgide Community (`gudgide`)  
**Company:** Recapture Me Ltd (UK, 15110753) and RECAPTURE LTD (Nigeria, RC 7734270) — same company, dual registration; trading name **gudgide**  
**Firebase:** `gudgide` / `771833180978`  
**SDLC:** Phase 3 design pack — [docs/sdlc/03-design.md](./sdlc/03-design.md) · index [docs/sdlc/README.md](./sdlc/README.md)

## High-level architecture

- **Clients:** Single Flutter codebase → iOS, Android, Web
- **Backend:** Firebase Auth, Cloud Firestore, Cloud Storage, Cloud Functions, Hosting (`https://gudgide.web.app`)
- **AI:** Single **Vertex AI Gemini** agent via Cloud Function `ragChat` (ADC on Functions — no client API keys). Speaks as **General** or **Agency** personas; keyword `CompanionRouter` is a required hint, not the reply engine. Community/app chat uses **Google Search grounding** (Gemini-class live web) plus corpus / directory / `get_app_guide` tools. Onboarding free-text always gets a reply (12s timeout → offline extract). Answers cite `ragCorpus` + search; personalised immigration advice freezes automation and opens HITL escalation
- **Payments:** UK corridor (GBP) · Nigeria corridor (NGN)

```
Flutter (mobile/web)
  → Auth / Firestore / Storage
  → Callable Functions (ragChat → Vertex Gemini + tools, escalateHitl, moderateMessage)
Firebase Hosting ← Flutter web build
```

## Information architecture

1. **Onboarding (AI chat)** — location NG|UK → pathway category → readiness stage → assign travel agent → Journey
2. **Chat** — community room (100% identity) + AI/CS; moderation + VPN lock
3. **Discover** — geo directory for current region; Meet & Greet = coming soon + feedback
4. **Journey** — pathway milestones, badges, advisor paywall hooks
5. **Profile** — identity level, corridor flag, settings
6. **Admin** — superAdmin invites staff/partners; flagged users; feedback inbox; **Keyword analytics** (problem clusters + Build Solution @ 20 unique users)

## Bot characters (LLD)

- **General agent:** square face, blinking eyes, looks at typing bubble — everyday GOV.UK/NHS facts
- **Agency (travel) agent:** circle face — bookings, biometrics/TB, meet & greet, logistics
- Both personas are **labels on one Vertex Gemini model**, not separate models
- Honour `MediaQuery.disableAnimations` / reduced motion (static frames)

## Agent control plane

| Surface | Behaviour |
| --- | --- |
| **Onboarding** | Free-text is a real Vertex Gemini conversation (search + tools). Hard gates stay as UI buttons (location/age/VPN). Stage advances **only** when the model returns `stageComplete` + valid `extract` — questions are answered without advancing. Password/OTP never sent to the model. |
| **Community chat** | Signed-in `ragChat`; tools: retrieve sources, directory lookup, create escalation, flag moderation |
| **Discover** | Reads `directoryListings` (seeded hubs); agent may `lookup_directory` in chat |

## Firestore collections

| Collection | Purpose |
| --- | --- |
| `users/{uid}` | profile, corridor (`NG`\|`UK`), identityLevel 0–100, roles, banStrikes, device fingerprints |
| `identityVerification/{uid}` | NIN/passport/phone verification status (minimise raw PII) |
| `chatRooms/{roomId}` | community rooms |
| `chatRooms/{roomId}/messages/{id}` | messages; moderation meta |
| `moderationFlags/{id}` | keyword/fraud flags for CS |
| `directoryListings/{id}` | geo listings (hubs WC1/EC1, B1, M1, EH1, CF10 + NG) |
| `ragCorpus/{id}` | timestamped GOV.UK/NHS/credit snippets (`fetchedAt`, tags, url) |
| `journeys/{uid}` | pathway, stage, milestones, badges |
| `feedback/{id}` | per-menu feedback / email-operators (`userId`, `menu`, `note`, `kind`, `user` snapshot, `status`) — staff inbox + `team@gudgide.com` via `submitFeedback` |
| `escalations/{id}` | HITL tickets |
| `config/adminBootstrap` | first-claimer lock (`superAdminUid`, email, `claimedAt`) |
| `adminInvites/{email}` | staff/partner invites (doc id = lowercased email) |
| `emailOtps/{uid}` | hashed registration confirmation codes (15 min TTL) |
| `mailSmokeTests/{id}` | ops SMTP smoke results (messageId, probe code) |
| `keywordHits/{id}` | Per-message taxonomy enrichment (bucket, subCategory, clusterId, userId, layer) |
| `problemClusters/{id}` | Unique-user problem aggregates; status `monitoring` → `ready_to_build` at ≥20 / 30d |
| `buildSolutionAlerts/{id}` | Fired Build Solution alerts for staff banner / ops |

See [design/keyword-analytics.md](./design/keyword-analytics.md) for taxonomy (6×24), dual-layer pipeline, and admin UI.

## RBAC

| Role | Capabilities |
| --- | --- |
| `user` | own profile, join chat if identity 100, discover, journey |
| `staff` | CS dashboard, flags, feedback |
| `partner` | limited partner listings / referral views |
| `superAdmin` | invite roles, ban, configure; first Settings admin-switch claimer |

## RAG + HITL contract

1. Retrieve only from indexed GOV.UK / UKVI / NHS / approved credit primaries in `ragCorpus` (timestamped `fetchedAt`)
2. **Freshness SLA:** default **90 days** (`RAG_FRESHNESS_DAYS`). Stale chunks omitted when fresh ones exist; otherwise cite with `stale: true` and warn the user to open the live URL
3. Every AI reply includes clickable citations + checklist steps
4. **Freeze + escalate** when: tailored legal advice requested; prior refusal disclosed; distress keywords; low confidence / agent tool `create_escalation`
5. Escalation writes `escalations` + notifies staff dashboard; AI discloses “connecting you to a human”
6. Vertex region/model: `VERTEX_LOCATION` (default `global`), `VERTEX_MODEL` (default `gemini-3.8-flash`) — retired 2.0/2.5 regional IDs 404

## Security notes

- VPN detected → lock UI until disabled
- Ban: 2 warnings then block uid + linked IP/geo/device fields
- Community chat requires `identityLevel == 100`
- No contact-detail exfiltration; AI warns and flags
- ICO registration + DPIA before production high-risk PII

## Out of MVP design scope

ISO certification ops; live IAA marketplace; remittance/cargo/investments; physical Meet & Greet venues.
