# Community chat — Lounge + macro-phase rooms

**Product:** gudgide Community  
**Status:** Adopted (team decision)  
**HLD parent:** [../architecture.md](../architecture.md)  
**Companions:** [chat-data-tiers.md](./chat-data-tiers.md) · [community-trust-gamification.md](./community-trust-gamification.md) · [journey-curriculum.md](./journey-curriculum.md) · [pricing-and-billing.md](./pricing-and-billing.md)

## Decision

**Live topology per corridor:** one **Community Lounge** plus three Journey-aligned macro-phase rooms (Plus to open/post). Free members still **see** those rooms for unread badges, and interact in **Private AI**. Topic rooms (`uk_visas`, `uk_housing`, `uk_healthcare`) stay soft-disabled. Corridor sharding (UK vs NG) remains.

### Why

- Topic rooms fragment the same stage-shaped questions across Visas / Housing / Healthcare.
- One room per Journey stage is too quiet early and forces constant hopping.
- Three Journey phases match anxiety → logistics → wealth dynamics.
- Community Lounge is Plus peer triage (visible to Free for notifications; open/post behind subscribe). Tags stay suggestion-only inside Lounge.
- Free soft-default and writable surface is Private AI.
- Stages 6–7 are `educationOnly` — the wealth room stays education / compliance-framed.

## Canonical rooms

| Room id | Title | Kind | Stages | Entitlement |
| --- | --- | --- | --- | --- |
| `uk_general` / `ng_general` | UK/Nigeria · Community Lounge | lounge | 1–7 | Listed Free (unread meta); Plus open/write |
| `uk_launchpad` / `ng_launchpad` | UK/Nigeria · The Launchpad | journey | 1–3 | Listed Free (unread meta); Plus open/write |
| `uk_arrival` / `ng_arrival` | UK/Nigeria · Arrival & Settlement | journey | 4–5 | Listed Free (unread meta); Plus open/write |
| `uk_wealth` / `ng_wealth` | UK/Nigeria · Diaspora Wealth | journey | 6–7 | Listed Free (unread meta); Plus open/write (`educationOnly`) |
| `pai_{uid}` | Private AI | privateAi | — | Free + Plus interact |

Room document fields (in addition to Tier 1):

| Field | Notes |
| --- | --- |
| `corridor` | `UK` \| `NG` |
| `topic` / `macroPhase` | Lounge: `general`; Journey: `launchpad` \| `arrival` \| `wealth` |
| `kind` | `lounge` \| `journey` |
| `stageMin` / `stageMax` | Inclusive |
| `memberPolicy` | `identity100` |
| `active` | Soft-disable without deleting history (Lounge kill switch) |
| `educationOnly` | `true` on wealth rooms |

## Access matrix

### Community Lounge

Identity-100 members **see** Lounge in the picker with unread badges (room meta). **Plus** required to open the transcript and to write. Soft-default Chat open for Free is **Private AI**. AI in Lounge only via explicit `@gudgide` (Plus monthly credits).

Pinned AI intro is **Lounge-specific** (general corridor chat). Journey rooms keep the stage-aligned welcome + “stay on your stage” rules (`lib/features/chat/community_rules.dart`).

### Journey rooms

Derive from Journey `activeStageId` (fallback: onboarding pin / `stage-1`). Free may see tiles + unread; Plus required to open messages and to write.

| Relation to user’s home phase | Access | Rule of thumb |
| --- | --- | --- |
| Home phase | **Write** (default open room for Plus) | User’s stage ∈ `[stageMin, stageMax]` |
| Earlier phase | **Write** (mentorship) | User’s stage **>** room `stageMax` |
| Later phase | **Read-only** (aspiration) | User’s stage **<** room `stageMin` |

Equivalent Journey write gate: **Plus** and **user stage number ≥ room `stageMin`**.

```mermaid
flowchart LR
  subgraph journey [Journey_activeStage]
    S1to3[Stages_1_3]
    S4to5[Stages_4_5]
    S6to7[Stages_6_7]
  end
  subgraph rooms [Corridor_rooms]
    Lounge[Community_Lounge]
    Launch[Launchpad]
    Arrival[Arrival]
    Wealth[Wealth]
  end
  Free[Free_identity100] -->|see_unread| Lounge
  Free -->|write| PrivateAI[Private_AI]
  Plus[Plus] -->|write| Lounge
  S1to3 -->|home_write| Launch
  S4to5 -->|home_write| Arrival
  S6to7 -->|home_write| Wealth
  Arrival -->|mentor_write| Launch
  Wealth -->|mentor_write| Launch
  Wealth -->|mentor_write| Arrival
  S1to3 -->|aspire_readonly| Arrival
  S1to3 -->|aspire_readonly| Wealth
  S4to5 -->|aspire_readonly| Wealth
```

### UX rules

- Soft-default: Free → Private AI; Plus → Journey home **unless** the user already picked another readable room this session.
- Free picker lists Lounge + Journey with Plus badges and unread; tapping opens the upgrade notice (no transcript).
- Do not yank mid-conversation when stage advances; next Chat entry defaults to the new home.
- Room picker: Community Lounge section, then Journey rooms (Plus badge when locked).
- Identity-100 gate unchanged.
- Server enforces write policy (Firestore rules + `assertCanWriteChatRoom` / `ragChat`), not UI alone. Free may read room **meta** for badges; message bodies stay Plus.
- Wealth: AI/room context reiterates education-only.

## Migration

- Lounge reactivates `uk_general` / `ng_general` (`active: true`, title Community Lounge). No message migration required.
- `ensureChatRooms` seeds Lounge + six Journey rooms; keeps visas/housing/healthcare `active: false`.
- Client `roomsFor`: Free and Plus → Lounge + Journey (open/write gated separately).
- Cached legacy topic ids redirect to soft-default home.

## Explicit non-goals

- Re-enabling visas/housing/healthcare topic rooms
- Free write access to Lounge or Journey without Plus
- Hard-deleting legacy Firestore message history
- Paid mentorship / monetization hooks in Wealth or Lounge
- Cross-corridor room visibility

## Deferred — Phase 2 affinity cohorts

**Board:** `task-1796999583506` · Decision: park until Phase 2 (do not ship in current Lounge + Journey topology).

School / employer / similar real-world affinity can raise engagement, but early density will recreate the quiet-room problem that killed topic rooms. `#` tags and reply threads are **topic / reply** tools — not audience membership.

| Phase 2 order | Deliverable |
| --- | --- |
| 1 | Opt-in profile affinity (school / employer / city) + people-like-me directory / match |
| 2 | Cohort rooms only when active identity-100 Plus density clears a threshold |
| — | Keep Plus + identity-100 write gates; never auto-join named workplace chats without opt-in |
