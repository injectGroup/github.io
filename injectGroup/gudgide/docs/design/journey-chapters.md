# Journey Chapters (JRN-002)

| Field | Value |
| --- | --- |
| **Document ID** | JRN-002 |
| **Status** | Implemented (MVP) |
| **Supersedes** | Path+Host Guided v2 product metaphor |
| **Policy** | [GDS-001](./gudgide-gamification-standard.md); Between Stages via [journey-rd-roadmap.md](./journey-rd-roadmap.md) |

## One-line definition

Overview-native story lane that sets vision and stage context, opens the **existing** Journey task chat for each step, advances **only** on verified / self-attested / learn-complete, and hands off to **Between Stages** when in-app work is clear.

## Modes

| Surface | Job |
| --- | --- |
| **Overview** | Canonical `/journey` map — stage rows, Actions, Badges, Between Stages card |
| **Chapters** | Mode within Journey (`experienceMode: guided` in Firestore); resume strip + toggle |

Close (X) always returns to Overview. Deep links to a task still open `TaskWorkspaceSheet` directly.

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
