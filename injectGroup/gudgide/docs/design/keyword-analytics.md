# Keyword & Semantic Analytics Engine

**Product:** gudgide Community  
**Status:** Design approved for MVP (Layer A); Layer B deferred  
**Related cards:** `task-1794643884182` (SRS) · `task-1794643900768` (Design) · `task-1794643911240` (Implement)  
**HLD parent:** [../architecture.md](../architecture.md)

## Goal

Turn general community chat into a live product + Trust & Safety signal feed. Exact keyword matching alone is noisy (“my visa wasn’t a problem” vs “I have a visa problem”). The target architecture combines **Layer A** (fast keyword/regex) with **Layer B** (embedding / LLM semantic clustering). MVP ships Layer A + unique-user counters + admin UI; Layer B slots in without changing the dashboard contract.

## North-star rule — Build Solution

| Rule | Value |
| --- | --- |
| Threshold | **20 unique users** mention the same problem cluster |
| Window | Rolling **30 days** |
| Unit | Unique `userId`, not message count |
| Scope | Bucket **1 · Problem Statements & Friction** only |
| Action | Cluster status → `ready_to_build`; staff banner + optional webhook |

One user complaining 20 times = **1** toward the threshold.

---

## 1. Taxonomy (6 buckets · 24 sub-categories)

### Bucket 1 — Problem Statements & Friction (Build Solution @ 20)

| Sub-category | Id | Example phrases | Product action hint |
| --- | --- | --- | --- |
| Immigration & Legal | `problem.immigration` | visa delay, biometric appointment, BRP, residency renewal, sponsorship, deportation, immigration lawyer, appeal | Document checkers / vetted attorney partners |
| Housing & Accommodation | `problem.housing` | landlord, deposit, guarantor, flatshare, eviction, lease, utility bills, council tax, tenant rights | Housing board / guarantor service |
| Banking & Finance | `problem.banking` | open bank account, credit score, remittance, transfer fees, tax return, NIN, SSN, proof of address | Neo-bank affiliates / credit-builder guide |
| Employment & Career | `problem.employment` | CV format, credential recognition, degree equivalence, job offer, sponsorship license, interview, minimum wage | Resume localization / job portal |
| Healthcare & Wellbeing | `problem.healthcare` | register GP, health insurance, dentist, prescription, mental health, homesick, depression, emergency | Country healthcare onboarding |
| Family & Education | `problem.family` | school admission, childcare, nursery, spouse visa, dependent, bringing parents, international school | Relocation checklists / school finder |

### Bucket 2 — Product Opportunities & Service Requests

| Sub-category | Id | Example phrases | Trigger |
| --- | --- | --- | --- |
| Feature Requests | `opportunity.feature` | wish the app had, can you add, feature request, would be nice if, AI couldn't answer, bot failed | Roadmap + beta tagging |
| Service & Partner Gaps | `opportunity.service_gap` | anyone know a good, looking for a translator, need shipping, cargo, notary | Partner BD leaderboard |
| Lifecycle Transitions | `opportunity.lifecycle` | buying a house, mortgage, starting a business, citizenship test, naturalization, investing back home | Settled-tier unlocks |

### Bucket 3 — Fraud, Scams & Safety (threshold = 1)

| Sub-category | Id | Example phrases | Trigger |
| --- | --- | --- | --- |
| Financial & Remittance Scams | `safety.scam_finance` | black market rate, send via Zelle, CashApp, crypto investment, double your money, urgent loan | Flag + T&S alert |
| Immigration & Document Fraud | `safety.scam_immigration` | fake documents, buy visa, guaranteed job letter, under the table, bypass | Quarantine |
| Housing & Job Scams | `safety.scam_housing_job` | pay deposit before viewing, western union landlord, data entry work from home, passport scan upfront | Auto-warn + review |

### Bucket 4 — Abuse, Toxicity & Community Health

| Sub-category | Id | Example phrases | Trigger |
| --- | --- | --- | --- |
| Harassment & Discrimination | `health.harassment` | tribalism, xenophobia, go back to, scammer (targeted), shut up, idiot | Moderator alert; strike escalation |
| Spam & Unauthorized Promo | `health.spam` | join my WhatsApp group, DM me for rates, link in bio, promo code, buy my course | Auto-delete unless Verified Partner |
| PII & Data Leakage | `health.pii` | Regex: passport / phone / email / SSN-NIN / IBAN | Auto-redact nudge; reuse `moderateMessage` |

### Bucket 5 — Sentiment, Feedback & AI Performance

| Sub-category | Id | Example phrases | Trigger |
| --- | --- | --- | --- |
| AI Praise & Wins | `sentiment.praise` | thanks to the AI, got my visa, landed the job, finally settled, this platform saved me | Review / testimonial prompt |
| AI Frustration & Hallucinations | `sentiment.ai_fail` | bot is wrong, outdated info, doesn't understand, useless answer, talk to a human | Route HITL; flag corpus |
| Churn & Dissatisfaction | `sentiment.churn` | leaving this app, waste of time, too expensive, cancelling, dead group, nobody replies | CS outreach |

### Bucket 6 — Cultural & Hyper-Local Signals

| Sub-category | Id | Example phrases | Trigger |
| --- | --- | --- | --- |
| Events & Meetups | `culture.events` | meetup, diaspora event, Independence Day, holiday dinner, networking night | Community Events widget |
| Food & Cultural Goods | `culture.food` | African store, Asian store, Latin store, halal, kosher, spices, shipping from home | Local directory opportunity |

### Journey stage and task mapping

Each sub-category above lines up with Journey stages and catalogue tasks, so a cluster can point to the step that answers it. The full tag-level table is `kChatTopicTaxonomy` ([chat-tagging.md](./chat-tagging.md)).

| Sub-category | Stages | Example tasks |
| --- | --- | --- |
| `problem.immigration` | 1–4, 6 | `s1-students-atas`, `s1-workers-dbs`, `s3-tb-test`, `s3-workers-cos`, `s4-digital-status` (eVisa, share code), `s6-ilr-tracker` |
| `problem.housing` | 3–5 | `s3-scam-housing`, `s3-housing-lease`, `s3-deposit-protection`, `s4-housing`, `s4-tenancy-rights`, `s4-council-tax`, `s4-utilities`, `s4-tv-licence` |
| `problem.banking` | 2, 4–6 | `s4-financial-rails` (incl. no fixed address), `s5-credit`, `s5-tax-code`, `s5-payslip`, `s5-pension`, `s5-self-assessment`, `s6-remittance-comparison` |
| `problem.employment` | 1–2, 5 | `s1-sponsorship-edge-profile`, `s2-workers-salary-threshold`, `s5-cv`, `s5-license` |
| `problem.healthcare` | 1–7 | `s4-healthcare`, `s4-dentist` (mental health and Talking Therapies via `#mental-health`) |
| `problem.family` | 1–4, 6 | `s4-family-school`, `s6-child-benefit`, `s6-school-transition`, `s6-family-sponsor` |
| `opportunity.service_gap` | 1–4 | `s2-translations`, `s2-citizen-shipping`, `s4-mobile-phone`, `s4-driving-licence` |
| `opportunity.lifecycle` | 5–7 | `s7-wealth-plan`, `s7-home-invest`, `s7-trade` |
| `safety.scam_*` | 1–7 | `s1-scam-visa-fraud`, `s3-scam-documents`, `s3-scam-housing`, `s4-scam-housing-job`, `s4-scam-remittance`, `s6-scam-investment` |
| `health.harassment` | 1–7 | `#community-safety` → `s4-learn-arrival` |

---

## 2. System architecture — four stages

```
Community message write
        │
        ▼
┌───────────────────────┐
│ 1. Ingestion          │  Firestore onCreate / callable side-effect
│    (async worker)     │  Never block chat ACK
└───────────┬───────────┘
            ▼
┌───────────────────────┐
│ 2. Dual-layer class.  │
│  A: regex + keywords   │  <50ms — PII, scam, promo, problem phrases
│  B: LLM / embeddings  │  Deferred MVP — intent, lifecycle, sentiment, cluster vector
└───────────┬───────────┘
            ▼
┌───────────────────────┐
│ 3. Dedup & counters   │  keywordHits/{id}; clusters/{clusterId}
│    unique userIds     │  Rolling 30d unique set size
└───────────┬───────────┘
            ▼
┌───────────────────────┐
│ 4. Action loop        │  ≥20 → ready_to_build + staff banner
│                       │  Safety thr=1 → moderationFlags + queue
│                       │  Webhooks (Slack/Jira) — deferred
└───────────────────────┘
```

### Firebase-native mapping (MVP)

| Concept in brief | gudgide choice |
| --- | --- |
| Kafka / Redis Streams | **Firestore trigger** on `chatRooms/{roomId}/messages/{id}` or enrich inside `moderateMessage` / post-send Cloud Task |
| Layer A | Shared phrase lists in Functions + Flutter `KeywordTaxonomy` (mirror pattern of `ModerationService`) |
| Layer B | Same async embedding pipeline as [chat-data-tiers.md](./chat-data-tiers.md) Tier 3 (`communityWisdom`); write cluster id onto `problemClusters` / hits |
| Heavy aggregations at scale | Same KPIs via **BigQuery** (Tier 2 message stream) when Firestore counters get expensive — dashboard contract unchanged |
| Slack / Jira | Deferred; email via existing `notifyImportantAlert` for safety first |

### Deduplication algorithm (pure, testable)

```
onHit(clusterId, userId, at):
  if userId already in cluster.uniqueUsers within window: ignore
  else add userId; uniqueCount++
  if bucket == problem AND uniqueCount >= 20 AND status == monitoring:
    status = ready_to_build
    emit buildSolutionAlert
```

Negation / sarcasm is imperfect on Layer A. MVP accepts phrase hits; Layer B reduces false positives.

---

## 3. Firestore schema

| Collection | Purpose |
| --- | --- |
| `keywordTaxonomy/{id}` | Optional remote overrides of phrases (seed from code defaults) |
| `keywordHits/{id}` | One enrichment per message: `messageId`, `userId`, `roomId`, `bucket`, `subCategory`, `clusterId`, `layer` (`a`\|`b`), `corridor`, `lifecycleStage?`, `createdAt` |
| `problemClusters/{id}` | Aggregates: `title`, `subCategory`, `uniqueUserIds[]` or count + bloom/set doc, `uniqueCount`, `windowStart`, `status` (`monitoring`\|`ready_to_build`\|`in_progress`\|`shipped`), `spikePct?`, `sampleQuoteIds[]`, `updatedAt` |
| `buildSolutionAlerts/{id}` | Fired alerts: `clusterId`, `uniqueCount`, `firedAt`, `ackedBy?` |
| `moderationFlags/{id}` | Existing — safety Layer A continues to write here |
| `analyticsKpis/daily/{yyyy-mm-dd}` | Optional rollups for KPI cards |

### Cluster id (Layer A)

`{subCategory}:{normalizedPhraseKey}` e.g. `problem.banking:proof-of-address`

Layer B may remap hits onto a semantic `clusterId` without changing admin field names.

### Privacy

- Staff UI shows **anonymised** quotes (strip phones/emails; show truncated text).
- Exports omit raw PII.
- RBAC: `staff` + `superAdmin` only (same as admin dashboard).

---

## 4. Admin dashboard UI (three-tier)

Fits inside existing **Admin dashboard** (`AdminScreen`) as a **Keyword analytics** section (web-first; same Flutter widgets on mobile).

### Top — Filters & KPIs

**Filters:** Destination corridor/country (UK / NG), Origin (when known), Lifecycle stage, Timeframe (7d / 30d / 90d).

| KPI card | Definition |
| --- | --- |
| Active Solution Triggers | Clusters with `status == ready_to_build` in selected window |
| Community Health Score | % messages not tagged toxicity/spam (approx from hits) |
| AI Resolution Rate | Placeholder until HITL/AI metrics wired — show `—` or ragChat-derived later |
| Safety Interventions | Count of safety flags / auto actions in window |

### Main — 65% / 35% split (wide layout; stacks on narrow)

**Left (65%) — Build Solution & Problem Tracker**

- Amber/red banner for clusters ≥20 unique users
- Actions: View quotes · Export spec (stub) · Mark in-progress
- Progress rows for emerging clusters (1–19 / 20)
- Tap → detail drawer: anonymised quotes, corridor breakdown, short AI/summary stub

**Right (35%) — Trust, Safety & Live Pulse**

- Live safety queue (reuse `moderationFlags` + safety subcategory hits)
- Actions: Approve · Delete & warn · Ban (wire to existing ban model where present)
- Service-gap leaderboard (Bucket 2 partner gaps)

### Bottom — Lifecycle heatmap

Matrix: Lifecycle stage (Planning → Arrival → Year 1 → Settled) × Problem categories (Housing, Jobs, Finance, Legal, …). Darker = more unique users. MVP may show static/demo cells until lifecycle tagging exists on messages.

---

## 5. MoSCoW for this feature

### Must (MVP)

- Taxonomy model + Layer A matcher in Dart (+ Functions mirror for safety phrases)
- Unique-user cluster counters (30d / 20) for Problem bucket
- Admin Keyword Analytics UI: filters, KPIs, tracker, safety panel
- Unit tests for matcher + threshold
- Demo/fixture data when Firestore empty (Admin Insights falls back to demo until clusters exist)
- Live Layer A: `onChatMessageKeywordLayerA` writes `keywordHits` / upserts `problemClusters`; safety thr=1 opens `moderationFlags`

### Should

- Persist hits/clusters to Firestore from message path
- Safety thr=1 → existing flags + admin queue
- Mark cluster in-progress from UI

### Could (post-MVP)

- Layer B embeddings / LLM intent + sentiment (shared worker with `communityWisdom`)
- BigQuery-backed unique-user aggregations when chat volume outgrows Firestore counters
- Slack/Teams + Jira/Linear webhooks with top-5 quotes
- Real AI Resolution Rate KPI
- Remote taxonomy docs
- Close loop: `sentiment.ai_fail` / corpus quarantine → two-speed verification watcher ([ai-verification-cache.md](./ai-verification-cache.md))

### Won’t (now)

- Kafka / Redis Streams
- Auto-shipping product features from alerts
- Showing raw PII in analytics

---

## 6. Done when (design)

- [x] Taxonomy + thresholds documented
- [x] Pipeline + Firebase mapping documented
- [x] Schema + admin UI layout documented
- [x] Linked from architecture + SDLC design index
