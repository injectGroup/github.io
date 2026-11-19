# Workspace — accountability calendar + smart notes

**Status:** design lock (implementation epic)  
**Stack:** Flutter + Cloud Firestore + Cloud Functions + Vertex Gemini  
**Shell contract:** [`shell-section-cards.md`](./shell-section-cards.md)

## Goal

Give members a dedicated **Workspace** tab: a live, month-keyed relocation calendar (Journey deliverables + deterministic rule-based deadlines) and a structured research scratchpad that stays ISO-minded (PII redaction) and feeds accountability / HITL monetization.

## Non-goals

- FCM / paid push for routine reminders
- Writing into the device Apple/Google Calendar app
- Replacing Journey `TaskWorkspaceSheet` (per-task companion sheet stays)
- Inventing legal cutoffs without `verifiedRules` lead-time fields
- AlloyDB / Vector Search / new cloud vendors

## Information architecture

Bottom nav: **Chat · Discover · Journey · Workspace · Profile** (+ Admin when present).

| Section | Widget | Content |
| --- | --- | --- |
| Calendar chrome | `WorkspaceCalendarChrome` (page background) | Day (default) / Week / Month; notes icon → `WorkspaceNotesScreen` |
| Day schedule | `WorkspaceSelectedDaySchedule` | Selected-day event chips under date numbers |
| Falling behind | `AppSectionCard` (conditional) | Rescue CTA → `PlanScreen` |
| Day AI | `WorkspaceDayChatPane` | Short day-scoped conversation (`surface: workspace`) |
| Agenda | `WorkspaceCalendarSection` (flat, not card-wrapped) | Stat chips, Arrival target, Coming up, event tiles; red = missed |
| Notes | `WorkspaceNotesScreen` (pushed) | List, editor, Paste & Organize |

## Firestore

Owner-only under `users/{uid}`:

| Path | Shape |
| --- | --- |
| `workspaceCalendar/{yyyy-MM}` | `events[]`, `updatedAt`, `schemaVersion` |
| `workspaceNotes/{noteId}` | `body`, `topic`, `tags[]`, `links[]`, `piiRedacted`, timestamps |
| `workspaceMeta/state` | target sync + **Functions-owned** streak / miss / fallingBehind |

### Calendar event

```
{
  id, title, dueAt (ISO), source: journey|ai_rule|manual,
  journeyTaskId?, ruleKey?, status: pending|done|missed,
  critical: bool, colorState: normal|missed|done
}
```

### Scheduling rules

Extend `verifiedRules/{id}` with optional:

- `leadTimeDays` (int)
- `anchor`: `arrival` | `visa_submit` | `intake`
- `critical` (bool)
- `appliesToPathways` (string[])

**Deterministic plot:** `dueAt = targetArrivalAt - leadTimeDays`. Vertex may explain; it must not invent cutoffs.

Journey “sprint” = **active stage tasks** mirrored onto the calendar (no separate Sprint entity).

Also on `journeys/{uid}`: `targetArrivalAt` (Timestamp) + existing `targetRelocationLabel`.

## Security / ISO

1. Client regex-masks obvious CC / passport patterns before any note write.
2. Callable `organizeWorkspaceNote` (Gemini Flash) re-redacts, tags, extracts URLs; durable body is sanitized.
3. Clients may update `workspaceMeta` target fields only; **cannot** write `consistencyStreak`, `streakPaused`, `criticalMissCount`, `fallingBehindAt`.
4. Offline: Firestore persistence (already enabled in `main.dart`).

## Cloud Functions

| Callable | Role |
| --- | --- |
| `rebuildWorkspaceCalendar` | Merge Journey tasks + rule lead times into month docs; mark missed; update momentum meta |
| `organizeWorkspaceNote` | Flash: topic, tags, PII redact, link list; write/return sanitized note |
| `applyWorkspaceAction` | Confirm or discard a pending AI Workspace proposal |

### Chat / Journey companion tools

| Tool | Behaviour |
| --- | --- |
| `list_workspace_summary` | Read-only month events + recent notes |
| `propose_workspace_action` | Default **propose** (Confirm UI). `userExplicitlyRequested=true` only when the member clearly asked this turn — then apply immediately |

Pending proposals: `users/{uid}/workspacePending/{id}` (Functions write; owner read). Flutter: `WorkspaceActionCard`.

## Reminders

- **Mobile:** `flutter_local_notifications` from month events; honour `notificationsEnabled`
- **Web:** in-app due chips only (no FCM)

## Gamification + revenue

- Consistency streak on `workspaceMeta` (Functions): check off calendar tasks on time + weekly notes activity
- Missed deliverable → event red + streak pause
- `criticalMissCount >= 2` → falling-behind banner → reset dates and ask the guide to re-plan (advisor path hidden in v1; `PlanScreen` for plans)

## Related

- [`../architecture.md`](../architecture.md)
- [`journey-curriculum.md`](./journey-curriculum.md)
- [`community-trust-gamification.md`](./community-trust-gamification.md)
- [`iso-document-control.md`](./iso-document-control.md)
