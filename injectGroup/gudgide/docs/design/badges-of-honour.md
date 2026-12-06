# Badges of honour — product & visual standard

| Field | Value |
| --- | --- |
| **Document ID** | GDS-BADGE-001 |
| **Version** | 1.0 |
| **Status** | Approved with conditions — Niche A locked |
| **Owner** | Product & Trust Engineering |
| **Audience** | Product, design, mobile, backend, community ops |
| **Policy parent** | [gudgide-gamification-standard.md](./gudgide-gamification-standard.md) (GDS-001) |
| **Mechanics HLD** | [community-trust-gamification.md](./community-trust-gamification.md) |
| **Companions** | [public-profile.md](./public-profile.md) · [workspace.md](./workspace.md) · [moderation-strikes.md](./moderation-strikes.md) |
| **Code** | `lib/widgets/honour_badge_visual.dart` · `lib/services/reputation_scoring.dart` |

**How to read this doc:** GDS-001 defines *why* badges exist (dual-axis engagement). This document defines *what shelf medals look like*, *which icons belong where*, and *how classes stay unique*. When this doc conflicts with implementation, update code and HLD to match — do not invent a third badge model.

---

## 1. Executive summary

Gudgide Badges of honour are **rare, durable Journey (and gated reputation) medals** that make “I walked this path” visible. They are **not** a large collectible catalogue, not activity points, and not Profile readiness.

**Visual niche (locked): Relocation toolkit (Niche A).**  
Shelf icons are clay 3D *relocation objects* (suitcase, plane, house, passport, briefcase…) — not generic game trophies, crowns, or streak-fire metaphors for Journey credibility.

| Layer | Document | Answers |
| --- | --- | --- |
| Engagement model | GDS-001 | Dual-axis: Journey credibility vs Community trust; three meters |
| Visual niche + icon registry | This doc | What each shelf medal looks like; uniqueness & privacy rules |
| Mechanics / schema | community-trust-gamification.md | Award paths, storage, Player Card behaviour |

---

## 2. Glossary

| Term | Meaning |
| --- | --- |
| **Progress Card** | Member Journey progress / badge surface (private by default; shareable on stage win). |
| **Player Card** | Gamification Center sheet (ring, impact, Badges of honour) from Profile / nametag. |
| **Task sticker** | Catalog `badgeOnVerify` string — in-stage checkpoint acknowledgement only. |
| **Shelf medal** | Stage-complete or lifetime Journey medal (plus gated Axis B reputation medals) eligible for Progress Card / Player Card shelf. |
| **Badge of honour** | Public-facing shelf medal rendered as a distinct 3D clay sticker (shape + motif + mark). |
| **Icon class — shelf** | Motifs reserved for shelf medals; must be unique across stage + lifetime shelf set. |
| **Icon class — task** | Motifs allowed on in-stage stickers / illustrations; must not clone a shelf silhouette as the primary shelf identity. |
| **Face mark** | Short glyph on the medal (stage number, `TB`, `VV`, `90`, …) from `honourBadgeFace`. |
| **Visual kit** | Shape + palette + rim + motif + brand clay asset for one badge id (`honourBadgeVisual`). |

---

## 3. Product rules (from GDS-001 — non-negotiable)

### 3.1 Dual-axis

- **Axis A — Journey credibility (“I did it”):** stage + lifetime shelf medals. Moved by verified stage completion and defined lifetime milestones. **MUST NOT** move from chat activity, profile completion, or streak length.
- **Axis B — Community trust (“I help others”):** nametag Trust % + tiers; optional gated reputation badges. Points are Cloud Functions–authoritative. Clients **MUST NOT** write `reputation.points`.

### 3.2 Three meters (do not merge)

| Meter | Public? | Badge implication |
| --- | --- | --- |
| Profile readiness | Private Profile only | **No** passport / visa / ID badge icons. Never label readiness as “Trust.” |
| Journey credibility | Progress / Player Card shelf | Relocation-toolkit shelf medals only |
| Community trust | Nametag + Player Card trust UI | Reputation badges gated; not Journey clones |

### 3.3 Shelf vs sticker

| Layer | Example | Shelf? | Purpose |
| --- | --- | --- | --- |
| Task sticker | “TB test booked”, “Arrived” | **No** | Momentary in-stage acknowledgement |
| Stage medal | `Stage N complete` | **Yes** | Whole-stage credibility |
| Lifetime medal | Trailblazer, Visa Veteran, First 90 Days, 1 Year on Journey | **Yes** | Long-horizon identity |
| Reputation medal | Housing Sage, NMC Exam Guide, Top 5%/1% | **Yes (gated)** | Domain help reputation — density gates apply |

**Authority:** `isJourneyShelfMedal`, `shelfJourneyBadgeLabels`, `honourBadgeIds` in `lib/services/reputation_scoring.dart`.

**Honour sync:** `users/{uid}.pinnedBadgeIds` (≤24) is the Badges of honour collection (compat name). It **MUST** accept **shelf medals only** — never task stickers.

### 3.4 Celebration

Stage complete → congrats sheet with distinct 3D medal + Progress Card deep link + optional community share as a `milestone` chat root (thread sheet + View in Chat).  
**MUST NOT** use a snackbar as the hero celebration.  
Unlock motion: spring scale, slight tilt, confetti; honour reduced motion (`BadgeUnlockCelebration`).

### 3.5 Catalogue density

Prefer a **small** set of stage + lifetime medals over a micro-badge zoo.  
Topic / Top 1% / Top 5% remain gated until corridor density supports them (e.g. Top 1% when N≥100 advisors).

---

## 4. Visual niche (locked)

### 4.1 Decision

**Approve Niche A — Relocation toolkit.**

| Niche | Verdict |
| --- | --- |
| A. Relocation toolkit | **Locked** — supports “I walked this path” |
| B. Travel agency | Rejected as primary — too generic; Stage 3 vs VV collide |
| C. Milestone trophies | Rejected as primary — readable but weak lived-path credibility |

Generic stars, crowns, and streak-fire **MUST NOT** be the primary identity for Journey shelf medals (fire may remain streak chrome elsewhere, not “1 Year on Journey”).

### 4.2 Design language

- **Style:** Gudgide clay / sticker 3D (thick cream rim, soft shadow, saturated motif, top lighting).
- **Frame variety:** hexagon, diamond, circle, shield, rounded square — shapes help differentiation; **motifs must still be unique**.
- **Mark:** high-contrast face mark for accessibility.
- **Animation:** unlock celebration on stage congrats; resting tilt optional on shelf tiles.

### 4.3 Privacy & safety for icons

- Passport, visa vignette, biometric/ID imagery → **Journey credibility shelf only**.
- **MUST NOT** use passport/visa/ID icons for Profile readiness.
- Public Player Card visitors see honour shelf medals; do not imply document possession beyond Journey milestone meaning.

---

## 5. Icon classes & uniqueness registry

### 5.1 Two classes

| Class | Used on | Uniqueness rule |
| --- | --- | --- |
| **Shelf medal icons** | Stage medals, lifetime medals, gated reputation shelf medals | Each shelf id has one primary motif; **no two shelf medals share the same primary brand asset** |
| **Task checkpoint icons** | In-stage stickers / list chrome | May use related objects; must not duplicate a shelf primary as if it were the same medal |

### 5.2 Registry

Canonical mapping lives in `honourBadgeVisual()` (`lib/widgets/honour_badge_visual.dart`) and this table. Brand clay files: `assets/icons/brand/png/{1x,2x,3x,master}/`.

### 5.3 Small-size legibility

Each shelf icon **MUST** be recognisable at ~88dp tile and ~168dp hero. Prefer strong silhouettes. Avoid two shelf icons with the same outline and colour family without a second differentiator (shape frame alone is insufficient).

---

## 6. Canonical shelf mapping (approved)

### 6.1 Stage medals (Axis A)

| Badge id | Journey meaning | Primary icon | Brand asset | Guardrail |
| --- | --- | --- | --- | --- |
| `Stage 1 complete` | First steps | Suitcase / trunk | `gg_phase_prepare` | Keep |
| `Stage 2 complete` | Funding / credentials | Certificate / diploma | `gg_badge_certificate` | **Not** coin stack |
| `Stage 3 complete` | Visa + arrival | Plane | `gg_phase_travel` | **Not** VV passport |
| `Stage 4 complete` | Settle | House / door | `gg_phase_settle` | **Not** calendar-90 |
| `Stage 5 complete` | Career / income | Star / thrive | `gg_phase_thrive` | Keep |
| `Stage 6 complete` | Family / cross-border | Family cluster | `gg_badge_family` | Bridge is secondary only |
| `Stage 7 complete` | Diaspora wealth | Coin + plant | `gg_badge_wealth_growth` | **Not** Stage 2 certificate |

### 6.2 Lifetime Journey medals (Axis A)

| Badge id | Meaning | Primary icon | Brand asset | Guardrail |
| --- | --- | --- | --- | --- |
| `Trailblazer` | First-path | Rocket / launchpad | `gg_macro_launchpad` | **Not** suitcase |
| `Visa Veteran` | Visa credibility | Passport book | `gg_badge_passport` | **Not** plane |
| `First 90 Days` | Lifetime settle | Calendar “90” | `gg_badge_calendar_90` | **Not** house |
| `1 Year on Journey` | Longevity | Sapling | `gg_badge_sapling` | **Not** streak fire |

### 6.3 Reputation shelf medals (Axis B — gated)

| Badge id | Label | Motif | Brand asset | Notes |
| --- | --- | --- | --- | --- |
| `housing_sage` | Housing Sage | Key + roof mark | `gg_badge_housing_key` | Distinct from Stage 4 house |
| `nmc_exam_guide` | NMC Exam Guide | Exam booklet | `gg_badge_exam` | Distinct from Stage 2 certificate |
| `top_5_contributor` | Top 5% Contributor | Spark / percent | `gg_ai_sparkle` | Density gated |
| `top_1_contributor` | Top 1% Contributor | Elite spark | `gg_ai_sparkle` | Density gated (e.g. N≥100); mark differs |

### 6.4 Locked defaults for former open decisions

| Decision | Locked default |
| --- | --- |
| Stage 6 primary | **Family cluster** |
| Visa Veteran form | **Passport book** |
| 1 Year motif | **Sapling** |

---

## 7. Surfaces & UX

| Surface | What shows | Notes |
| --- | --- | --- |
| Player Card · Badges of honour | Shelf medals in **labelled cards** (motif + name + Earned), grouped by category | Sections: **Stage medals** · **Lifetime Journey** · **Community trust** (`groupHonourBadges`); empty sections omitted; single-category collections skip section chrome |
| Progress Card / Journey Badges | Same shelf filter + category grouping | Deep-linked from stage congrats |
| Stage congrats sheet | Hero unlock of the new stage medal | `BadgeUnlockCelebration` |
| Journey stage UI | Task stickers / verify chips | Not shelf art |
| Chat nametag | Trust % / tier | Not full medal grid |
| Profile readiness | **No** honour medal icons | Private meter only |

---

## 8. Data & code map

| Concern | Location |
| --- | --- |
| Shelf eligibility | `isJourneyShelfMedal`, `kLifetimeJourneyShelfMedals` — `reputation_scoring.dart` |
| Shelf categories | `HonourBadgeCategory`, `groupHonourBadges` — Stage / Lifetime / Community |
| Face marks | `honourBadgeFace` |
| Visual kits | `honourBadgeVisual` / `HonourBadgeArt` — `honour_badge_visual.dart` |
| Shelf tiles | `honour_badge_tile.dart` (`HonourBadgesCollection` renders category sections) |
| Unlock celebration | `badge_unlock_celebration.dart` |
| Stage congrats | `stage_congrats_sheet.dart` |
| Player Card | `player_card_sheet.dart` |
| Journey badge strings | `journeys/{uid}.badges` |
| Honour collection | `users/{uid}.pinnedBadgeIds` (≤24, shelf-only) |
| Reputation | `users/{uid}.reputation` — Functions write points |

---

## 9. Anti-patterns

| Anti-pattern | Why it fails | Guardrail |
| --- | --- | --- |
| Same motif on two shelf medals | Destroys glanceability | Unique brand asset per shelf id |
| Task stickers on Player Card shelf | Dilutes honour | `isJourneyShelfMedal` only |
| Passport icons on Profile readiness | Leaks identity meter | Private meter; no honour icons |
| Huge micro-badge catalogue | Weakens shelf meaning | Small stage + lifetime set |
| Generic trophies as Journey identity | Breaks Niche A | Relocation objects only |
| Client-written reputation points | Gaming | Functions only |
| Snackbar as stage-win hero | Buries milestone | Congrats sheet + unlock |

---

## 10. Success criteria

- [x] Niche A locked and documented
- [x] Every shelf medal has distinct shape **and** distinct primary motif in code
- [x] Stage 3 ≠ Visa Veteran; Stage 4 ≠ First 90 Days; Stage 2 ≠ Stage 7
- [x] Task stickers never on honour shelf / `pinnedBadgeIds` (unchanged filter authority)
- [x] Stage congrats shows unlock with correct kit (`BadgeUnlockCelebration`)
- [x] No passport/visa art on Profile readiness (passport brand icon shelf-only)
- [x] Unit tests assert unique brand icons among Journey shelf kits

---

## 11. Document control

| Version | Date | Change |
| --- | --- | --- |
| 1.1 | 2026-12-05 | Honour collections group Stage / Lifetime / Community (`groupHonourBadges`) |
| 1.0 | 2026-12-05 | Niche A locked; approved mapping + conditions; brand asset ids for remaps |

**Verdict:** Approve Niche A — Relocation toolkit — with uniqueness, privacy, and Stage 2/4/6/7 / VV / First 90 / 1 Year conditions above.
