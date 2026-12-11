# gudgide — System Design (HLD / LLD)

**Product:** gudgide Community (`gudgide`)  
**Company:** Recapture Me Ltd (UK, 15110753) operates gudgide; RECAPTURE LTD (Nigeria, RC 7734270) is a separate company for Nigeria web customers; trading name **gudgide**  
**Firebase:** `gudgide` / `771833180978`  
**SDLC:** Phase 3 design pack — [docs/sdlc/03-design.md](./sdlc/03-design.md) · index [docs/sdlc/README.md](./sdlc/README.md)

## High-level architecture

- **Clients:** Single Flutter codebase → iOS, Android, Web
- **Backend:** Firebase Auth, Cloud Firestore (hot 30-day chat), Cloud Storage, Cloud Functions, Hosting (`https://gudgide.web.app`); BigQuery + GCS archive for lifetime chat; optional partner webhooks later
- **AI:** Single **Vertex AI Gemini** agent via Cloud Function `ragChat` (ADC on Functions — no client API keys). Speaks as **General** or **Agency** personas; keyword `CompanionRouter` is a required hint, not the reply engine. **Two-speed verification:** internal `ragCorpus` / `verifiedRules` first (Vertex embeddings + Firestore vector retrieve, tag fallback); **scoped whitelist grounding** only on miss or expired volatility TTL. Onboarding free-text fails honestly (`unavailable` → Retry) instead of faking a reply; community chat keeps its offline fallback. Answers cite verified sources (+ optional community wisdom); personalised immigration advice freezes automation and opens HITL escalation
- **Payments:** UK corridor (GBP) · Nigeria corridor (NGN)

```
Flutter (mobile/web) — cache-first chat + Auth
  → Firestore (30d rooms/messages) / Storage
  → Callable Functions (ragChat two-speed gate, escalateHitl, moderateMessage)
  → BigQuery stream ← messages (lifetime analytics/legal)
  → GCS archive (DPIA-gated retention lock)
Firebase Hosting ← Flutter web build
```

See [design/chat-data-tiers.md](./design/chat-data-tiers.md), [design/ai-verification-cache.md](./design/ai-verification-cache.md), [design/iso-document-control.md](./design/iso-document-control.md) (ISO Document Control matrix for the knowledge IMS), and [design/admin-intelligence-layer.md](./design/admin-intelligence-layer.md) (Ask Insights + developer Build Solution loop).

## Information architecture

1. **Onboarding (AI chat)** — access gate (GPS, 18+, **strict VPN check** via `assessVpnRisk` + attestation) → **multi-select nationalities** + travel passport (ISO) + residence + UK destination confirm → corridor (guide market) → pathway (British citizen repatriation when GB held) → readiness → Journey pin → household → account/OTP → Journey. Citizenship is never inferred from ID OCR or GPS; conflicts (GPS vs residence, GB held but non-GB travel passport) pause for AI clarification.
2. **Chat** — progressive identity: **account-ready** (`identityLevel ≥ 80` — name, verified email, corridor phone + address) unlocks Private AI; **community-ready** (`identityLevel == 100` — plus government ID: UK ID or NG NIN/passport) unlocks peer Lounge / Journey message bodies. Free sees Lounge/Journey for unread (account-ready) and interacts in Private AI; Plus opens/posts in Lounge + Journey (stage home / mentor write / aspirational read-only). Attempting community without ID gets a protective AI setup prompt (in-chat ID → Settings, or open Profile). Moderation + VPN lock; 30-day scroll; search/AI for older answers; nametag + peer Helpful/Verified reactions + async AI answer audit. See [design/chat-macro-phases.md](./design/chat-macro-phases.md) · [design/community-trust-gamification.md](./design/community-trust-gamification.md)
3. **Discover** — geo directory for current region; Meet & Greet = coming soon + feedback. Shell layout: titled [`AppSectionCard`](../lib/widgets/app_section_card.dart) sections (About · Listings · Meet & Greet · Categories). See [design/shell-section-cards.md](./design/shell-section-cards.md).
4. **Journey** — 7 pathway stages with tasks (learn / submit / AI verify), tracks, relocation vault + dossier, advisor checkpoints, flexible entry + companion; Stages 6–7 education-only (no remittance/invest product). Axis A (“I Did It”) badges. See [design/journey-curriculum.md](./design/journey-curriculum.md). Shell layout: sparse Overview intro (active stage · optional target) + `AppSectionCard` Actions · Badges; Stages title on scaffold with full-bleed expandable rows — see [design/shell-section-cards.md](./design/shell-section-cards.md).
5. **Workspace** — accountability calendar (month-keyed Firestore + Journey task mirror + deterministic `verifiedRules` lead times), Smart Notes (private — personal details kept; Journey companion auto-adds research notes; topic tags on save; link cards), and **Documents** vault (pathway checklist, one store with section tags, optional Plus name/date consistency check); consistency streak + falling-behind HITL CTA. See [design/workspace.md](./design/workspace.md). Shell: bottom bar Calendar · Goals · Notes · Documents; Rescue card when behind. Proposed (not built): ID "Saved for later" pause and guided registration service — [design/assisted-applications.md](./design/assisted-applications.md). Public community chat still strips personal details.
6. **Profile** — identity level, corridor flag, settings; **Player Card** gamification center (progress ring, impact, Badges of honour; Axis B reputation — see [GDS-001](./design/gudgide-gamification-standard.md)). Shell layout origin for section cards (`AppSectionCard`).
7. **Admin** — superAdmin invites staff/partners; flagged users; feedback inbox; **Keyword analytics** (problem clusters + Build Solution @ 20 unique users); corpus quarantine / verification alerts

## Bot characters (LLD)

- **General agent:** square glossy face, white sclera + clipped pupils, mood mouth — everyday GOV.UK/NHS facts
- **Agency (travel) agent:** circle glossy face (same eye/mouth system) — bookings, biometrics/TB, meet & greet, logistics
- Gaze via shared `BotPresence` (pointer → pupils only); `lookingDown` while typing; blink/wince/shock from `BotMood`
- Both personas are **labels on one Vertex Gemini model**, not separate models
- Honour `MediaQuery.disableAnimations` / reduced motion (static neutral face); history bubbles `animate: false`

## Agent control plane

| Surface | Behaviour |
| --- | --- |
| **Onboarding** | Free-text is a real Vertex Gemini conversation for account fields (first name, last name, email). Hard gates + structured profile (nationality/residence/destination/household) stay as UI buttons/searchable pickers. **LLM proposes, client validates and applies:** each call sends an `onboardingState` snapshot (stage, collected fields, allowed actions, reachable stages) and the model replies with `text` + typed `onboardingActions` (`set_field`, `clear_field`, `goto_stage`, `confirm_details`, `resend_otp`, `change_email`, `block` for under-18, `none`). `OnboardingPolicy` (`lib/core/onboarding_actions.dart`) accepts an action only if it is allowed at the stage, the value is valid and appears in the user's own message, and ≤4 actions per reply; one retry feeds rejection reasons back to the model. The next question is derived from missing fields, and names + email are read back before the password step. Password/OTP values are never sent to the model (password and code steps offer a chat switch instead). If the guide is unreachable the user sees an honest message and **Retry** — no canned persona replies; only templated Auth-outcome narration (signed in, code mismatch) is kept. |
| **Community chat** | Signed-in `ragChat`; check-before-answer → corpus / verified rules / wisdom; tools: retrieve sources, directory lookup, create escalation, flag moderation; live grounding only when TTL expired or miss |
| **Discover** | Two layers: Near Me (profile/GPS radius on curated geocoded listings) + Settlement Essentials (national actionable resources); agent may `lookup_directory` in chat |

## Firestore collections

| Collection | Purpose |
| --- | --- |
| `users/{uid}` | profile, corridor (`nigeria`\|`uk` guide market), `nationalities[]` + `travelPassportNationalities[]` (each must be a held nationality; first entry mirrored as `travelPassportNationality` / `passportNationality` for older readers), `currentResidenceCountry` / `destinationCountry` (ISO alpha-2), `locationContextNote`, `householdStatus`, `futureFamilySponsorship`, pathway (incl. `britishCitizen`), readinessStage, journeyEntryStageId, optional `relocationProfile` map (Journey companion gap fields for advisors), identityLevel 0–100, roles, banStrikes; Functions-owned `planTier` (`free`\|`plus`) + optional `planExpiresAt` (prepaid pass), with AI counters in `users/{uid}/usage/ai` (see [pricing-and-billing.md](./design/pricing-and-billing.md)); public-safe `reputation` snapshot + `pinnedBadgeIds` (dual-axis gamification); optional `accountStatus` (`scheduled_for_deletion` \| `anonymized`) + deletion due/request fields (Functions-owned — see [account-deletion.md](./design/account-deletion.md)); protected fields carry `fieldMeta.<field>` confirm stamps (locked / once-only / 30-day cooldown) enforced in `firestore.rules` — see [profile-data-policy.md](./design/profile-data-policy.md) |
| `accountDeletionRequests/{requestId}` | Soft-delete ops tracking (Admin SDK); email/uid redacted after fulfill/cancel |
| `accountDeletionEvents/{id}` | PII-free ISO audit rows (`requestId`, `status`, `fulfilledAt`); mirrored to BigQuery `gudgide_iso.account_deletion_events` |
| `reputationEvents/{id}` | append-only reputation deltas (Functions-only); peer +1 / AI +5 / conflict +0 — never negative |
| `identityVerification/{uid}` | NIN/passport/phone verification status (minimise raw PII) |
| `chatRooms/{roomId}` | sharded community rooms (`corridor`, `kind`, `macroPhase` / `topic`, `stageMin`/`stageMax`, `memberPolicy`); live topology = Community Lounge + 3 Journey macro-phases per corridor — [design/chat-macro-phases.md](./design/chat-macro-phases.md) |
| `chatRooms/{roomId}/messages/{id}` | hot messages; soft-delete `status`; `expireAt` TTL (~30d); moderation meta |
| `moderationFlags/{id}` | keyword/fraud flags for CS |
| `directoryListings/{id}` | curated geo listings (`layer` near_me \| essentials, lat/lng, verifiedAt); Functions-only writes — `partner_<id>` rows are published when a partner is activated; `watchDirectoryListings` re-checks allowlisted `sourceUrl`s daily |
| `partners/{partnerId}` | private partner CRM record (pipeline `status`, contacts, links, agreement, compliance, integration, public profile, AI access, derived `activationChecklist`); staff read, Functions-only write — [design/partners.md](./design/partners.md) |
| `partners/{partnerId}/activity/{id}` | append-only history (status moves, notes, outreach, API checks, invites); staff read, Functions-only write |
| `ragCorpus/{id}` | GOV.UK/NHS/credit snippets + ISO control fields (`isoTier`, `documentId`, `versionNumber`, `ownerId`, `approvedBy`, `lastVerifiedAt`, `nextReviewDate`, `volatilityTtlDays`, `contentHash`, `status`; Tier 1 change awaiting review: `reviewState: "pending"` while `status` stays `active`) |
| `verifiedRules/{id}` | structured high-stakes facts (fees/thresholds) + same ISO control fields; optional `partnerId` for Tier 2; optional Workspace scheduling (`leadTimeDays`, `anchor`, `critical`, `appliesToPathways`) |
| `users/{uid}/workspaceCalendar/{yyyy-MM}` | month event arrays for Workspace calendar (owner-only) |
| `users/{uid}/workspaceNotes/{noteId}` | Smart Notes docs (owner-only; PII-redacted body) |
| `users/{uid}/workspaceDocuments/{docId}` | Documents vault rows (checklist-linked; owner-only; Storage under `users/{uid}/workspaceDocs/`) |
| `users/{uid}/workspaceMeta/state` | Workspace target sync + Functions-owned streak / miss / fallingBehind |
| `users/{uid}/notifications/{id}` | In-app notification inbox rows (Functions create; owner read / mark-read) — [design/notification-center.md](./design/notification-center.md) |
| `users/{uid}/notificationMeta/state` | Functions-owned `unreadCount` for Profile bell badge |
| `communityWisdom/{id}` | Tier 3 distilled advice (Firestore vector later); not raw chat history |
| `knowledgeVersions/{id}` | immutable prior approved snapshots of corpus/rules (ISO audit ledger; streamed to BigQuery `gudgide_iso.knowledge_versions` + nightly GCS export) |
| `config/aiAllowlist` | grounding/citation domain allowlist (`domains`) + `partnerDomains` per active partner; staff read, Functions-only write |
| `config/launchedDestinations` | ISO destination codes that are live (`codes`, seed `GB`); public read, Functions-only write — soft-gate + Admin Customers launch |
| `destinationLaunchInterest/{id}` | Email waitlist for unlaunched destinations (`email`, `destinationCountry`, `joinedAt`/`joinedUid`); Functions-only write |
| `countryLaunchCampaigns/{id}` | Admin launch campaign (`destinationCountry`, title/body, summary); staff read |
| `countryLaunchCampaigns/{id}/deliveries/{id}` | Per-recipient delivery (`kind` member\|waitlist, inApp/email status, `seenAt`, `joinedAt`) |
| `journeys/{uid}` | pathway, corridor, readinessStage, activeStageId, stageStatus, selectedTracks, arrivedAt, targetRelocationLabel, targetArrivalAt, badges |
| `journeys/{uid}/tasks/{taskId}` | stageId, pathwayScope, trackId, title, kind, status, submissionText, attachedFileUrl, aiAuditFeedback, completedAt |
| `journeys/{uid}/dossierShares/{shareId}` | owner-managed invite rows (email, role, token, status) |
| `journeyRd/board` · `journeyRd/metrics` | Staff Journey R&D roadmap (JRN-001 §3.5) + gated funnel metrics (≥20 unique journeys) — [design/journey-rd-roadmap.md](./design/journey-rd-roadmap.md) |
| `dossierInvites/{shareId}` | link-resolvable invite (ownerUid, inviteeEmail, role) |
| `dossierInviteIndex/{ownerUid}__{email}` | rules grant for invitee read of live journey |
| `feedback/{id}` | per-menu feedback / email-operators (`userId`, `menu`, `note`, `kind`, `user` snapshot, `status`) — staff inbox + `team@gudgide.com` via `submitFeedback` |
| `escalations/{id}` | HITL tickets (incl. corpus conflict quarantine) |
| `config/adminBootstrap` | first-claimer lock (`superAdminUid`, email, `claimedAt`) |
| `adminInvites/{email}` | staff/partner invites (doc id = lowercased email); partner invites carry the `partnerId` the user may write rules for |
| `emailOtps/{uid}` | hashed registration confirmation codes (15 min TTL) |
| `mailSmokeTests/{id}` | ops SMTP smoke results (messageId, probe code) |
| `keywordHits/{id}` | Per-message taxonomy enrichment (bucket, subCategory, clusterId, userId, layer) |
| `problemClusters/{id}` | Unique-user problem aggregates; status `monitoring` → `ready_to_build` at ≥20 / 30d |
| `buildSolutionAlerts/{id}` | Fired Build Solution alerts for staff banner / ops |

**Off-Firestore (platform):** BigQuery message stream (lifetime chat); BigQuery/GCS export of `knowledgeVersions` (ISO knowledge audit); GCS chat archive bucket (DPIA-gated retention lock).

See [design/keyword-analytics.md](./design/keyword-analytics.md), [design/journey-rd-roadmap.md](./design/journey-rd-roadmap.md) (JRN-001 §3.5 Admin Journey R&D board), [design/chat-data-tiers.md](./design/chat-data-tiers.md), [design/ai-verification-cache.md](./design/ai-verification-cache.md), [design/iso-document-control.md](./design/iso-document-control.md), [design/community-trust-gamification.md](./design/community-trust-gamification.md), [design/gudgide-gamification-standard.md](./design/gudgide-gamification-standard.md) (GDS-001), [design/partners.md](./design/partners.md).

## RBAC

| Role | Capabilities |
| --- | --- |
| `user` | own profile, join chat if identity 100, discover, journey |
| `staff` | CS dashboard, flags, feedback, corpus quarantine review; partner CRM (add, edit, note, send requests, negotiate) |
| `partner` | rule upserts for the `partnerId` on their invite (verified email), only while the partner is integrating/active and opted in |
| `superAdmin` | invite roles, ban, configure; activate / pause / end partners and invite partner users; first Settings admin-switch claimer |

## RAG + HITL contract

1. Prefer ISO-controlled allowlisted primaries in `ragCorpus` / `verifiedRules` (`isoTier` + `lastVerifiedAt` + **volatility TTL**: Tier 1 = 7d, Tier 2 = 30–90d, Tier 3 = 180d). Only `status: active` + approved docs ground answers.
2. **Pre-flight retrieve** before generation; Tier 1 hits inject `lastVerifiedAt` + `sourceUrl` into the system prompt (ISO disclaimer).
3. **Live grounding** only when internal record missing or TTL expired; citations must pass domain allowlist. Double miss → HITL (do not invent).
4. Every AI reply includes clickable citations + checklist steps; high-stakes claims require `sourceUrl` + verified date (or escalate). Journey may return `extract.autofillText` from verified facts.
5. **Freeze + escalate** when: tailored legal advice requested; prior refusal disclosed; distress keywords; low confidence / agent tool `create_escalation`; Tier 1 material change / major official-source conflict → quarantine, or keep the last approved text live with `reviewState: pending` (Tier 2 price jumps use `pending_review`)
6. Escalation writes `escalations` + notifies staff dashboard; AI discloses “connecting you to a human”
7. Overwrites archive prior approved state to `knowledgeVersions` (BigQuery export for “what we knew on date X”)
8. Vertex region/model: `VERTEX_LOCATION` (default `global`), `VERTEX_MODEL` (default `gemini-3.8-flash`) — retired 2.0/2.5 regional IDs 404
9. Community wisdom may supplement answers; it does not override quarantined / pending Tier 1 rules

Full matrix: [design/iso-document-control.md](./design/iso-document-control.md).

## Security notes

- VPN / proxy / Tor flag or GPS↔IP country mismatch (`assessVpnRisk`) → lock UI until recheck passes; attestation alone cannot clear a positive detection
- Ban: 2 warnings then block uid + linked IP/geo/device fields
- Private AI requires `identityLevel ≥ 80` (account-ready); peer community message read/write requires `identityLevel == 100`
- No contact-detail exfiltration; AI warns and flags
- Soft-delete chat messages only (audit trail for BigQuery / legal)
- Chat media: compress on device with Flutter SDK / official `image_picker` (no third-party compressors); strip EXIF/GPS via re-encode before upload
- ICO registration + DPIA before production high-risk PII and GCS Bucket Lock
- Compliance register: [design/compliance-perimeter.md](./design/compliance-perimeter.md) (Path A OISC, OSA, rights desk, App Store privacy URL + Privacy Manifest, insurance/NDPC ops gates)
- Public legal URLs on Hosting: `/privacy`, `/terms`, `/protection`, `/community-rules` (static HTML ahead of SPA rewrite)

## Out of MVP design scope

Full ISO **certification** programme (the Document Control *system* is in scope); live IAA marketplace; remittance/cargo/investments; physical Meet & Greet venues; AlloyDB; Drift/Isar; Vertex Matching Engine (Firestore vectors adopted first); Vertex Context Caching; full partner portal UI (webhook shipped; rich UI later).
