# Phase 6 · Deployment

**Phase id:** `sdlc-6-deployment`  
**Anchor:** `sdlc-anchor-6-deployment`  
**Host prefs:** `.yuzuup/auto-mode.json` → Firebase Hosting project `gudgide`

## Purpose

Release Flutter web to Firebase Hosting on project `gudgide`, document mobile internal tracks, and ensure Auto Mode Ship reports use the real project id.

## Board cards

| Card id | Focus |
| --- | --- |
| `gudgide-deploy-hosting` | Deploy Flutter web → Firebase Hosting `gudgide` |
| `gudgide-deploy-mobile-tracks` | Document TestFlight / Play internal tracks when ready |

## Production target

| Item | Value |
| --- | --- |
| Firebase project | `gudgide` |
| Project number | `771833180978` |
| Hosting URL | https://gudgide.web.app |
| Domain (planned) | gudgide.com / gudgide.app |

## Deploy checklist

1. Confirm `.firebaserc` / `firebase use` → `gudgide`
2. `flutter build web --release` (or project script)
3. `firebase deploy --only hosting` (or `npm run deploy:web-ui` if present)
4. Verify blank/error shell is gone; app boots at Hosting URL
5. Deploy rules/functions when changed
6. Print Ship report with **real** project id `gudgide`

## Rollback

- Re-deploy previous Hosting release from Firebase console
- Keep Firestore rules deploy separate so bad rules can be rolled back independently

## Mobile tracks (when ready)

| Platform | Track | Notes |
| --- | --- | --- |
| iOS | TestFlight internal | Bundle `com.gudgide…` / confirmed app id |
| Android | Play internal testing | Same package family; App Check later |

## Git note

Workspace git prefs may be **local-only** (nested under injectGroup/github.io). Ship Hosting even when git is not pushed; never invent a dedicated remote URL.

## Done when

- [x] Web live on Firebase Hosting `gudgide`
- [ ] Mobile internal track docs filled when first builds uploaded
- [x] Ship report discipline documented against project id `gudgide`
