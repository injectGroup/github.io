# ISO Document Control matrix (Knowledge IMS)

**Product:** gudgide Community  
**Status:** Design + implementation slice (control system) — full ISO 9001 / 27001 **certification** remains revenue-gated backlog  
**HLD parent:** [../architecture.md](../architecture.md)  
**Companions:** [ai-verification-cache.md](./ai-verification-cache.md) · [chat-data-tiers.md](./chat-data-tiers.md)

## Goal

Govern what the `ragChat` brain knows and when it may trust that knowledge: every live fact has a **defined owner**, a **mandatory review cycle**, and an **immutable audit trail**. Separate the **live knowledge graph** (Firestore) from the **ISO audit archive** (`knowledgeVersions` → BigQuery/GCS) so Vertex token spend stays on retrieval of approved docs, not on re-deriving history.

## Team decisions

| Idea | Decision |
| --- | --- |
| Three ISO compliance tiers (regulatory / commercial / evergreen) | **Adopt** — maps onto volatility TTLs 7 / 30–90 / 180 |
| Live KB in Cloud Firestore | **Adopt** — `ragCorpus`, `verifiedRules`, `communityWisdom` |
| Vertex embeddings + Firestore vector retrieve | **Adopt** — `text-embedding-004` + `findNearest` |
| Dedicated Vertex Matching Engine / AlloyDB | **Defer** — promote only if Firestore vector QPS/cost becomes limiting |
| BigQuery + GCS for knowledge version ledger | **Adopt** — Firestore `knowledgeVersions` first; stream/export to BigQuery when extension wired |
| Tier 1 overwrite requires staff HITL | **Adopt** |
| Partner portal UI | **Defer** — webhook/schema reserved (`partnerId`) |
| Full ISO certification programme | **Backlog** — this doc builds the *system*, not the audit certificate |

---

## 1. Information categorisation & update matrix

| ISO tier | Category | Data types & partner links | Update / review frequency | Update mechanism | Staff review trigger (HITL) |
| --- | --- | --- | --- | --- | --- |
| **Tier 1** | High-risk / regulatory (strict version control) | Visas, Home Office rules, tax thresholds (HMRC, GOV.UK, USCIS), NMC/GMC credentialing | Daily–weekly (gov RSS / Scheduler) | Cloud Scheduler → `watchCorpus` + AI/hash diff vs live URL | **Mandatory on change** — material diff opens `escalations` for Compliance Officer approve before DB overwrite |
| **Tier 2** | Medium-risk / commercial (partner SLAs) | Partner pricing, logistics, flight averages, housing deposits, banking (e.g. Monzo), verified lawyers, recruiters | Monthly–quarterly (or partner API) | Partner webhook / monthly ping of public pricing | **Exception only** — SLA breach, API fail, or pricing jump **>15%** |
| **Tier 3** | Low-risk / evergreen (community guidance) | CV templates, cultural guides, NHS registration steps, survival tips, timelines | Bi-annually–annually | Community feedback + Journey harvest → `communityWisdom` | **Quarterly audit** — staff review top 50 most-accessed evergreen guides every 90 days |

### Owner & control fields (every live doc)

| Field | ISO purpose |
| --- | --- |
| `documentId` | Stable control id (usually Firestore doc id) |
| `isoTier` | `1` \| `2` \| `3` |
| `versionNumber` | Monotonic integer on each approved overwrite |
| `ownerId` | Staff uid or system role (`system:corpus-seed`, `system:watcher`) |
| `approvedBy` | Staff uid or `system` after HITL gate |
| `lastVerifiedAt` | Last successful verify / approve |
| `nextReviewDate` | Derived from tier review cycle |
| `sourceUrl` / `sourceDomain` | Citation + allowlist membership |
| `contentHash` | Diff target for watcher |
| `status` | `active` \| `pending_review` \| `quarantined` \| `stale` |
| `volatilityTtlDays` | Gate for two-speed live Search (aligned to tier) |

### Collection mapping

| Tier | Primary store | Notes |
| --- | --- | --- |
| 1 | `verifiedRules` (structured) + `ragCorpus` (narrative) | Prefer structured rules for fees/thresholds |
| 2 | `verifiedRules` with `partnerId` | Partner webhook upserts later |
| 3 | `communityWisdom` (+ evergreen `ragCorpus`) | Never overrides quarantined Tier 1 |

---

## 2. Google Cloud architecture (cost & compliance)

```mermaid
flowchart LR
  Scheduler[Cloud_Scheduler]
  Watch[watchCorpus]
  Live[Firestore_live_KB]
  Vec[Retrieve_tag_text]
  Rag[ragChat]
  Arch[knowledgeVersions]
  BQ[BigQuery_GCS_archive]
  Hitl[escalations_HITL]

  Scheduler --> Watch
  Watch -->|bump_or_flag| Live
  Watch -->|material_Tier1| Hitl
  Live --> Vec
  Vec --> Rag
  Live -->|on_overwrite| Arch
  Arch --> BQ
```

1. **Cloud Firestore (live knowledge graph)** — only **approved** `active` documents ground answers.
2. **Retrieval engine** — Vertex `text-embedding-004` + Firestore vector `findNearest` on `ragCorpus`, with tag fallback. Matching Engine deferred until QPS demands it.
3. **ISO audit archive** — on overwrite, prior approved snapshot → `knowledgeVersions/{id}` with `validFrom` / `validTo` / `archivedAt`. Stream/export to BigQuery + GCS for “what did the AI know on date X?” queries.
4. **Two-speed gate** — unchanged: fresh internal hit → **no** Google Search; miss/TTL → allowlisted grounding only. See [ai-verification-cache.md](./ai-verification-cache.md).

---

## 3. AI communication & prompt routing (`ragChat`)

### Step 1 — Pre-flight knowledge fetch

`CompanionRouter` still supplies the Agency/General **hint**. Before generation:

1. Intent tags from the user message.
2. `retrieveSources` (+ wisdom for community/journey).
3. If any fresh **Tier 1** hit: inject `lastVerifiedAt`, `sourceUrl`, `documentId`, `versionNumber` into the system prompt as an **ISO control block**.

### Step 2 — Persona-specific delivery

| Surface / persona | Delivery |
| --- | --- |
| `community` + General | Answer from retrieved docs; Tier 1 appends ISO disclaimer (“According to {domain} rules verified on {date}…”). |
| `community` + Agency | Prefer Tier 2 partner facts + logistical steps + verified partner links. |
| `journey` companion | Same facts; format as actionable micro-task; set `extract.autofillText` for the open Journey form (no fluff). |

### Step 3 — Hallucination guardrail

1. No highly relevant **fresh** internal doc → allowlisted Vertex grounding only (`.gov.uk`, `.nhs.uk`, allowlist partners, etc.).
2. Grounding also fails or confidence low → **HITL**: `create_escalation`, tell the user an adviser is reviewing; **do not invent** regulatory numbers.

---

## 4. HITL & approval workflow

| Event | Action |
| --- | --- |
| Tier 1 material contentHash change | The last approved text stays `status: active` (so chat keeps using it); the change is held in `pendingContentHash` / `pendingSummary` with `reviewState: pending`; escalation `corpus_change_tier1` with plain-English change summary; Admin **Knowledge reviews** → Approve (clears `reviewState`) or Leave for now; **no** live overwrite until staff approve. Earlier versions set `status: pending_review`, which dropped the source from chat — `scripts/migrateReviewState.js` repairs those. Tier 2 price jumps still use `pending_review` on purpose: the new value must not go live |
| Tier 2 price delta >15% | Escalation `partner_price_jump`; keep prior approved value live |
| Tier 3 quarterly top-50 | Ops checklist / Admin banner (manual) |
| Chat personalised advice / distress | Existing freeze + escalation (unchanged) |

Staff approval (Admin / Compliance) sets `approvedBy`, bumps `versionNumber`, archives prior snapshot, sets `status: active`, refreshes `lastVerifiedAt` / `nextReviewDate`.

---

Chat topic taxonomy and linked Journey task copy: [chat-tagging.md](./chat-tagging.md) · [journey-curriculum.md](./journey-curriculum.md) (visa/tax task copy is Tier 1).

## 5. Mapping to code

| Surface | Role |
| --- | --- |
| `functions/lib/documentControl.js` | Tier defaults, review dates, approve/quarantine, archive helper |
| `functions/lib/corpus.js` | Retrieval + ISO metadata on chunks; exclude pending/quarantined |
| `functions/lib/corpusWatcher.js` | Scheduler job: fetch → hash → bump or HITL |
| `functions/lib/vertexAgent.js` | ISO control block + surface formatting + no-guess rule |
| `functions/index.js` `ragChat` / `watchCorpus` | Pre-flight, gap HITL, schedule export |
| `functions/lib/topicResearch.js` | Staff-only AI research briefs per chat topic, renewed on the ISO cycles ([topic-research.md](./topic-research.md)) |
| `functions/scripts/seedRagCorpus.js` | Seed with ISO fields |
| `knowledgeVersions` | Immutable prior versions |
| Flutter `RagClient` | Surface `documentControl` / `autofillText` when present |

## Done when

- [x] Tier matrix + owner/review/HITL published
- [x] Live vs archive split documented (Firestore first; BigQuery follow-up)
- [x] ragChat pre-flight / persona / guardrail specified
- [x] Linked from architecture + ops + two-speed design
