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

- **Entry:** When `notificationMeta/state.unreadCount > 0`, a **solid gold** top handle (`InboxUnreadStrip`, taller than the counter) sits at the top of every signed-in shell tab. Tap or pull-down opens a **full-width solid-gold dropdown** over the shell (pages do not move). Rows are full-bleed on gold (no white cards / no “Inbox” label). Header has **Mark as read** (not an X). Bottom corners are curved; a bottom thumb handle resizes/dismisses the sheet. Height grows with unread count up to full screen. Swipe right/left on a row marks read / deletes. When unread is zero the handle is gone. Profile has **no** notification bell.  
- **Deep-link screen:** pushed `NotificationsScreen` remains for `profile.notifications` / Help catalog only. 
- **Deep links:** `deepLink` field uses [`AppNavCatalog`](../../lib/core/app_nav_catalog.dart) ids (e.g. `workspace.rescue`, `journey.home`)  
- **Exact item:** optional `target: { roomId, messageId }` focuses one chat bubble (reply / reputation). OS local reminders may also carry a Calendar day (`c=YYYY-MM-DD`) or Documents vault id so the tap lands on that day/row. Chat unread banners carry the unread `roomId` (room-only focus). Inbox taps and OS shade taps share `openNotificationDestination` / `NotificationLaunch` so a banner opens the same place — not only the parent tab.  

- **Settings:** two independent switches, both saved to `users/{uid}` on change (a failed save reverts the switch):
  - **In-app notifications** — `notificationsEnabled` gates **new** inbox writes (and Workspace local reminders)
  - **Email notifications** — `emailNotificationsEnabled` (default on; missing field reads as on). Security mail (sign-in codes, password reset, email change) is transactional and ignores it. Marketing-style emitters (today: destination country launch) must check this field before sending to members. Waitlist opt-in emails are consent for that launch notice.
  - **Sounds** — three soothing tones (`tide` / `haze` / `ember`). Defaults: chat messages → `tide`, system / Workspace → `haze`. Stored as `messageNotificationSoundId` and `systemNotificationSoundId`. Mobile Settings also deep-links to OS notification settings so members can tune hardware banners/channels.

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
| Emitters | Journey audit, dossier invite create, Workspace rebuild (missed / falling behind), peer reputation, HITL open |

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

### Person-style (WhatsApp-like)

For `chat_reply` / `chat_mention`, presentation is centralized in `functions/lib/notificationPresentation.js`:

| Field | Value |
| --- | --- |
| Title | Sender display name |
| Body | Message snippet |
| Avatar | HTTPS `actor.photoUrl` → FCM `notification.imageUrl` + Android channel `gudgide_messages` |
| Inbox | Optional `actor: { uid, displayName, photoUrl }` on the notification doc |

Process-alive shade uses Android **MessagingStyle** + downloaded largeIcon when the same actor fields are present. iOS lock-screen images need a Notification Service Extension (deferred); name + body still show.

System types stay on `gudgide_system` with product title/body (no fake avatar).

This is what fills the **native banner, sound, Notification Center, and icon badge while the app is force-quit**. Local `DeviceOsNotifications` only covers the process-alive case.

**Verify:** real iPhone (Simulator often cannot receive APNs), force-quit gudgide, send `@mention` / reply from another account, confirm shade + badge (+ Android avatar when photo exists).
