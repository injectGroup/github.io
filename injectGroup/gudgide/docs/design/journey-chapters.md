# Journey Chapters (JRN-002)

| Field | Value |
| --- | --- |
| **Document ID** | JRN-002 |
| **Status** | Implemented (MVP) |
| **Supersedes** | Path+Host Guided v2 product metaphor |
| **Policy** | [GDS-001](./gudgide-gamification-standard.md); Between Stages via [journey-rd-roadmap.md](./journey-rd-roadmap.md) |

## One-line definition

Overview-native **text** story lane (no Agency bot on story screens) with a past/present/future stage rail; opens the **existing** Journey task chat for each step; advances **only** on verified / self-attested / learn-complete; hands off to **Between Stages** when in-app work is clear.

## UI v3.1 chrome

- Story beats use `ChapterCopyCard` — Gudgide voice + light emoji in titles; **no** `BotAvatar`.
- `ChapterStageRail` shows all stages; focus = current (or seek); tap past = story seek; tap future = soft lock copy; AI only in `TaskWorkspaceSheet`.

## Return lane (lifetime usage)

When `chaptersBootstrapped` and ≥1 stage completed (and Axis A medal already on `badges`):

1. **Welcome back** (friendly overachiever tone → choose a chapter on the rail) → pick a **stage** → pick a **step** → existing task chat  
2. **Never** re-show `MedalBeat` / congrats if `Stage N complete` is already awarded — and do **not** remind returners they cleared a stage (lifetime journey; medal already on shelf)  
3. First completion still shows Medal once (before return lane)  
4. Funnel: `chapter_welcome_back`, `chapter_stage_picked`, `chapter_step_picked`  

B2 title: **When do you plan to travel?**

## Modes

| Surface | Job |
| --- | --- |
| **Overview** | Canonical `/journey` map — stage rows, Actions, Badges, Between Stages card (no Chapters resume strip; no Stage/Target/Progress summary chrome) |
| **Stages** (guided lane) | Transient full-screen session; Overview \| Stages toggle opens ChapterShell (`experienceMode: guided` only while open). Member copy uses **Stages** — not “Chapters”. |

Close (X) always returns to Overview and resets `experienceMode` to `overview`. Deep links to a task still open `TaskWorkspaceSheet` directly. Rail / list stage pick opens that stage’s steps (does not snap to `activeStageId`).

## Advance contract

| Event | Result |
| --- | --- |
| Task verified / self-attested / learn completed | Advance cursor; next TaskCue or Medal / Waiting |
| Chat dismissed without verify | Stay on same TaskCue with soft “Still open” line |

## Beats

Bootstrap (B1+B2) → StageIntro → TaskCue → (chat) → … → Medal → Waiting (or next StageIntro).

Sealed types also cover Revision, SelfAttest, StageLocked. Peer teaser only on Waiting. Share-wins consent at Medal (reuses `shareStageWinInChat` + `StageCongratsSheet`).

## Cursor

`journeys/{uid}.chaptersCursor = { stageId, lastCompletedTaskId }` — task-anchored; revalidated on open. `chaptersBootstrapped` is set once.

## Funnel

`chapter_beat_viewed` · `chapter_task_started` · `chapter_task_verified` · `chapter_advanced` · `chapter_skipped` · `chapter_medal_awarded` via existing `recordJourneyFunnelEvent`.

## Code

`lib/features/journey/chapters/` — must call only `TaskWorkspaceSheet.open` / `openFullscreen` for work (no embed).
