# Community chat — macro-phase rooms

**Product:** gudgide Community  
**Status:** Adopted (team decision)  
**HLD parent:** [../architecture.md](../architecture.md)  
**Companions:** [chat-data-tiers.md](./chat-data-tiers.md) · [community-trust-gamification.md](./community-trust-gamification.md) · [journey-curriculum.md](./journey-curriculum.md)

## Decision

**Adopt three Journey-aligned macro-phase rooms per corridor** as the only live community topology. Topic rooms (`uk_general`, `uk_visas`, `uk_housing`, `uk_healthcare`, `ng_general`) are superseded and soft-disabled (`active: false`). Corridor sharding (UK vs NG) remains.

### Why

- Topic rooms fragment the same stage-shaped questions across Visas / Housing / Healthcare.
- One room per Journey stage is too quiet early and forces constant hopping.
- Three phases match Journey clusters and anxiety → logistics → wealth dynamics.
- Stages 6–7 are `educationOnly` in the Journey catalog — the wealth room stays education / compliance-framed (no remittance marketplace product).

## Canonical rooms

| Room id | Title | Stages | `macroPhase` |
| --- | --- | --- | --- |
| `uk_launchpad` / `ng_launchpad` | UK/Nigeria · The Launchpad | 1–3 | `launchpad` |
| `uk_arrival` / `ng_arrival` | UK/Nigeria · Arrival & Settlement | 4–5 | `arrival` |
| `uk_wealth` / `ng_wealth` | UK/Nigeria · Diaspora Wealth | 6–7 | `wealth` |

Room document fields (in addition to Tier 1):

| Field | Notes |
| --- | --- |
| `corridor` | `UK` \| `NG` |
| `topic` | Same as `macroPhase` (analytics continuity) |
| `macroPhase` | `launchpad` \| `arrival` \| `wealth` |
| `stageMin` / `stageMax` | Inclusive Journey stage numbers |
| `memberPolicy` | `identity100` |
| `active` | Soft-disable without deleting history |
| `educationOnly` | `true` on wealth rooms |

## Access matrix

Derive from Journey `activeStageId` (fallback: onboarding pin / `stage-1`).

| Relation to user’s home phase | Access | Rule of thumb |
| --- | --- | --- |
| Home phase | **Write** (default open room) | User’s stage ∈ `[stageMin, stageMax]` |
| Earlier phase | **Write** (mentorship) | User’s stage **>** room `stageMax` |
| Later phase | **Read-only** (aspiration) | User’s stage **<** room `stageMin` |

Equivalent write gate: **user stage number ≥ room `stageMin`**.

```mermaid
flowchart LR
  subgraph journey [Journey_activeStage]
    S1to3[Stages_1_3]
    S4to5[Stages_4_5]
    S6to7[Stages_6_7]
  end
  subgraph rooms [Corridor_rooms]
    Launch[Launchpad]
    Arrival[Arrival]
    Wealth[Wealth]
  end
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

- Soft-default on Chat open: home macro room **unless** the user already picked another readable room this session.
- Do not yank mid-conversation when stage advances; next Chat entry defaults to the new home.
- Room picker lists all three corridor rooms with Home / Mentor / Read-only badges.
- Read-only: timeline visible; composer disabled with a short reason.
- Identity-100 gate unchanged.
- Server enforces write policy (Firestore rules + `ragChat` room publish), not UI alone.
- Wealth: AI/room context reiterates education-only; no productized remittance/marketplace claims.

## Migration

- **No message migration** from legacy topic rooms.
- `ensureChatRooms` seeds the six macro rooms and sets legacy topic rooms to `active: false`.
- Client `roomsFor` returns only active macro rooms for the user’s corridor.
- Cached legacy `roomId` redirects to the user’s home macro room.

## Explicit non-goals

- Per-stage rooms or keeping topic rooms alongside macro rooms
- Hard-deleting legacy Firestore message history
- Paid mentorship / monetization hooks in the Wealth room
- Cross-corridor room visibility
