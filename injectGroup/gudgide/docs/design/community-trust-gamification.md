# Community trust & dual-axis gamification

**Product:** gudgide Community  
**Status:** Implemented (MVP) — Tier 1 rooms + reactions + AI audit + Player Card + tier unlocks shipped; BigQuery archive / corpus watcher remain separate board items  
**HLD parent:** [../architecture.md](../architecture.md)  
**Companions:** [chat-data-tiers.md](./chat-data-tiers.md) · [ai-verification-cache.md](./ai-verification-cache.md) · [journey-curriculum.md](./journey-curriculum.md)

## Goal

Build a **self-sustaining support ecosystem** where status, utility, and eventual monetization make diaspora experts keep answering in group chat — so Gudgide’s internal team is not the bottleneck.

Gamification must go beyond meaningless points: separate **Journey credibility** from **help-others reputation**, reward accuracy heavily, neutralize mistakes gently (no negative points), and unlock tangible platform powers at higher tiers.

## Team decisions (adopt / cut / defer)

| Idea | Decision |
| --- | --- |
| Dual-axis badges (Journey vs Reputation) | **Adopt** |
| Peer Helpful / Verified reactions (+1 each) | **Adopt** — after Tier 1 multi-user chat |
| AI audit via Vertex Gemini Flash (+5 / +0, polite correction) | **Adopt** — after Tier 1 chat + two-speed verification |
| Negative reputation / downvote | **Reject** — causes contribution anxiety |
| Moderation strikes lower Trust Score (not points or tier) | **Adopt** — rule-breaking only, never answer accuracy; see [moderation-strikes.md](./moderation-strikes.md) |
| Chat nametag + Trust Score (rises with help; only strikes lower it) | **Adopt** |
| Profile Player Card (ring, impact, pin 3) | **Adopt** — Journey axis first |
| Silver / Gold / Sovereign unlocks | **Adopt** |
| Live 10% mentorship payouts | **Defer** — listing + interest capture first; payments cut later |
| AlloyDB / external gamification SaaS | **Reject** — Firestore + existing Functions |

## Hard dependencies (do not skip)

| Dependency | Board task | Why |
| --- | --- | --- |
| Multi-user Tier 1 `chatRooms` | `task-1794658128875` | Peer votes, nametags, AI notes need real multi-author messages. Today Chat is session-local AI transcript. |
| Two-speed AI verification | `task-1794658153440` | AI audit must cross-check `verifiedRules` / `ragCorpus` with volatility TTL + allowlisted sources. |
| Journey Axis A badges | Journey curriculum (shipping) | Milestone badges (`Visa Veteran`, stage completes) already award on `journeys/{uid}.badges`. |

**Unblocked now:** design, dual-axis model, reputation schema, Player Card UI shell, pure scoring helpers, tier threshold config.

**Blocked until deps ship:** chat reactions, AI audit loop, nametag on live rooms, meaningful Gold/Sovereign unlocks driven by accrued reputation.

```mermaid
flowchart LR
  subgraph unblocked [Unblocked_now]
    Design[Design_doc]
    Schema[Reputation_schema]
    PlayerCard[Player_Card_UI]
  end
  subgraph deps [Hard_deps]
    Tier1[Tier1_chatRooms]
    AIGate[Two_speed_AI_gate]
  end
  subgraph blocked [Blocked_slices]
    React[Peer_reactions]
    Audit[AI_audit_loop]
    Name[Chat_nametag]
    Tiers[Live_tier_unlocks]
  end
  Design --> Schema --> PlayerCard
  Tier1 --> React --> Name
  Tier1 --> Audit
  AIGate --> Audit
  Schema --> React
  Schema --> Audit
  Audit --> Tiers
  React --> Tiers
```

---

## 1. Dual-axis badge system

### Axis A — Journey milestones (“I Did It”)

Awarded automatically when a user completes Journey stages / backfills history (existing `_awardBadge` path).

| Example | Trigger |
| --- | --- |
| Journey started / stage completes | Task verify / stage complete |
| CAS Secured / Credentials planned | Catalog `badgeOnVerify` |
| Visa Veteran / Trailblazer | Veteran backfill complete |
| First 90 Days Survived | Future stage milestone |

**Purpose:** Baseline credibility. When a Visa Veteran speaks, newbies listen.

**Storage (as-built):** `journeys/{uid}.badges: string[]`  
**Target:** Keep awarding here; expose via dual-axis catalog as `axis: journey`.

### Axis B — Reputation & Trust (“I Help Others”)

Earned from peer reactions + AI verification in general/topic chat.

| Example | Trigger |
| --- | --- |
| Housing Sage / NMC Exam Guide | Topic-tagged high helpful + AI-verified clusters |
| Top 1% / Top 5% Contributor | Percentile over rolling window |
| Level N Guide | Derived from reputation points / tier |

**Purpose:** Long-term engagement after relocation success.

**Storage:** `users/{uid}.reputation` public snapshot + optional `reputationEvents/{id}` audit log (Functions-only write).

---

## 2. AI & peer-reviewed trust engine

### Principles

1. **Reward accuracy heavily.**
2. **Never punish** outdated/wrong advice with negative points (award **0**).
3. **Correct politely** in-thread with source link.
4. Peer votes are additive; AI is the quality amplifier.

### Peer vote

When User A answers in a room, peers can tap **Helpful** or **Verified** (one reaction type per user per message; both allowed as distinct types if product wants — MVP: one of either, +1 once).

| Event | Points |
| --- | --- |
| Peer Helpful or Verified | **+1** Reputation Point |
| Self-reaction | **Forbidden** (rules + Function) |

Path (target): `chatRooms/{roomId}/messages/{messageId}/reactions/{reactorUid}`  
Fields: `type: helpful|verified`, `createdAt`.

### AI audit (Gemini Flash, async)

Backend monitors answers that look like advice (keyword / length / reply-to heuristics). Cross-references `verifiedRules` / `ragCorpus` (two-speed gate).

| Scenario | Points | Visible behaviour |
| --- | --- | --- |
| Accurate | **+5** | Optional brief endorsement: “AI Note: Spot on… based on [source].” Rate-limit chatter. |
| Inaccurate / outdated | **+0** | Polite inline correction + date + source link. No penalty. |
| High-stakes conflict / low confidence | **+0** | Correction + optional `escalations` quarantine (reuse HITL). |

Invisible field on message (or audit doc): `aiAudit: { accuracyScore: high|conflict|skip, checkedAt, ruleIds[] }`.

### Trust Score

Visible **Community Trust Score** (e.g. 98%). Help and AI audits only ever raise it or leave it alone; **moderation strikes** are the one thing that lowers it. MVP formula:

```
earned     = clamp(50 + f(aiVerifiedCount, helpfulCount, peerPoints), 50, 99.5)
trustScore = strikes == 0 ? earned : max(10, earned − 10 × strikes)
```

Exact curve lives in `lib/services/reputation_scoring.dart` (pure + unit-tested) and `functions/lib/reputation.js`. Never decrease on conflict audits. Strikes follow the three-strike process in [moderation-strikes.md](./moderation-strikes.md).

---

## 3. Profile UI & Gamification Center

### Chat nametag (micro-profile)

On each human message (post Tier 1):

`[Avatar] DisplayName · 🛡️ Level N Guide · 🎖️ Top badge label`

Optional compact Trust Score %. Tap avatar → Player Card.

### Player Card (Gamification Center)

Opened from Profile avatar / nametag tap.

| Element | Behaviour |
| --- | --- |
| Progress ring | Points toward next tier (Silver → Gold → Sovereign) |
| Impact metrics | Helped N members; estimated hours saved; AI-verified accuracy % |
| Badge shelf | Pin up to **3** rarest / favourite badges (Journey or Reputation) |
| Tier label | Silver Contributor / Gold Guide / Sovereign Advisor |

Pinned badges: `users/{uid}.pinnedBadgeIds: string[≤3]`.

---

## 4. Tangible rewards (the hook)

| Tier | Threshold (MVP config) | Unlock |
| --- | --- | --- |
| None / Member | 0 | Baseline |
| **Silver Contributor** | 50 pts | Custom profile themes + priority visibility for own questions |
| **Gold Guide** | 250 pts | Bypass AI queue for **direct HITL ping** on advanced personal issues (premium support in exchange for community work) |
| **Sovereign Advisor** | 1000 pts | **Verified Partner** status; list paid 1:1 mentorship/services on profile; Gudgide **10%** platform cut (payments deferred — listing + interest first) |

Thresholds are config constants — tune after first month of telemetry.

---

## Firestore sketch

### `users/{uid}.reputation` (public-safe nametag snapshot)

| Field | Type | Notes |
| --- | --- | --- |
| `points` | number | Monotonic total |
| `trustScore` | number | 50–99.5 display; 10–89.5 while strikes are on record |
| `strikes` | number | Moderation strikes (0–3); Functions-owned |
| `tier` | string | `member` \| `silver` \| `gold` \| `sovereign` |
| `helpfulCount` | number | Peer reactions received |
| `aiVerifiedCount` | number | High-accuracy audits |
| `helpedMembersEstimate` | number | Derived / approximate |
| `hoursSavedEstimate` | number | Derived / approximate |
| `aiAccuracyPercent` | number | Verified / audited |
| `level` | number | Display level from points |
| `topBadgeId` | string? | Nametag highlight |
| `updatedAt` | timestamp | |

### `users/{uid}` pin shelf

| Field | Type |
| --- | --- |
| `pinnedBadgeIds` | `string[]` max 3 |

### `reputationEvents/{id}` (Admin SDK only)

Append-only: `uid`, `delta`, `reason`, `roomId?`, `messageId?`, `actorUid?`, `createdAt`.

### Message extensions (Tier 1)

| Field | Notes |
| --- | --- |
| `reactions` summary counts | Optional denorm for UI |
| `aiAudit` | accuracy + citation meta |
| `authorNametag` | Optional denorm at send time |

### Rules stance

- Clients may **read** other members' reputation only through `publicProfiles/{uid}` (identity-100, `get` only, server-written). `users/{uid}` stays owner/staff-only — see [public-profile.md](./public-profile.md).
- Clients may **create** own reaction docs; never write `reputation.points` directly.
- Increments only via Cloud Functions.

---

## Phased delivery

| Phase | Slice | Status |
| --- | --- | --- |
| 0 | This design + architecture index | Now |
| 1 | Dual-axis model + scoring helpers + user reputation fields | Now (unblocked) |
| 2 | Player Card UI (Journey badges + empty reputation) | Now (unblocked) |
| 3 | Tier 1 multi-user chat | Existing board — **required** |
| 4 | Two-speed AI verification | Existing board — **required** |
| 5 | Nametag + peer reactions | After 3 |
| 6 | AI audit loop | After 3 + 4 |
| 7 | Live tier unlocks + Sovereign listing | After reputation accrues; payouts later |

---

## Risks / watch-outs

- Shipping reactions on session-local chat would fake multi-user behaviour — **do not**.
- AI endorsement spam: rate-limit visible notes (e.g. ≤1 endorsement per author per hour per room).
- Percentile badges need enough active users; gate “Top 1%” until N≥100 advisors in corridor.
- Sovereign paid services need T&S + identity 100 + partner TOS before live money.
