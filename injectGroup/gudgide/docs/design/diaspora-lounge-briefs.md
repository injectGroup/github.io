# Diaspora Lounge briefs (App Store gate)

**Product:** gudgide Community  
**Status:** Adopted (v2 — AI-managed intake)  
**HLD parent:** [../architecture.md](../architecture.md)  
**Companions:** [chat-macro-phases.md](./chat-macro-phases.md) · [chat-unread-and-refresh.md](./chat-unread-and-refresh.md) · [reporting-and-risk.md](./reporting-and-risk.md) · [topic-research.md](./topic-research.md)

## Decision

The AI **watches** diaspora news and social channels (same trust pattern as Knowledge `watchCorpus`), drafts shared **discussion briefs**, and staff **approve**. After approve, the AI stretches the queue **one brief per calendar day** — next free day at **morning (08:00 UTC)** or **evening (18:00 UTC)** when staff did not set a time. Cloud Functions dual-write the **identical** body into `uk_general` and `ng_general` as `gudgide AI` messages (`messageKind: diaspora_brief`). The publisher posts **at most one** brief every **~20 hours**; extras due in the same batch defer to the next free day. Members discuss in-thread; `@gudgide` follow-ups use the existing credit path. The brief itself is a system broadcast (no AI credit charge).

### Editorial test

> Would a Nigerian in London **and** a Brit planning Nigeria both have a reason to talk about this?

If only one corridor cares, **reject / dismiss for Lounge**. Corridor-only stories are out of scope for v1 (no Journey-room news in this ship).

### Cadence

**One brief per UTC calendar day**, stretched into the future from the approve queue.

| Day type | UTC hour | Intent |
| --- | --- | --- |
| Mon / Wed / Fri | **08:00** morning | UK / NG morning |
| Tue / Thu / Sat / Sun | **18:00** evening | London after-work / NG evening |

If the preferred hour for today has already passed, the same day may still take the other window — never a second brief that day. AI proposes the next free day on draft/approve; staff may override. Publish stagger: **~20 hours** safety net (extras reschedule to the next free day).

## Flow

```mermaid
flowchart LR
  Sched["watchDiasporaBriefChannels (daily 07:00 UTC)"] --> Chan["diasporaBriefChannels"]
  Staff["Admin: Watch now"] --> Run["runDiasporaBriefWatchNow"]
  Chan --> G["Gemini + Google Search"]
  Run --> G
  G --> Draft["diasporaBriefings status=draft origin=ai_watch"]
  Draft --> Admin["Admin → Knowledge → Briefs"]
  Admin -->|Approve| Appr["status=approved + scheduledFor"]
  Admin -->|Dismiss| Dis["status=dismissed"]
  Appr --> Pub["publishDueDiasporaBriefs every 15m"]
  Pub --> Lounge["uk_general + ng_general"]
```

## App Store mapping

| Need | How v2 meets it |
| --- | --- |
| Apple 1.2 — AI / UGC reportable | Existing **Report this reply** on `fromAi` Lounge bubbles |
| Clear AI labeling | Nametag **gudgide AI** + **Brief** chip; not peer UGC |
| Human before publish | Admin approve → `status: approved` → scheduler publishes |
| Sources + not legal advice | Citations on message; publisher appends disclaimer footer |
| Unpublish | Staff withdraw soft-hides both room copies via `contentId` |
| No inbox spam | Chat tab unread only — never Profile notification on publish |

## Data

### `diasporaBriefings/{contentId}`

draft → approved → published | withdrawn | dismissed.

| Field | Meaning |
| --- | --- |
| `origin` | `staff` (manual compose) or `ai_watch` |
| `channelId`, `channelKind` | Which watch channel produced the draft |
| `sourceFingerprint` | Hash of primary URL (dedupe) |
| `proposedScheduledFor` | AI cadence suggestion before approve |
| `scheduledFor`, `scheduleSource` | Final publish time (`staff` / `ai_proposed` / `ai_cadence` / `stagger_defer`) |
| `citations`, `tags`, … | Same as v1 |

Lounge messages carry `messageKind`, `contentId`, `citations`, idempotent `clientId: brief-{contentId}-{roomId}`.

### `diasporaBriefChannels/{id}`

Seeded official/news/social queries plus AI-discovered channels. Tracks `seenUrls`, `lastCheckedAt`, `lastError`. System doc `_watchMeta` holds manual-run cooldown.

## Explicit non-goals

Sticky strip · email digest · FCM for briefs · Journey corridor briefs · fake peer engagement bots · auto-publish without human approve

## Operating it

- Deploy: `firebase deploy --only functions:watchDiasporaBriefChannels,functions:runDiasporaBriefWatchNow,functions:approveDiasporaBrief,functions:rejectDiasporaBriefDraft,functions:publishDueDiasporaBriefs,firestore:rules --project gudgide`
- Cost: up to ~5 grounded Gemini calls/day on the schedule; staff “Watch now” uses up to 3 with a 2-minute cooldown.
- Needs the Functions service account to call Vertex (same as topic research / ragChat).
