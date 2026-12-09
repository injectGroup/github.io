# Notification center (in-app v1)

**Status:** design lock (implementation)  
**Stack:** Flutter + Cloud Firestore + Cloud Functions  
**Shell:** Global gold unread strip (pull-expand) — no Profile bell (no new bottom-nav tab)

## Goal

Give every signed-in member a durable **in-app inbox** of cross-feature events (Journey, dossier, Workspace accountability, reputation, HITL) with a shell-wide pull-down notification center.

## Non-goals (v1)

- Web push (service workers stay unregistered)
- iOS Notification Service Extension (rich avatar on lock screen) — follow-up; Android FCM `imageUrl` ships now
- New bottom-nav destination
- Replacing SnackBars / `InlineNotice` for ephemeral form feedback
- Replacing Admin feedback inbox or ops email (`notifyImportantAlert`)

## Information architecture

- **Entry:** When `notificationMeta/state.unreadCount > 0`, a **solid gold** top handle (`InboxUnreadStrip`, taller than the counter) sits at the top of every signed-in shell tab. Tap or pull-down opens a **full-width solid-gold dropdown** over the shell (pages do not move). Rows are full-bleed on gold (no white cards / no “Inbox” label). Header has **Mark as read** (not an X). Bottom corners are curved; a bottom thumb handle resizes/dismisses the sheet. Height grows with unread count up to full screen. Swipe right opens the notification origin (same as tap: mark read + deep link / chat focus); swipe left deletes. Both swipes complete without waiting on callable round-trips. When unread is zero the handle is gone. Profile has **no** notification bell.  
- **Deep-link screen:** pushed `NotificationsScreen` remains for `profile.notifications` / Help catalog only. 
- **Deep links:** `deepLink` field uses [`AppNavCatalog`](../../lib/core/app_nav_catalog.dart) ids (e.g. `workspace.rescue`, `journey.home`)  
- **Exact item:** optional `target: { roomId, messageId }` focuses one chat bubble (reply / reputation). Inbox `sourceId` also drives exact open without a schema change: `journey_revise_*` / `verified_*` / `freeze_*` → Journey task sheet; `workspace_missed_YYYY-MM-DD` → Calendar day; `escalation_*` → Private AI. Admin Alerts use `documentId` / `sourceId` (`flag_*`, `esc_*`, `report_*`, `feedback_*`) via `AdminFocus.requestFromNotice` + `AdminItemFocus` so staff open the queue detail — not only the module. OS local reminders may also carry a Calendar day (`c=YYYY-MM-DD`) or Documents vault id. Inbox taps and OS shade taps share `openNotificationDestination` / `NotificationLaunch`.  

- **Settings:** two independent switches, both saved to `users/{uid}` on change (a failed save reverts the switch):
  - **In-app notifications** — `notificationsEnabled` gates **new** inbox writes (and Workspace local reminders)
  - **Email notifications** — `emailNotificationsEnabled` (default on; missing field reads as on). Security mail (sign-in codes, password reset, email change) is transactional and ignores it. Marketing-style emitters (today: destination country launch) must check this field before sending to members. Waitlist opt-in emails are consent for that launch notice.
  - **Sounds** — three soothing tones (`tide` / `haze` / `ember`) for chat/system picks. Defaults: chat messages → `tide`, system alerts → `haze`. Stored as `messageNotificationSoundId` and `systemNotificationSoundId`. Workspace **calendar reminders** use a separate Settings row (**Calendar alarm sound**, default `beacon` / Beacon) stored as `alarmNotificationSoundId` — Beacon is a marimba/bell-style looping alarm (bright plucked motif, gentle fade-in) and is listed there (not under chat/system). Mobile Settings also deep-links to OS notification settings so members can tune hardware banners/channels.

## Firestore

Owner-scoped under `users/{uid}`:

| Path | Shape |
| --- | --- |
| `notifications/{id}` | `type`, `title`, `body`, `createdAt`, `readAt`, `deepLink?`, `sourceId?`, `target?`, `actor?` (`uid`, `displayName`, `photoUrl`), `schemaVersion` |
| `notificationMeta/state` | `unreadCount` (Functions-maintained) |

### Notification types (v1)

`journey_task` · `stage_complete` · `dossier_invite` · `workspace_due` · `workspace_missed` · `falling_behind` · `reputation` · `badge` · `hitl_status` · `moderation` · `country_launch` · `chat_reply` · `chat_mention`

Document expiry reminders are **not** an inbox type in v1 — mobile uses local OS schedules (deep link `workspace.documents`); web uses Documents chips. See [workspace.md](./workspace.md) Reminders.

Room activity (Lounge / Journey posts) is **not** an inbox type — see [chat-unread-and-refresh.md](./chat-unread-and-refresh.md) (Chat tab badge).

## Security

- Read: owner only  
- Create / delete: Admin SDK (Functions) only  
- Update: owner may set `readAt` only **or** use callable `markNotificationsRead` (preferred for safe unread decrement)

## Cloud Functions

| Surface | Role |
| --- | --- |
| `createUserNotification` | Shared helper — honour `notificationsEnabled`, idempotent `type+sourceId`, bump meta |
| `markNotificationsRead` | Callable — mark ids or all; decrement `unreadCount` |
| `clearUserNotificationsBySource` | Server helper — delete by `type+sourceId` (stable ids) + recount unread |
| Emitters | Journey audit, dossier invite create, Workspace rebuild (missed / falling behind), peer reputation, HITL open |

### Clear-on-done (Journey task alerts)

`journey_task` revise / freeze rows are **actionable**. When `auditJourneyTask` verifies the same task (or replaces revise↔freeze), Functions deletes the obsolete sourceIds so the gold strip / badge drop **without** the member opening the notification window. The success “Journey task verified” row is still created as a separate alert.

## OS bridge (process-alive)

While the app process is alive, `DeviceOsNotifications` mirrors unread bumps to local OS banners + launcher badge when the window is **not** focused. Critical platform wiring:

- **Focused window:** no lasting OS Notification Center row for chat/inbox — in-app tone, haptic, gold strip, and icon badge cover it. Accidental mid-post races cancel the shade id immediately.
- **Backgrounded / hidden:** chat + inbox post (or refresh) native shade rows as before.
- **iOS:** `AppDelegate` is `UNUserNotificationCenter` delegate **and** implements `willPresent` — while `applicationState == .active` only `.badge`; otherwise banner/list/sound/badge. Delegate assignment alone still swallows presentation if `willPresent` is missing.
- **FCM foreground:** `setForegroundNotificationPresentationOptions(alert: false, badge: true, sound: false)` so remote pushes do not park NC list entries while the app is open.
- **Android:** message/system channels use `showBadge: true`; badge sync posts a silent shade notification with `number` (OEM launchers often ignore badge APIs without a bound notification).
- **Badge total:** `inbox unread + chat unread`; shell syncs on **first** meta/chat snapshot as well as later deltas.

## FCM / APNs (closed-app)

When `createUserNotification` writes an inbox row it also calls `sendInboxPush` (sole FCM send site):

1. Client (`FcmPushService`) registers an FCM token under `users/{uid}/fcmTokens/{hash}` after onboarding (iOS/Android).
2. Functions send a **notification + data** multicast with APNs `badge` = current `notificationMeta.unreadCount`.
3. iOS must have Push entitlement (`aps-environment`) + `UIBackgroundModes` → `remote-notification`, and Firebase Console must have an APNs auth key for the gudgide iOS app.

### Presentation families

All copy and OS chrome resolve through `functions/lib/notificationPresentation.js` so emitters do not invent lookalike chat banners.

| Family | Types (v1) | OS look | Inbox leading |
| --- | --- | --- | --- |
| **person** | `chat_reply`, `chat_mention` | WhatsApp-like: title = sender name, body = message, HTTPS avatar, channel `gudgide_messages`, Android MessagingStyle when process-alive | Peer photo (or initials) |
| **community** | `reputation`, `badge` | Event notice: title = short outcome (“Community recognition”), body = what happened (peer/AI marked helpful, etc.). **Not** MessagingStyle; no peer-as-title | Star / verified glyph |
| **guide** | `hitl_status` | Guide/product voice: title = support headline, body = what the Guide / adviser is telling you. Brand/AI sparkle — never a fake member avatar | AI sparkle glyph |
| **news** | `country_launch` | Broadcast: title = headline, body = lede; optional HTTPS **hero** image on FCM; channel `gudgide_system` | Info / notifications glyph |
| **system** | Journey, Workspace, dossier, moderation, plan expiry, … | Product event: title = area + outcome (“Journey task verified”), body = next step; channel `gudgide_system`; **no** image | Area glyph (Journey / Workspace / shield / document) |

#### Copy rules (non-person)

1. **Title** is an event headline — never a member display name pretending to be chat.
2. **Body** is one plain sentence (what happened + what to open).
3. **Do not** attach `actor` or peer photos for community/guide/system (likes stay event-shaped, not DMs).
4. **News** may set `imageUrl` for a hero; person may set avatar; other families drop images at the hub.

Unknown future types fall back to **system**.

This is what fills the **native banner, sound, Notification Center, and icon badge while the app is force-quit**. Local `DeviceOsNotifications` only covers the process-alive case.

**Verify:** real iPhone (Simulator often cannot receive APNs), force-quit gudgide, send `@mention` / reply from another account, confirm shade + badge (+ Android avatar when photo exists). Also check a Journey verify and a reputation alert look like system/community — not chat bubbles.
