# App Store Connect fill checklist — gudgide 1.0

Screenshots ready in:
- `asc_media/iphone_69/` (6 files incl. live AI capture)
- `asc_media/iphone_duo_outer/` (8 frames @ 1398×2034)
- `asc_media/iphone_duo_inner/` (8 frames @ 2007×2853)
- `asc_media/iphone_duo/` (legacy 5 dual-pane marketing frames)

**Screenshots:** owner may still drag media; **Header/Search/creative assets** uploaded via ASC Asset Library API when agents ship them.

## App Icon (gold, not black)
- Canonical marketing PNG: `asc_media/app_icon_1024_gold.png` (white handshake on `#7B5800`)
- Icon Composer: `ios/Runner/AppIcon.icon` — gold fill for default **and** dark/tinted (avoid ASC picking near-black `system-dark`)
- ASC **does not** accept a separate iOS App Icon upload — icon comes from the **uploaded build**
- After rebuilding, attach the new build on the version page; wait for processing before the sidebar/tile updates



## Header and Search Results
- [x] Header `asc_media/header_3840x1646.png` (21:9, gold + handshake + tagline) — uploaded & placed
- [x] Search Results `asc_media/search_results_3840x2560.png` (3:2) — uploaded & placed
- [x] Universal spare `asc_media/universal_5244x2950.png` (16:9, not required once dedicated assets placed)

## App Information
- [x] Subtitle: `UK diaspora AI companion` (saved via ASC API 2026-12-05)
- [x] Primary category: **Lifestyle** (ASC API)
- [x] Secondary category: **Education** (ASC API)
- [x] Privacy Policy URL: `https://gudgide.web.app/privacy` (ASC API)
- Also: `/terms`, `/protection`, `/community-rules`; Play Data Safety: `PLAY_DATA_SAFETY.md`
- **Terms of Use (subscriptions):** `https://gudgide.web.app/terms` — also openable in-app from Plan (Privacy Policy + Terms of Use). Put the Terms URL in App Description or Custom EULA field if ASC asks.
- Privacy Manifest: `ios/Runner/PrivacyInfo.xcprivacy` (Required Reason APIs)
- **Binary gates (code, 2026-12-05):** Plus-for-all **off** (real Free → Upgrade IAP); Plan has Privacy + Terms + Restore; unused background `fetch` removed from Info.plist.

## Age Rating
- [x] Age Rating declaration filled via ASC API (UGC + messaging + shared location + social; no gambling / unrestricted web). Product remains **18+** in-app.
- Glance in ASC UI before Submit — confirm the displayed rating looks right for a chat app.

## Content Rights
- [x] `USES_THIRD_PARTY_CONTENT` (curated Discover / directory listings; we have rights to show them)

## Version 1.0 — English (U.S.) — filled & saved 2026-11-29
From `listing_copy.json` (keywords trimmed to ≤100 chars):
- [x] Promotional Text
- [x] Description
- [x] Keywords: `diaspora,UK visa,Nigeria,migration,settlement,immigration,AI guide,community,student visa,UK settle` (99 chars)
- [x] Support URL: `https://gudgide.web.app`
- [x] Marketing URL: `https://gudgide.web.app`
- [x] Copyright: `2026 Recapture Me Ltd`
- [x] Version string: `2026 gudgide`
- What’s New: first version — field may be absent until update

## Screenshots (owner)
1. Product Page → App Previews and Screenshots → **View All Sizes in Media Manager**
2. **Required — iPhone with Dynamic Island (medium display)** — upload  
   **`appstore_screenshots/iphone_69/*.png`** — now **1206 × 2622** RGB (Finder should open this folder).  
   ASC also accepts 1179 × 2556. Old 1320 × 2868 files live in `iphone_69_large/` only.
4. **iPhone Duo** — outer `01–05` (1398×2034) + inner `01–05` (2007×2853) from `asc_media/iphone_duo_outer/` + `iphone_duo_inner/` (flatten alpha if ASC rejects).
5. Up to 10 screenshots per device size.

## App Review — updated via ASC API 2026-12-05
- [x] Contact: Abdulkadir Mohammed / `team@gudgide.com` / phone `+442080405010` (confirm this rings)
- [x] Demo account required: **true**
- [x] Demo username: `abdul@abdul.today` / password: `#Password12345`
- [x] Notes: updated `listing_copy.json` text including demo credentials + **Plus is not gifted**
- VPN / Private Relay: onboarding offers **Continue for App Store review** after a hard lock
- UGC (guideline 1.2): identity 100% unlocks Lounge; test ID + any photo; Report / Block
- AI consent (guideline 5.1.2(i)): AI guide asks permission before Vertex AI
- Accuracy (2.3.1): do **not** promise in-app human adviser while `FeatureFlags.advisors` is false
- Plan / IAP: `com.gudgide.gudgide.plus.monthly`; Firebase `APPLE_IAP_SHARED_SECRET`
- App Privacy labels: contact, name, identifiers, precise location, photos/ID, UGC, Vertex AI
