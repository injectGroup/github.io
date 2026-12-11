# Journey Path R&D board (JRN-001 §3.5)

**Product:** gudgide Admin Insights  
**Status:** Implemented (research surface)  
**Parents:** [journey-curriculum.md](./journey-curriculum.md) · [admin-intelligence-layer.md](./admin-intelligence-layer.md) · [keyword-analytics.md](./keyword-analytics.md)

## Goal

Automate the **Phased R&D roadmap** from the Journey Path architecture review as a **staff-only research board**, separate from the anonymised Journey insights feed. Gate funnel metrics until a minimum unique Journey cohort exists so early noise does not drive product decisions.

## Decision (scope)

| Build now | Do **not** build in this card |
| --- | --- |
| Admin **Insights → Journey R&D** module | Member **Between Stages** UI rewrite |
| Seeded phases 0–3 + ordered risks + kill criteria | Riverpod / freezed Journey rewrite |
| Weekly + on-demand rollup with **min 20** unique `journeys/{uid}` | Proof tiers / Cloud DLP / SelfAttested |
| Staff status + notes on phases/risks | FCM for routine reminders |
| Ask Insights tool `read_journey_rd` | BigQuery `journey_funnel` tables (tracked as Phase 1 work) |

Member Journey stays on the existing Flutter + Functions stack. Phase delivery work is **tracked** here and shipped as separate cards when Phase 0 metrics clear retention risk.

## Minimum cohort

| Rule | Value |
| --- | --- |
| Threshold | **20 unique Journey members** (`journeys/{uid}` docs scanned) |
| Aligns with | Keyword Build Solution / relocation gap k-anon |
| Below threshold | Board + risks visible; funnel KPIs suppressed with remaining count |
| At/above | Binge-wait estimate, stage mix, arrived count, optional `needsRevision` approx |

## Firestore

| Path | Owner | Shape |
| --- | --- | --- |
| `journeyRd/board` | Functions seed; staff status via callable | phases[], risks[], minUniqueUsers, documentId `JRN-001` |
| `journeyRd/metrics` | Functions rollup only | gated aggregates — no user ids |

Rules: staff read; client write denied.

## Callables / jobs

| Export | Who | Purpose |
| --- | --- | --- |
| `refreshJourneyRdMetrics` | Schedule Mon 07:00 UTC | Rollup |
| `refreshJourneyRdMetricsNow` | Staff | Manual refresh |
| `updateJourneyRdItem` | Staff | phase/risk status + note |
| `readJourneyRdBoard` | Staff | Ensure seed + snapshot |
| `read_journey_rd` | Ask Insights tool | Same snapshot for the analyst |

## Binge-wait heuristic (Phase 0 signal)

Pre-arrival members whose Stage 1–3 UI looks cleared/parked (`activeStageId` in stage-1..3, completed/parked patterns) **without** `arrivedAt`. This estimates the retention-risk cohort between in-app completion and real-world latency — not a punishment score.

## UI

Admin console → **Insights** → module **Journey R&D** (`admin.insights.journey_rd`).  
**Insights → Journey** remains the existing anonymised `journeyInsights` browser.

## Related code

- `functions/lib/journeyRd.js`
- `lib/features/admin/journey_rd_panel.dart`
- `lib/services/journey_rd_service.dart`
