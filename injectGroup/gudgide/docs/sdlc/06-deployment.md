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

## Mobile tracks

| Platform | Track | Notes |
| --- | --- | --- |
| iOS | TestFlight internal | Bundle `com.gudgide.gudgide` · team `69Q8G9XLBL` · latest upload **1.0.0 (98)** (Journey Chapters return lane + Overview Actions compact / Overview chrome trim — `feat/chat-milestone-threads`); earlier **1.0.0 (97)** (ASC ship from current HEAD / `feat/chat-milestone-threads`); **1.0.0 (96)** (login OTP remount race / no email-ask bounce; identityLevel Functions-owned; nav glass ghost fix); **1.0.0 (95)** (ASC ship from current HEAD; staff dual-hat Journey write revert); **1.0.0 (94)** (quota as normal chat bubble + underlined Plan link); **1.0.0 (93)** (warm “Oops…” quota chat voice + light emoji character); **1.0.0 (92)** (AI quota: durable exhausted bubble + near-exhausted composer banner); **1.0.0 (91)** (chat attach capture-first: five options → Save to Documents → vault → chat); **1.0.0 (90)** (Plus IAP: early purchaseStream + SK1 prefer so App Store sheet can open on device; Active/green + gold Upgrade); **1.0.0 (89)** (purge orphan AlarmKit slots on upgrade); **1.0.0 (88)** (App Review demo login + Journey calendar/alarm fixes); **1.0.0 (87)** (remove product “You are protected” trust parade; filings stay in Legal); **1.0.0 (86)** (drop NamePhonePad; remount on keyboard family change); **1.0.0 (85)** (password soft-obscure on mobile web); **1.0.0 (84)** (Island sound-only companion + Open handoff); **1.0.0 (83)**; **1.0.0 (80)** (staff Plus + ticket reply notify); **1.0.0 (77)** (Plan IAP status banners + StoreKit config); **1.0.0 (76)** (ASC ship); **1.0.0 (75)** (ASC device testing build); **1.0.0 (74)** (Free paywall / lock Stages 2–7 until IAP); **1.0.0 (73)**; **1.0.0 (72)**; **1.0.0 (71)**; **1.0.0 (70)**; **1.0.0 (69)**; **1.0.0 (68)**; **1.0.0 (67)**; **1.0.0 (66)**; **1.0.0 (65)**; **1.0.0 (64)**; **1.0.0 (63)**; **1.0.0 (57)**; **1.0.0 (53)**; **1.0.0 (52)**; **1.0.0 (51)**; **1.0.0 (50)**; **1.0.0 (48)**; **1.0.0 (45)**; **1.0.0 (44)**; **1.0.0 (42)**; **1.0.0 (41)**; **1.0.0 (33)**; **1.0.0 (31)**; **1.0.0 (23)**; **1.0.0 (22)**; **1.0.0 (4)**; first **1.0.0 (1)** |
| Android | Play internal testing | Same package family; App Check later |

### iOS TestFlight runbook

1. Archive / IPA: `flutter build ipa --release --export-options-plist=ios/ExportOptions.plist` (or reuse `build/ios/archive/Runner.xcarchive`)
2. Upload: `xcodebuild -exportArchive -archivePath build/ios/archive/Runner.xcarchive -exportPath build/ios/ipa-upload -exportOptionsPlist ios/ExportOptions-upload.plist -allowProvisioningUpdates`
3. App Store Connect → app for `com.gudgide.gudgide` → **TestFlight** → wait until build leaves Processing
4. Internal Testing → add group / testers → install via TestFlight app
5. Bump `pubspec.yaml` build number (`1.0.0+N`) before each new upload

## Git note

Workspace git prefs may be **local-only** (nested under injectGroup/github.io). Ship Hosting even when git is not pushed; never invent a dedicated remote URL.

## Done when

- [x] Web live on Firebase Hosting `gudgide`
- [x] Mobile internal track docs filled when first builds uploaded (iOS TestFlight 1.0.0+1)
- [x] Ship report discipline documented against project id `gudgide`
