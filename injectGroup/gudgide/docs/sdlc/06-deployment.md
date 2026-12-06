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
| iOS | TestFlight internal | Bundle `com.gudgide.gudgide` · team `69Q8G9XLBL` · latest upload **1.0.0 (73)** (staff Journey chat + identity-100 Plus grants); earlier **1.0.0 (72)** (Chat Lounge recovery + lean identity sync); **1.0.0 (71)** (Plus-for-all off + Plan Privacy/Terms + App Review attach); **1.0.0 (70)** (Chat open errors / Lounge recover); **1.0.0 (69)** (Plus IAP secret live + confirmApplePurchase); **1.0.0 (68)** chat attach → Documents + gallery; **1.0.0 (67)** Private AI Firestore + no floater; **1.0.0 (66)** gold icon; **1.0.0 (65)**; **1.0.0 (64)** (document OCR + lease review); **1.0.0 (63)**; **1.0.0 (57)**; **1.0.0 (53)** (document expiry reminders); **1.0.0 (52)**; **1.0.0 (51)** VisionKit/ML Kit Scan; **1.0.0 (50)**; **1.0.0 (48)**; **1.0.0 (45)** resume incomplete access gate on login (Cynthia); **1.0.0 (44)** location-gate before Start exploring; **1.0.0 (42)** soft-obscure password keyboard; **1.0.0 (41)**; **1.0.0 (33)**; **1.0.0 (31)**; **1.0.0 (23)**; **1.0.0 (22)** Plus IAP + App Review VPN; **1.0.0 (4)** ITMS-90683; first **1.0.0 (1)** |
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
