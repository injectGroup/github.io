# Phase 2 · Requirements Analysis (SRS)

**Phase id:** `sdlc-2-requirements`  
**Anchor:** `sdlc-anchor-2-requirements`  
**Companion cards:** `gudgide-srs-mvp-must`, `gudgide-srs-wont-deferred`

## Purpose

Capture a formal Software Requirements Specification (SRS) for the gudgide Community MVP with MoSCoW priorities and explicit Won’t-for-now items.

## Inputs

- Phase 1 GO + corporate gates
- Product menus brief (Chat / Discover / Journey)
- Compliance stance (GOV.UK facts vs HITL)

## Outputs

- SRS on anchor + must-have slice card
- Deferred Won’t backlog card (still listed for traceability)
- Non-functional requirements (security, a11y, Baseline)

## MoSCoW — Must (MVP)

### Onboarding AI

- Character bots: **general** + **travel**
- Location confirm: **NG** vs **UK**
- Pathway categories + readiness stages
- Hand-off into Journey with assigned travel agent persona

### Menus

| Menu | Requirements |
| --- | --- |
| **Chat** | Identity-gated **sharded** community rooms; AI/CS moderation; guidelines; 3-strike ban model (each strike lowers Trust Score; see design/moderation-strikes.md); hot history ~30 days (see chat-data-tiers) |
| **Discover** | Geo directory (UK hubs + NG mirror); Meet & Greet **coming soon** + feedback |
| **Journey** | 7 Journey stages with tasks (learn / submit / AI verify); tracks; relocation vault/dossier; HITL advisor checkpoints; Stages 6–7 Coming soon (no remittance/invest) |
| **Profile** | Identity level, corridor flag, explicit passport nationality / residence / household (Settings), settings |
| **Feedback** | Forms on every menu → CS dashboard |

### Identity & safety

- Identity levels (NG: NIN / passport / phone progression)
- VPN detection lock until disabled
- NG / UK corridor flags (guide market / payments — not citizenship)
- Explicit onboarding declarations: nationalities held (multi-select ISO), travel passport, current residence country, UK destination (`GB`), household / future family intent — never inferred from ID uploads or GPS; British dual nationals get citizen relocation pathway + British passport travel guidance
- Community chat requires full identity (level 100)

### Payments

- UK corridor charges in GBP
- Nigeria corridor charges in NGN
- Plus / advisor fee hooks

### Admin

- Super-admin invite flow
- Staff / partner dashboards
- Flagged users + feedback inbox

### Compliance / AI

- AI answers: **general GOV.UK / allowlisted facts only** with citations
- Personalised immigration advice → freeze automation → HITL / IAA partner booking path
- No contact-detail exfiltration; warn + flag

## Should (near-term after MVP)

- Crashlytics / App Check enablement
- Richer directory content per hub
- **Cost-aware chat data tiers** — see [../design/chat-data-tiers.md](../design/chat-data-tiers.md)
  - Firestore hot scroll ~30 days + TTL; soft-delete only; corridor/topic sharding
  - BigQuery lifetime stream + GCS archive (Bucket Lock after DPIA)
  - Distilled `communityWisdom` vectors (not raw forever-scroll into AI)
  - Flutter cache-first pagination + media compress via Flutter SDK / `image_picker` (no third-party compressors) / EXIF strip
- **Two-speed AI verification** — see [../design/ai-verification-cache.md](../design/ai-verification-cache.md)
  - Internal KB first; volatility TTL 7d / 30d / 180d; live grounding only on miss/expired
  - Domain allowlist enforced in code; citation + verified-date on high-stakes claims
  - Proactive corpus watcher (Scheduler); conflict quarantine → HITL
- **Keyword & semantic analytics (admin)** — see [../design/keyword-analytics.md](../design/keyword-analytics.md)
  - Taxonomy: 6 buckets / 24 sub-categories (Problem Statements, Opportunities, Safety, Community Health, Sentiment, Cultural)
  - **Build Solution alert** when **20 unique users** mention the same problem cluster in a **rolling 30 days**
  - Safety / scam / PII: threshold **1** (immediate flag)
  - Admin: filters + KPIs + problem tracker + safety pulse + lifecycle heatmap
  - MVP = Layer A keywords; Layer B embeddings/LLM shares Tier 3 embedding pipeline

## Won’t (now) — still tracked

| Item | Why deferred |
| --- | --- |
| Remittance / cargo / investments cross-sell | Revenue / partner gated |
| Full ISO audits (27001 / 42001) | Revenue-gated programme |
| Live Meet & Greet venues | Ops + partnership |
| Live IAA marketplace | Regulatory partnership |
| AlloyDB / Drift-Isar chat cache | Premature cost; Firestore persistence + vectors first |
| Vertex Context Caching / partner portal UI | When prompt size / partner contracts justify |

## Non-functional

- Flutter dual client (mobile + web) same UI
- Baseline Widely available for web surfaces
- Reduced-motion honour; semantic structure; no emoji chrome
- Firestore security rules aligned to RBAC
- Minimise raw PII in identity verification docs

## Done when

- [x] Must / Won’t captured on board cards
- [x] Owner-aligned MVP SRS on anchor
- [x] Design can proceed without guessing Must scope
