# Community trust & dual-axis gamification

**Product:** gudgide Community  
**Status:** Implemented (MVP) — Tier 1 rooms + reactions + AI audit + Player Card + tier unlocks shipped; BigQuery archive / corpus watcher remain separate board items  
**HLD parent:** [../architecture.md](../architecture.md)  
**Governing standard (policy):** [gudgide-gamification-standard.md](./gudgide-gamification-standard.md) (GDS-001) — MUST / MUST NOT, metrics, as-built vs remaining  
**Badge visual niche:** [badges-of-honour.md](./badges-of-honour.md) (GDS-BADGE-001) — Relocation toolkit clay icons; unique shelf motifs  
**Companions:** [chat-data-tiers.md](./chat-data-tiers.md) · [ai-verification-cache.md](./ai-verification-cache.md) · [journey-curriculum.md](./journey-curriculum.md) · [moderation-strikes.md](./moderation-strikes.md)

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
| Public Trust floor at 50% | **Reject** — new helpers see **Building** until evidence |
| Profile / documents / Journey stages feed Trust % | **Reject** — category error; compliance ≠ advice quality |
| Task `badgeOnVerify` stickers on Progress Card shelf | **Cut** — shelf = stage medals + lifetime only |
| Stage congrats snackbar-as-hero | **Replace** — milestone congrats sheet + Progress Card + share CTA |
| Full reputation volume/accuracy/topic Gold ladder | **Defer** — after peer reactions + AI audit (`gudgide-reputation-milestone-ladder`) |
| Hard retune of Silver/Gold/Sovereign thresholds | **Defer** — after 4–6 weeks telemetry (`gudgide-reputation-tier-retune`) |

## Lean redesign (Nov 2026) — three meters

| Meter | Job | Starts at | Visible where | What moves it |
| --- | --- | --- | --- | --- |
| **Profile readiness** | Gate chat / Discover / legal posture | 0 → 100 | Private Profile only; never on chat nametag as “Trust” | Profile fields, verification steps (`identityLevel`) |
| **Journey credibility** | “I have walked this path” | Empty shelf | Progress Card (private by default; shareable per stage win) | Stage completion medals + rare lifetime Journey milestones |
| **Community trust** | “Peers and AI say this help is sound” | **Building** until evidence; then numeric | Chat nametag + Progress Card / public profile | Peer helpfuls, AI-audited accuracy; strikes as penalty |

**Copy rule:** “Trust” in chat means verified community help. Never use Trust for profile completeness — label that **Profile readiness** or verification progress.

### Building threshold & earned curve

```
evidenceReady = helpfulCount >= 5 OR aiVerifiedCount >= 2
display       = evidenceReady ? format(N.N%) : "Building"
earned        = slow curve from peer + AI (starts near 0, not 50); cap 99
trustScore    = strikes == 0 ? earned : max(10, earned − 10 × strikes)
```

Exact helpers: `trustScoreFor`, `trustEvidenceReady`, `formatTrustDisplay` in `lib/services/reputation_scoring.dart` (mirrored in `functions/lib/reputation.js`).

**Does not feed Community Trust:** legal name, photo, address, Workspace documents, Journey stage completion.

### Journey shelf vs task feedback

| Layer | Examples | Celebration / UI |
| --- | --- | --- |
| Task checkmarks | Catalog `badgeOnVerify` strings | In-stage chip / history — **not** Progress Card shelf |
| Stage medals (~7) | One medal per stage complete | Congrats sheet + Progress Card deep link + optional share |
| Lifetime Journey | Trailblazer, Visa Veteran, First 90 / 1 year (when defined) | Congrats + rarer art; shelf-eligible |

### Reputation milestones (backlog)

Celebrate volume/accuracy milestones only (not every helpful). Topic Gold and Top 1% stay gated on corridor density (N≥100 for Top 1%). Tier thresholds stay **50 / 250 / 1000** until telemetry; hypothesis ~150 / 750 / 2500 is not a ship requirement.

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

Awarded when a user completes Journey stages / backfills history (existing `_awardBadge` path).

| Example | Trigger | Shelf? |
| --- | --- | --- |
| Stage medals (Stages 1–7) | Stage complete | **Yes** |
| Visa Veteran / Trailblazer | Veteran backfill complete | **Yes** |
| First 90 Days / 1 year on Journey | Future lifetime milestones | **Yes** |
| Task labels (`badgeOnVerify`) | Task verify | **No** — in-stage only |

**Purpose:** Baseline credibility. When a Visa Veteran speaks, newbies listen.

**Storage (as-built):** `journeys/{uid}.badges: string[]` (may still record task labels for history).  
**Progress Card / Journey Badges shelf:** filter via `isJourneyShelfMedal` / `shelfJourneyBadges` — stage + lifetime only.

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

Visible **Community Trust** — label **Building** until evidence threshold, then a percentage (e.g. 72.4%). Help and AI audits only ever raise earned trust or leave it alone; **moderation strikes** are the one thing that lowers it. Lean formula (Nov 2026):

```
evidenceReady = helpfulCount >= 5 OR aiVerifiedCount >= 2
earned        = slow peer + AI curve from ~0 (not 50); hard cap 99
trustScore    = strikes == 0 ? earned : max(10, earned − 10 × strikes)
UI            = evidenceReady ? "N.N%" : "Building"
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
| Badges of honour | Auto collection of stage/lifetime Journey + reputation medals as **distinct 3D relocation-toolkit sticker kits** (shape + motif + mark). Visible to owner and visitors. No pin UX. See [badges-of-honour.md](./badges-of-honour.md). |
| Tier label | Silver Contributor / Gold Guide / Sovereign Advisor |

Honour ids (compat field): `users/{uid}.pinnedBadgeIds: string[≤24]` — full collection synced from Journey shelf medals (not a 3-pin shelf).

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
| `trustScore` | number | Earned 0–99 (Building in UI until evidence); floor 10 while strikes on record |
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
| `pinnedBadgeIds` | `string[]` max 24 | Badges of honour collection (compat field name) |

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

Policy-level **as-built vs remaining** matrix: [GDS-001 §10](./gudgide-gamification-standard.md#10-as-built-vs-remaining-rollout).

| Phase | Slice | Status |
| --- | --- | --- |
| 0 | This design + architecture index | Done |
| 1 | Dual-axis model + scoring helpers + user reputation fields | **As-built** |
| 2 | Player Card UI (Journey badges + empty reputation) | **As-built** |
| 3 | Tier 1 multi-user chat | **As-built** |
| 4 | Two-speed AI verification | **As-built** (keep hardening) |
| 5 | Nametag + peer reactions | **As-built** |
| 6 | AI audit loop | **As-built** |
| 7 | Live tier unlocks + Sovereign listing | **As-built (gated)** — advisors flag; payouts deferred |

Policy matrix: [GDS-001 §10](./gudgide-gamification-standard.md#10-as-built-vs-remaining-rollout).

---

## Risks / watch-outs

- Shipping reactions on session-local chat would fake multi-user behaviour — **do not**.
- AI endorsement spam: rate-limit visible notes (e.g. ≤1 endorsement per author per hour per room).
- Percentile badges need enough active users; gate “Top 1%” until N≥100 advisors in corridor.
- Sovereign paid services need T&S + identity 100 + partner TOS before live money.
