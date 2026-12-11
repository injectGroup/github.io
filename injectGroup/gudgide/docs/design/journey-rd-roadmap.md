# Journey Path R&D board (JRN-001 §3.5)

**Product:** gudgide Admin Insights + member Journey  
**Status:** Research board + P0–Later product path implemented on the existing stack  
**Parents:** [journey-curriculum.md](./journey-curriculum.md) · [admin-intelligence-layer.md](./admin-intelligence-layer.md) · [keyword-analytics.md](./keyword-analytics.md)

## Goal

Automate the **Phased R&D roadmap** from the Journey Path architecture review as a **staff-only research board**, separate from the anonymised Journey insights feed. Gate funnel metrics until a minimum unique Journey cohort exists so early noise does not drive product decisions.

## Shipped on existing stack (no Riverpod rewrite)

| Area | Status |
| --- | --- |
| Admin **Insights → Journey R&D** | Done |
| Between Stages Overview card + return events | Done (`FeatureFlags.betweenStages`) |
| `stageProgress` denorm on `journeys/{uid}` | Done |
| `scheduledNotices` mirror + app-open reconcile | Done |
| Functions-owned Verified (`finalizeJourneyTaskSubmission`) | Done |
| `journey_funnel` BQ + Ask tool `read_journey_funnel` | Done |
| Revision severity + non-blocking copy | Done |
| Proof tiers + vault upload DLP | Done |
| Self-attest / lifetime medal moments / Tier 2 scaffold | Done (flags) |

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
| `journeys/{uid}.stageProgress` | Client meta + finalize recompute | per-stage completed/total/verificationState |
| `journeys/{uid}/scheduledNotices/{id}` | Client + finalize | durable ACT reminder mirror |
| `journeys/{uid}/events/{id}` | Member create | Between Stages / funnel instrumentation |

Rules: staff read board/metrics; Verified/self_attested promotions Functions-only.

## Callables / jobs

| Export | Who | Purpose |
| --- | --- | --- |
| `refreshJourneyRdMetrics` | Schedule Mon 07:00 UTC | Rollup |
| `refreshJourneyRdMetricsNow` | Staff | Manual refresh |
| `updateJourneyRdItem` | Staff | phase/risk status + note |
| `readJourneyRdBoard` | Staff | Ensure seed + snapshot |
| `read_journey_rd` | Ask Insights tool | Same snapshot for the analyst |
| `finalizeJourneyTaskSubmission` | Member | Audit + write Verified / needs_revision / self_attested |
| `recordJourneyFunnelEvent` | Member | Between Stages / lifetime medal events → BQ |
| `read_journey_funnel` | Ask Insights tool | Stuck-point aggregates (hashed uids) |

## Binge-wait heuristic (Phase 0 signal)

Pre-arrival members whose Stage 1–3 UI looks cleared/parked (`activeStageId` in stage-1..3, completed/parked patterns) **without** `arrivedAt`. This estimates the retention-risk cohort between in-app completion and real-world latency — not a punishment score.

## UI

Admin console → **Insights** → module **Journey R&D** (`admin.insights.journey_rd`).  
Member Journey → **Between Stages** card when in-app work is clear / open ACT exists.

## Related code

- `functions/lib/journeyRd.js`, `journeyFinalize.js`, `journeyFunnelBq.js`, `journeyProofDlp.js`
- `lib/features/admin/journey_rd_panel.dart`
- `lib/features/journey/between_stages.dart`, `journey_proof.dart`, `journey_stage_progress.dart`
- `lib/services/journey_service.dart`, `journey_scheduled_notices.dart`
