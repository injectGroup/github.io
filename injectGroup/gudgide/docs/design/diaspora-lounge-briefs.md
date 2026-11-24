# Diaspora Lounge briefs (App Store gate)

**Product:** gudgide Community  
**Status:** Adopted (v1)  
**HLD parent:** [../architecture.md](../architecture.md)  
**Companions:** [chat-macro-phases.md](./chat-macro-phases.md) · [chat-unread-and-refresh.md](./chat-unread-and-refresh.md) · [reporting-and-risk.md](./reporting-and-risk.md)

## Decision

Staff compose shared **diaspora discussion briefs**. After human approve + schedule, Cloud Functions dual-write the **identical** body into `uk_general` and `ng_general` as `gudgide AI` messages (`messageKind: diaspora_brief`). Members discuss in-thread; `@gudgide` follow-ups use the existing credit path. The brief itself is a system broadcast (no AI credit charge).

### Editorial test

> Would a Nigerian in London **and** a Brit planning Nigeria both have a reason to talk about this?

If only one corridor cares, **reject for Lounge**. Corridor-only stories are out of scope for v1 (no Journey-room news in this ship).

### Cadence

Mon / Wed / Fri target window **08:00 UTC** (morning for UK and NG). Staff may schedule fewer; do not exceed ~3/week without a later telemetry decision. No RSS / auto-ingest.

## App Store mapping

| Need | How v1 meets it |
| --- | --- |
| Apple 1.2 — AI / UGC reportable | Existing **Report this reply** on `fromAi` Lounge bubbles |
| Clear AI labeling | Nametag **gudgide AI** + **Brief** chip; not peer UGC |
| Human before publish | Admin approve → `status: approved` → scheduler publishes |
| Sources + not legal advice | Citations on message; publisher appends disclaimer footer |
| Unpublish | Staff withdraw soft-hides both room copies via `contentId` |
| No inbox spam | Chat tab unread only — never Profile notification on publish |

## Data

Collection `diasporaBriefings/{contentId}` — draft → approved → published | withdrawn.  
Lounge messages carry `messageKind`, `contentId`, `citations`, idempotent `clientId: brief-{contentId}-{roomId}`.

## Explicit non-goals

RSS ingest · sticky strip · email digest · FCM for briefs · Journey corridor briefs · fake peer engagement bots
