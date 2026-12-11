# Admin Intelligence Layer (GIL-001 adapted)

**Product:** gudgide Admin  
**Status:** Implemented (Phases 0–3 foundations)  
**Parents:** [keyword-analytics.md](./keyword-analytics.md) · [chat-data-tiers.md](./chat-data-tiers.md) · [../architecture.md](../architecture.md)

## Goal

Add a **staff-only Ask Insights** analyst over existing closed-loop signals (`problemClusters`, `journeyInsights`, safety flags, community wisdom) and close the **developer Build Solution loop** (threshold → Yuzu card → ship → prove). Stay on the Google stack already in use: Firebase Functions + `@google/genai` Vertex agent, Firestore ops, BigQuery analytics.

## Decisions (vs original GIL-001 draft)

| Choice | Decision |
| --- | --- |
| Orchestrator | Extend `ragChat` with surface `staff_insights` via `runVertexAgent` — **not** Genkit Dart |
| Flutter | Existing StatefulWidget Admin shell — **not** Riverpod/freezed rewrite |
| Retrieval | Firestore vector / text wisdom — **not** Vertex AI Search day-1 |
| NL→SQL | Verified BigQuery SQL templates first; Conversational Analytics API later |
| Writes | Agent is **read-only**; humans mark clusters and create Yuzu cards |

## Reuse audit

- [`functions/lib/vertexAgent.js`](../../functions/lib/vertexAgent.js) — tool loop, staff_ops pattern  
- [`lib/features/admin/staff_guide_conversation.dart`](../../lib/features/admin/staff_guide_conversation.dart) — conversation UI  
- [`functions/lib/keywordLayerA.js`](../../functions/lib/keywordLayerA.js) — Layer A clusters  
- [`functions/lib/knowledgeArchive.js`](../../functions/lib/knowledgeArchive.js) — BQ insert pattern  
- [`functions/lib/corpus.js`](../../functions/lib/corpus.js) — `retrieveCommunityWisdom` / `retrieveSources`

## Centralization

| Concern | Home |
| --- | --- |
| Insights read tools | `functions/lib/staffInsightsTools.js` |
| Agent session analytics | `functions/lib/adminAgentAnalytics.js` |
| Chat → BigQuery stream | `functions/lib/chatBqStream.js` |
| Verified analytics SQL | `functions/lib/verifiedAnalyticsQueries.js` |
| Layer B emerging themes | `functions/lib/keywordLayerB.js` |
| Relocation k-anon rollups | `functions/lib/relocationGapAgg.js` |
| Weekly journey enrichment | `functions/lib/journeyEnrichment.js` |
| Journey R&D board / rollup | `functions/lib/journeyRd.js` · [journey-rd-roadmap.md](./journey-rd-roadmap.md) |
| Ask Insights UI | `lib/features/admin/ask_insights_panel.dart` |
| Feature flag | `FeatureFlags.adminAskInsights` + `ADMIN_ASK_INSIGHTS_ENABLED` |

## Tools (`staff_insights`)

All ops tools are **read-only**. Proposals are structured JSON in the model reply for the UI to render — not Firestore writes.

| Tool | Backing |
| --- | --- |
| `read_problem_clusters` | Firestore `problemClusters` |
| `read_safety_flags` | Firestore `moderationFlags` (open) |
| `read_journey_insights` | Firestore `journeyInsights` (no raw PII fields) |
| `read_journey_rd` | Firestore `journeyRd/board` + gated `journeyRd/metrics` (JRN-001 §3.5; ≥20 unique journeys) |
| `retrieve_sources` | Existing corpus + wisdom |
| `query_analytics_verified` | Allowlisted BigQuery SQL |
| `get_relocation_gap_aggregate` | BQ / Firestore `relocationGapAgg` (k≥20) |
| `list_emerging_signals` | `emergingSignals` from Layer B job |
| `propose_build_spec` | Structured draft only |
| `propose_knowledge_review` | Structured draft only |

## Hard rules (system instruction)

1. Cite before you recommend.  
2. Never invent household/PII; relocation is aggregate-only.  
3. North-star: ready to build at **20 unique / 30 days** (except safety thr=1).  
4. Proposals are drafts — never imply an action executed.  
5. Surface open safety flags before product recommendations.

## Developer build loop

1. **Discover** — Keywords `ready_to_build` or Ask Insights.  
2. **Spec** — Export cluster / copy proposal → human Yuzu `[REQ]` / impl card citing `clusterId`, uniqueCount, quotes, corridor, Journey task ids.  
3. **Decide** — Knowledge-only HITL vs engineering feature.  
4. **Build** — Mark cluster `in_progress`; store `yuzuTaskId` / `roadmapNote`.  
5. **Ship** — Mark `shipped` + optional `shippedRelease`.  
6. **Prove** — Watch unique mentions next 30d.

Agent must **not** create Yuzu tickets or mark `shipped`.

## Data ownership

| Store | Owns |
| --- | --- |
| Firestore | Operational queues, cluster status, session docs |
| BigQuery `gudgide_analytics` | Chat message stream, admin agent turns, relocation gap agg |
| Firestore vectors | `ragCorpus` / future wisdom embeddings |

## Phases

- **0** — Ask Insights + clusters/journey/retrieve tools (feature-flagged)  
- **1** — Safety tool, session logging, chat BQ stream  
- **2** — Proposals, feedback, verified SQL, Build Solution eng fields  
- **3** — Layer B, k-anon relocation, weekly journey enrichment  

## Security

- `requireStaffUid` + `insights` privilege (or superAdmin)  
- No raw `users/{uid}.relocationProfile` for the agent  
- Staff surfaces skip AI credit burn (same as `staff_ops`)  
- App Check enforce deferred to existing App Check programme  

## Non-goals

Genkit Dart; Riverpod admin rewrite; agent Firestore writes; auto Yuzu tickets; single health score; real-time semantic clustering of every message; Vertex AI Search until Firestore+BQ prove insufficient.
