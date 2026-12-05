# GUDGIDE GAMIFICATION STANDARD

| Field | Value |
| --- | --- |
| **Document ID** | GDS-001 |
| **Version** | 1.0 |
| **Status** | Approved — governing standard (policy layer) |
| **Owner** | Product & Trust Engineering |
| **Audience** | Product, design, mobile, backend, data, community operations |
| **HLD (mechanics)** | [community-trust-gamification.md](./community-trust-gamification.md) |
| **Companions** | [badges-of-honour.md](./badges-of-honour.md) (GDS-BADGE-001 visual niche) · [workspace.md](./workspace.md) · [moderation-strikes.md](./moderation-strikes.md) · [notification-center.md](./notification-center.md) · [public-profile.md](./public-profile.md) |

**How to read this doc:** GDS-001 is the **policy / freeze** layer (MUST / MUST NOT, metrics, anti-patterns). The HLD remains the implementation sketch (schema, phased slices, scoring helpers). When they conflict, **update the HLD to match GDS-001** — do not invent a third model.

---

## 1. Executive summary

Gudgide MUST NOT adopt a single-points gamification layer. Gamification works when it reinforces the behaviour the product exists to produce, and fails when it collapses distinct signals into one vanity score.

The dual-axis engagement loop is canonical:

- **Axis A — “I did it” (Journey credibility):** verified relocation milestones. Private-to-public credibility, **not** advice quality.
- **Axis B — “I help others” (Community trust):** peer- and AI-validated help in community chat. Reputation, **not** profile completeness.

These axes MUST remain separate in data, UI, and rewards. A completed profile MUST never look like trustworthy advice. A helpful answer MUST never inflate Journey credibility. Wrong answers MUST never produce negative points.

**High-stakes domain (load-bearing):** immigration, housing, and money advice can cause real harm. Volume leaderboards and activity points are not merely “diluting focus” — they are a **safety** anti-pattern for Axis B.

---

## 2. Design philosophy

### 2.1 Celebrate real milestones and accurate help; never shame honest mistakes

Reward verified progress and verified helpfulness, not raw activity. Streaks and reminders are **follow-through aids**, not debt collection. Prefer mastery-centred progress over loss-framed obligation.

### 2.2 Separate credibility from reputation

Community Trust is earned **only** in community chat, **only** through helpful reactions or AI-verified answers (plus the strike penalty path in §3.2). Keep reputation tied to the domain in which it was earned.

### 2.3 Use social comparison sparingly

Recognition and status are allowed; the core loop MUST remain self-relevant progress (“I moved forward”) plus prosocial reputation (“my help was sound”). Public global helper leaderboards MUST NOT be the primary driver.

### 2.4 High-stakes advice safety

Wrong help in this product can cause visa, housing, or money harm. Axis B design MUST prefer accuracy over volume, polite correction over punishment, and tier privileges over competitive rank.

### 2.5 Platform precedents (design intent — not causal proof)

These inform intent. Treat cited outcomes as **design analogies**, not audited evidence that Gudgide will reproduce the same percentages. Prefer primary sources when updating this table.

| Platform | Mechanic taken | Gudgide decision |
| --- | --- | --- |
| Duolingo | Streaks, badges, milestones | Adopt streaks + milestone celebrations. Reject loss-framed streak debt. Pause for external delays. |
| Strava | Social recognition; personal achievement | Adopt recognition/status. Avoid pure competitive leaderboards as the primary loop. |
| Stack Overflow | Reputation + privileges | Adopt tiered privileges tied to domain accuracy. Reject large micro-badge catalogues and volume-only promotion. |
| Nike Run Club | Celebratory achievements; optional time-boxed challenges | Adopt celebratory milestone UX. Optional opt-in challenges later. No permanent global helper leaderboard. |
| Waze | Status hierarchy + contribution privileges | Adopt status hierarchy and contribution-based unlocks. Reject raw activity points on the trust axis. |
| GitHub | Visible consistency | Adopt visible consistency with external pause and no public shame. |

---

## 3. The dual-axis model

### Glossary

| Term | Meaning |
| --- | --- |
| **Progress Card** | Member-facing Journey progress / badge surface (often private; shareable on stage win). |
| **Player Card** | Gamification Center sheet (ring, impact, Badges of honour) opened from Profile / nametag. |
| **Task sticker** | Catalog `badgeOnVerify` string — in-stage checkpoint only. |
| **Shelf medal** | Stage complete or lifetime Journey medal eligible for Player Card / Progress Card shelf. |

### 3.1 Axis A — Journey credibility (“I did it”)

**Definition:** evidence the user completed relocation stages and milestones.

**Visible surface:** Progress Card and Player Card badge shelf.

**What moves it:** stage completion and lifetime Journey milestones.

**What MUST NOT move it:** chat activity, profile completion, streak length, or number of questions asked.

| Layer | Example | Visibility | Purpose |
| --- | --- | --- | --- |
| Task sticker | “TB test booked”, “Arrived” | In-stage checklist / history | Momentary acknowledgement. **Not** a shelf medal. |
| Stage medal | “Stage N complete” | Progress Card / Player Card shelf | Durable credibility for a whole stage. |
| Lifetime medal | Trailblazer, Visa Veteran, First 90 Days, 1 Year on Journey | Player Card shelf | Long-horizon identity. |

Shelf filtering MUST use `isJourneyShelfMedal`, `shelfJourneyBadgeLabels`, and `honourBadgeIds` in `lib/services/reputation_scoring.dart` as the single source of truth.

**Visual niche:** shelf medals use **Relocation toolkit** clay icons (not generic trophies). Unique motif per shelf id — see [badges-of-honour.md](./badges-of-honour.md).

**Celebration:** stage completion MUST open a congrats sheet with Progress Card deep link (optional share). MUST NOT use a snackbar as the hero celebration.

### 3.2 Axis B — Community trust (“I help others”)

**Definition:** peer- and AI-validated evidence that help in community chat is sound.

**Visible surface:** chat nametag and Player Card trust indicator.

**Scoring authority:** Cloud Functions only. Clients MUST NOT write `reputation.points`.

| Event | Points | Rationale |
| --- | --- | --- |
| Peer Helpful / Verified | +1 | Low-friction prosocial recognition. |
| AI audit accurate | +5 | Higher-confidence factual validation. |
| AI audit wrong / outdated | 0 | Polite correction; no penalty. |
| Self-reaction | Forbidden | Prevents gaming. |
| Moderation strike | Trust % only | Rule-breaking lowers Trust Score; MUST NOT remove Journey medals or apply negative answer points. See [moderation-strikes.md](./moderation-strikes.md). |

**Trust display:**

```
evidenceReady = helpfulCount >= 5 OR aiVerifiedCount >= 2
display       = evidenceReady ? format(N.N%) : "Building"
earned        = slow peer + AI curve from ~0; cap 99
trustScore    = strikes == 0 ? earned : max(10, earned − 10 × strikes)
```

Exact helpers: `trustScoreFor`, `trustEvidenceReady`, `formatTrustDisplay` (Flutter + Functions mirrors).

**Copy rule:** “Trust” in chat means verified community help. NEVER label profile completeness as Trust — use **Profile readiness**.

**Tier model (MVP thresholds — retune after telemetry):**

| Tier | Points | Unlock | Design intent |
| --- | --- | --- | --- |
| Member | 0 | Baseline | Everyone can participate. |
| Silver Contributor | 50 | Profile themes; priority question visibility | Status for consistent helpfulness. |
| Gold Guide | 250 | Bypass AI queue for direct HITL on hard personal issues | Privilege tied to demonstrated accuracy. |
| Sovereign Advisor | 1,000 | Verified Partner listing for paid mentorship (payments deferred) | Long-horizon reputation with economic upside. |

**Density / catalogue guardrails:**

- Topic Gold and Top 1% / Top 5% contributor badges stay gated until corridor density supports them (e.g. Top 1% only when N≥100 advisors in corridor).
- Prefer a **small** set of tiers and rare medals over a large micro-badge catalogue.
- Visible AI endorsements MUST be rate-limited (HLD example: ≤1 endorsement per author per hour per room).

---

## 4. Three meters, not one score

| Meter | Meaning | Where | Moves | MUST NOT move |
| --- | --- | --- | --- | --- |
| Profile readiness | Can use chat / Discover / legal posture | Private Profile only | Profile + verification (`identityLevel`) | Chat helpfulness, Journey medals, streaks |
| Journey credibility | “I have walked this path” | Progress Card / Player Card shelf | Stage + lifetime medals | Chat points, profile completion, daily streaks |
| Community trust | “Peers and AI say my help is sound” | Chat nametag; Player Card | Helpfuls, AI-verified answers; strikes as penalty | Journey task completion, profile completeness |

Data separation MUST hold: `journeys/{uid}.badges`, `users/{uid}.pinnedBadgeIds` (honour sync), and `users/{uid}.reputation` remain separate fields with separate write paths.

---

## 5. Habit and accountability layer

Gamification is only half the loop. Pair the dual-axis model with low-shame accountability.

### 5.1 Workspace consistency streak

- Calendar chrome shows the streak.
- Cloud Functions own `consistencyStreak`, `streakPaused`, and `fallingBehindAt`.
- Streak bumps when there are no **user-caused** critical misses and notes activity within 7 days.
- `delayCause: "external"` MUST NOT punish the streak.
- ≥2 critical misses → falling behind + rescue copy + inbox nudge (support intervention, not public penalty).

### 5.2 Reminders and next action

- Local OS one-shots: ~2 days before critical events (or user-chosen `remindAt`); ~12 hours for non-critical.
- Document expiry: daily and ~90-day early nudge (local OS; not an inbox type in v1).
- Journey companion keeps **one** clear next action and gates stage completion on real-world proof (`relocationMilestones`).

### 5.3 Social loop

Unread badges, replies, mentions, helpful reactions, and nametag trust make helping visible. This SHOULD be the primary social surface — not a global leaderboard.

### 5.4 No public shaming

Falling-behind states MUST use rescue copy and support nudges, not public ranking or negative public labels.

---

## 6. Benefits (why dual-axis)

1. **Engagement without vanity** — stage medals and trust tiers reward the behaviours Gudgide values.
2. **Signal integrity** — high Journey credibility ≠ advice accuracy; high Community trust ≠ “finished profile.”
3. **Psychological safety** — no negative points for wrong answers; external delays do not break streaks.
4. **Monetisation readiness** — Silver → Gold → Sovereign unlocks are earned privileges, not activity spam.
5. **Data quality** — server-authoritative points + forbidden self-reactions reduce gaming for matching, moderation, and partner verification.

---

## 7. Anti-patterns and guardrails

| Anti-pattern | Why it fails | Guardrail |
| --- | --- | --- |
| Single “Gudgide score” | Collapses credibility and reputation | Three meters; never merge in UI or data |
| Negative points for wrong answers | Suppresses honest participation | Zero penalty; polite correction only |
| Public global helper leaderboard | Volume over accuracy; punishes newcomers | Tiers + nametag trust, not public rank |
| Large micro-badge catalogue | Dilutes focus; weakens shelf meaning | Small tiers; shelf = stage + lifetime only |
| Streak loss for external delays | Shames factors outside user control | `delayCause: "external"` pauses streak |
| Rewarding app-opens | Vanity engagement | Stage complete gated on `relocationMilestones` |
| Client-side point writes | Enables gaming | Cloud Functions only |
| Calling profile readiness “Trust” | Category error; unsafe advice signal | Copy rule in §3.2 |
| Ignoring moderation strikes on Trust | Softens T&S | Strikes lower Trust % only ([moderation-strikes.md](./moderation-strikes.md)) |

---

## 8. Implementation requirements (enforceable)

1. **Server authority** — All reputation points MUST be written by Cloud Functions. Clients are read-only for `reputation.points`.
2. **Data separation** — Journey badges, honour sync (`pinnedBadgeIds`), and reputation MUST stay separate.
3. **Shelf filtering** — `isJourneyShelfMedal` / `shelfJourneyBadgeLabels` / `honourBadgeIds` are the single source of truth for Player Card shelf contents.
4. **Trust evidence gate** — Trust UI MUST stay “Building” until ≥5 helpfuls or ≥2 AI-verified answers.
5. **External delay semantics** — streak fields Functions-owned; external delays MUST NOT penalty-break the streak.
6. **Celebration standard** — stage complete → congrats sheet + Progress Card deep link, not snackbar-as-hero.
7. **No public shaming** — falling behind → rescue + inbox, not public rank.
8. **Strike policy** — only moderation strikes lower Trust Score; never Journey medals; never negative answer points.
9. **AI note rate limit** — visible AI endorsements MUST be rate-limited to avoid spam.
10. **Threshold retune** — 50 / 250 / 1000 are MVP hypotheses; retune after telemetry (do not hardcode forever in product copy as immutable law).

---

## 9. Success metrics

| Metric | Target direction | Why it matters |
| --- | --- | --- |
| Journey stage completion rate | ↑ | Real relocation progress |
| 7-day / 30-day retention of users with ≥1 verified stage | ↑ | Habit around meaningful milestones |
| Community trust “Building” → percentage conversion | ↑ | Helpful behaviour recognised |
| Helpful reaction rate per active chat participant | ↑ | Prosocial loop health |
| AI-verified answer accuracy | ↑ | Quality of reputation signal |
| Harmful / corrected-advice rate | ↓ | Axis B safety north star |
| Helpful-reaction gaming / blocked self-farm attempts | Stable low | Anti-gaming integrity |
| Streak pause rate due to external delays | Stable or ↓ | Fairness of accountability |
| Congrats → Progress Card open → return within 7d | ↑ | Celebration-to-return loop |
| Tier upgrade velocity (Silver → Gold → Sovereign) | Controlled | Preserve privilege value |

**“Controlled” tier velocity (working definition):** median days-to-Silver stays meaningful (not same-session spam); a large share of Silver members should still lack Gold until accuracy evidence accrues. Exact bands after first telemetry window.

---

## 10. As-built vs remaining rollout

Do **not** treat Phases 1–2 as greenfield. Reconcile board work against this matrix.

| Slice | Status (policy view) | Notes |
| --- | --- | --- |
| Dual-axis model + scoring helpers + reputation schema | **As-built** | `reputation_scoring.dart` / Functions mirrors |
| Player Card + Journey shelf medals + honour sync | **As-built** | Task stickers excluded from shelf |
| Workspace streak + external pause + falling-behind rescue | **As-built** | See [workspace.md](./workspace.md) |
| Reminder one-shots + Journey next-action gating | **As-built** | Local OS + ACT contracts |
| Congrats sheet + Progress Card deep link | **As-built / enforce** | Keep snackbar-as-hero rejected |
| Tier 1 multi-user rooms | **As-built** | `CommunityChatService` + room chips |
| Nametag trust + peer Helpful/Verified | **As-built** | `reactToMessage`; Building/Trust copy on nametag + Settings |
| AI audit loop (+5 / +0) | **As-built** | Async audit + rate-limited notes; keep endorsement spam limits |
| Silver unlock (themes + question priority) | **As-built** | Accent wash on Profile hero; priority on room questions; clamp on persist |
| Gold HITL ping / Sovereign listing UI | **As-built (gated)** | Behind `FeatureFlags.advisors` until Apple gate; listing interest only |
| GDS §9 success metrics instrumentation | **Backlog** | Board: `[BACKLOG] GDS-001 success metrics instrumentation` |
| Topic / Top 1% density badges | **Deferred** | Gate until corridor N≥100 |
| Threshold retune (50 / 250 / 1000) | **Deferred** | After telemetry |
| Opt-in time-boxed contribution challenges | **Optional later** | No permanent global helper leaderboard |
| Sovereign Partner payouts | **Deferred** | Listing/interest first; money when T&S ready |

**Rules follow-up (escalation):** client clamp of `profileAccent` / `mentorshipListingActive` is in place; Firestore rules that refuse Member writes of unlock fields still need human approval if tightened.

---

## 11. Final statement

The best gamification for Gudgide is not the most points, the longest streak, or the largest badge catalogue. It is a dual-axis system that makes two things visible and credible:

1. **“I did it”** — verified Journey progress.
2. **“I help others”** — peer- and AI-validated community trust.

Streaks, badges, recognition, and status unlocks work only when tied to the behaviour the product values, and when they avoid punitive loss framing and signal dilution. Gudgide’s HLD already encodes this architecture. **GDS-001 makes that architecture explicit, evidence-informed, and enforceable.**
