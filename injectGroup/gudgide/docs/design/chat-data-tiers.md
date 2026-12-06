# Community chat — three-tier data architecture

**Product:** gudgide Community  
**Status:** Design approved (cost-aware platform pack)  
**HLD parent:** [../architecture.md](../architecture.md)  
**Companion:** [ai-verification-cache.md](./ai-verification-cache.md) · [keyword-analytics.md](./keyword-analytics.md)

## Goal

Run a **high-volume diaspora group chat** without WhatsApp-style empty history for new members, without forever-scroll Firestore bills, and without dumping years of noise into the AI context window.

Users in busy rooms read the **last few weeks** or **search / ask AI**. Lifetime retention lives in cheap archive tiers for legal, T&S, and keyword analytics.

## Team decisions (adopt / cut)

| Idea | Decision |
| --- | --- |
| Live scroll ~30 days in Firestore + TTL | **Adopt** |
| BigQuery stream for lifetime search / analytics / legal | **Adopt** |
| GCS retention-locked (WORM) archive | **Adopt; Bucket Lock after DPIA** |
| AlloyDB vector DB | **Reject for now** — Firestore vector fields |
| Drift / Isar local SQLite | **Defer** — Firestore offline persistence first |
| Corridor + topic room sharding | **Adopt** — live UX: [chat-macro-phases.md](./chat-macro-phases.md) (Community Lounge Free + 3 Journey phases per corridor; visas/housing/healthcare soft-disabled) |
| Soft-delete only | **Adopt** |
| On-device media compress + EXIF strip | **Adopt** — Flutter SDK / official `image_picker` only (no third-party compress packages) |

```mermaid
flowchart TB
  subgraph tier1 [Tier1_LiveChat]
    Flutter[Flutter_cache_first]
    FS[Firestore_30d_messages]
    Flutter --> FS
  end
  subgraph tier2 [Tier2_Archive]
    BQ[BigQuery_stream]
    GCS[GCS_retention_archive]
    FS -->|Extension_or_trigger| BQ
    BQ -->|nightly_export| GCS
  end
  subgraph tier3 [Tier3_Wisdom]
    Emb[communityWisdom_vectors]
    FS -->|async_distill| Emb
  end
  BQ --> Admin[Admin_keyword_analytics]
  Emb --> AI[ragChat_retrieval]
```

---

## Tier 1 — Live room (Firestore + Flutter cache)

### Rooms (sharded)

Collection: `chatRooms/{roomId}`

| Field | Type | Notes |
| --- | --- | --- |
| `corridor` | `NG` \| `UK` | Never one global mega-room |
| `topic` | string | Lounge: `general`; Journey: equals `macroPhase` (`launchpad` \| `arrival` \| `wealth`) |
| `macroPhase` | string | `general` \| `launchpad` \| `arrival` \| `wealth` |
| `kind` | string | `lounge` \| `journey` |
| `stageMin` / `stageMax` | int | Inclusive stage bounds for access + routing |
| `title` | string | Display name |
| `memberPolicy` | string | `identity100` (MVP) |
| `educationOnly` | bool | `true` on wealth rooms (Stages 6–7 compliance) |
| `createdAt` | timestamp | |
| `active` | bool | Soft-disable room without deleting history (Lounge kill switch) |

**Seed rooms (live):** `uk_general`, `ng_general` (Community Lounge, Free+Plus), plus `uk_launchpad`, `uk_arrival`, `uk_wealth`, `ng_launchpad`, `ng_arrival`, `ng_wealth` (Plus). See [chat-macro-phases.md](./chat-macro-phases.md). Legacy topic ids (`uk_visas`, `uk_housing`, `uk_healthcare`) remain `active: false`.

### Messages

Path: `chatRooms/{roomId}/messages/{messageId}`

| Field | Type | Notes |
| --- | --- | --- |
| `authorId` | string | Must equal Auth uid on create |
| `text` | string | Plain text; empty only if media-only |
| `createdAt` | timestamp | Server time preferred |
| `editedAt` | timestamp? | |
| `status` | `active` \| `deleted` \| `hidden` | Soft-delete / T&S hide |
| `moderation` | map? | Flag reason, reviewer, at |
| `media` | array? | `{ storagePath, contentType, bytes, width?, height? }` |
| `clientId` | string | Client idempotency key |
| `expireAt` | timestamp | `createdAt + 30 days` — Firestore TTL field |
| `corridor` | string | Denormalised for analytics joins |
| `topic` | string | Denormalised from room |
| `messageKind` | string? | Server: `diaspora_brief` etc. Client allowlist: `milestone` (Journey stage-win roots) |
| `contentId` | string? | Diaspora brief id, or Journey `stageId` for milestones |
| `threadRootId` | string? | When set, message is a one-level thread reply (hidden from main timeline) |
| `replyCount` | number | Functions-owned count of thread replies on roots; clients may only seed `0` |

**Rules**

- Soft-delete only in product path (`status` update). Do **not** hard-delete messages from the app or staff “delete” UX — BigQuery must retain the event + original text.
- Pagination: `orderBy(createdAt desc).limit(30)` + `startAfterDocument`.
- Scroll cap: seamless infinite scroll within ~**30 days** or ~**5,000** messages per room, whichever binds first. Older content → search / AI / admin archive.
- Realtime: after cold load from cache, listen for **new messages since last cursor** only.
- Indexes: composite on `messages` for `status` + `createdAt` where queries filter active-only; `threadRootId` + `createdAt` ascending for thread sheets.
- Client create: `messageKind` omitted or `milestone` only; `replyCount` must be `0` / absent.

### Flutter cost guards

1. Enable **Firestore offline persistence** at app init (no Drift/Isar in v1).
2. Keep a **page cursor cache** in memory (and rely on persistence for reopen); never re-fetch a page the device already holds.
3. Prefer **one active room listener** at a time.
4. Chat media: compress with **Flutter SDK / official `image_picker`** (`maxWidth` / `maxHeight` / `imageQuality`, plus optional `dart:ui` decode-resize-reencode). Target **&lt; 150 KB**. Re-encoding drops EXIF/GPS before Cloud Storage upload. Do **not** add `flutter_image_compress` or other third-party compressors (Google-stack rule). **As-built (v1):** pick → upload under `users/{uid}/chatMedia/{roomId}/…` → stamp `media[{ storagePath, contentType, bytes, downloadUrl, width?, height? }]` on the message (tokenized `downloadUrl` so peers can render without Storage ACL changes). Soft cap `kMaxChatMediaBytes`; max one image per message. Composers: Lounge / Journey / Private AI (`ChatScreen`), Member Private AI, thread sheet.
5. AI context for `ragChat`: continue short sliding window (recent turns) — do **not** load years of room history into the callable.

### As-built

Flutter Chat tab loads `chatRooms/{roomId}/messages` for identity-100 **Plus** users (Lounge + Journey) and Private AI for Free+Plus (live tail + page cache). Free soft-defaults to Private AI and still sees Lounge + Journey tiles (room meta for unread); Plus soft-defaults to Journey home from `activeStageId`. Journey earlier phases stay writable (mentorship); later phases are read-only (aspiration) — enforced in rules + `ragChat` publish. Lounge/Journey write is Plus-only; AI in Lounge only on explicit `@gudgide`. **AI-first Journey rooms:** questions and `@gudgide` call `ragChat` with `roomId`. Async AI audit still corrects peer advice in-thread (keyword-gated). Soft-delete / reaction increments via Admin SDK; `expireAt` set on write (+30d). **Milestone threads:** Journey stage-win shares write `messageKind: milestone` + `contentId` stage id; timeline hides `threadRootId` replies; `ChatThreadSheet` + Functions `replyCount` increment on thread creates.

---

## Tier 2 — Lifetime archive (BigQuery + GCS)

### Stream

- Prefer Firebase Extension **Stream Firestore to BigQuery** on `chatRooms/{roomId}/messages/{messageId}` create/update.
- Fallback: Eventarc / Firestore trigger → Cloud Function mirror if extension constraints block nested paths.
- Soft-deletes and moderation updates become **new/updated rows** (original text retained for audit).

### Immutable legal export

- Nightly job exports BigQuery partitions → `gs://gudgide-chat-archive-…` (Parquet or compressed JSON).
- Document retention period in ops + DPIA.
- **Bucket Lock (retention policy)** enabled only after legal/DPIA sign-off — design the path now; do not lock empty buckets prematurely.

### Admin analytics

- Keyword Layer A remains on Firestore (`keywordHits` / `problemClusters`) at low volume.
- When aggregations get expensive, run the **same KPIs** against BigQuery (unique users / 30d / threshold 20). Dashboard contract unchanged — see [keyword-analytics.md](./keyword-analytics.md).

---

## Tier 3 — Distilled community wisdom (not raw scroll)

Collection: `communityWisdom/{id}`

| Field | Type | Notes |
| --- | --- | --- |
| `messageId` | string | Source message |
| `roomId` | string | |
| `text` | string | Distilled / cleaned advice snippet |
| `tags` | string[] | Topic / corridor tags |
| `embedding` | vector | Firestore vector field (`text-embedding-004`) |
| `createdAt` | timestamp | |
| `status` | `active` \| `rejected` | |

### Pipeline

1. Async worker on message create (Cloud Function / Cloud Tasks) — **never block chat ACK**.
2. Gemini Flash classifies: chatter vs resolved/verified advice.
3. Advice-worthy → embed → write `communityWisdom`.
4. `ragChat` may retrieve top-k wisdom **plus** official KB; never inject raw multi-year chat into the prompt.

**Shared path with keyword Layer B:** same embedding worker can emit cluster ids for `problemClusters` and wisdom docs — different write targets, one pipeline.

---

## Cost & bill-shock rules (non-negotiable)

1. Shard by corridor/topic — no 50k-user single room.
2. Cache-first pagination; persistence enabled.
3. Soft-delete only; archive via BigQuery.
4. Compress media on device via Flutter SDK / `image_picker` (not third-party compressors); strip EXIF via re-encode.
5. TTL purges hot Firestore after ~30 days; lifetime lives in Tier 2/3.

## Estimated cost posture (design target)

At high volume, hot Firestore stays bounded by TTL + client cache; BigQuery + GCS archive stay in the low tens of dollars; embeddings run async on advice-worthy messages only. Exact numbers depend on DAU — ops will baseline after Tier 1 ships.

## Implementation sequence (coding)

1. Multi-user Tier 1 rooms + soft/listen + soft-delete + moderation/keyword wire
2. Flutter persistence + pagination cache + media compress
3. Firestore TTL on `expireAt`
4. (Parallel AI pack) Two-speed verification — see companion doc
5. BigQuery stream + nightly GCS export
6. Tier 3 wisdom + keyword Layer B shared embeddings

## Done when (design)

- [x] Tier 1/2/3 schemas and Flutter rules documented
- [x] Soft-delete, TTL, sharding, media rules explicit
- [x] AlloyDB / Drift deferred with rationale
- [x] Linked from architecture + SDLC design index

## Setup surface (private)

Members below 100% identity can chat with the AI about finishing their profile. These turns use `surface: "setup"`: they stay on the member's device and server response only (no room, no community transcript for others), do not use free AI credits, and are capped per day. See [`profile-data-policy.md`](profile-data-policy.md#ai-setup-assistant-private-uncredited).
