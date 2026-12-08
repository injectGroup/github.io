# Chat unread + pull-to-refresh

**Status:** design lock (implementation)  
**Related:** [notification-center.md](./notification-center.md) · [chat-macro-phases.md](./chat-macro-phases.md)

## Decision

| Signal | Use for |
| --- | --- |
| **Chat tab badge** | Unread activity in rooms the member can read (Lounge + Journey homes) |
| **Notification center (Profile bell)** | Personal / durable events only — including `chat_reply` and `chat_mention` (`@person`) |
| **In-room “New messages ↓”** | Member is already on Chat, scrolled up, while the live tail advances |
| **Pull-to-refresh** | Manual resync / recovery — not the primary “you have mail” cue |

**Do not** write every Community Lounge post into the notification inbox. Lounge volume would bury Journey / Workspace / HITL alerts.

## Unread model

| Path | Shape |
| --- | --- |
| `chatRooms/{roomId}.lastMessageAt` | Functions-maintained on message create |
| `chatRooms/{roomId}.lastMessageAuthorId` | Same trigger — skip self-posts for the badge |
| `chatRooms/{roomId}.messageCount` | Functions `increment(1)` on each active message — powers per-room red pills |
| `users/{uid}/chatReadState/{roomId}` | Owner `{ lastReadAt, lastReadMessageCount? }` — client write |

A room is unread when `lastMessageAt > lastReadAt`, the author is not the viewer, and a read watermark exists. Missing watermark: baseline to current `lastMessageAt` (or now) on first sync so history does not badge.

**Per-room red pills** (Lounge + Launchpad / Arrival / Wealth in the room picker): show `min(99, messageCount − lastReadMessageCount)` when the room is unread; fall back to `1` until `messageCount` is backfilled. The **closed** room dropdown header also shows a summed pill when any room is unread. Do **not** also put a section-total pill above the open Lounge/Journey lists — that duplicates the per-room count (especially when Lounge is a single room).

Mark read when the Chat tab is visible and the member is at the newest messages (or jumps there / sends) — also stamps `lastReadMessageCount` from the room seq.

**Nav badge vs room dropdown:** while the Chat tab is inactive, the shell Chat badge shows unread room count. While Chat is active, the nav badge hides and per-room red pills in the room dropdown carry the signal. Activity that arrives while Chat is off-tab must **not** auto-mark read from IndexedStack scroll/extent churn; it clears only after the member returns to Chat and scrolls to / jumps to the newest messages (or is already at newest and viewing them).

## Pull-to-refresh

| Surface | Behaviour |
| --- | --- |
| Chat message list | Reload recent page + reattach live tail |
| Notifications inbox | One-shot reload of the inbox query |
| Discover | Reload corridor directory listings |
| Workspace Calendar | Same as timeline rebuild (`rebuildCalendar` + Journey mirror) |
| Workspace Goals / Notes / Documents | Server-source Firestore get (streams stay live) |

Older Chat history still loads by scrolling near the top (`_loadOlder`); pull-to-refresh is a deliberate overscroll resync.
