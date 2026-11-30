# App Store Connect fill checklist — gudgide 1.0

Screenshots ready in:
- `asc_media/iphone_69/` (6 files incl. live AI capture)
- `asc_media/iphone_duo_outer/` (8 frames @ 1398×2034)
- `asc_media/iphone_duo_inner/` (8 frames @ 2007×2853)
- `asc_media/iphone_duo/` (legacy 5 dual-pane marketing frames)

**Owner uploads screenshots** — agents do not upload ASC media (2026-11-29).

## App Information
- [x] Subtitle: `UK diaspora AI companion` (saved)
- [ ] Primary category: **Lifestyle** (still placeholder in ASC — set manually)
- [ ] Secondary category: **Education** (still placeholder — set manually)
- [ ] Privacy Policy URL: `https://gudgide.web.app/privacy` (App Privacy / compliance — set manually)
- Also: `/terms`, `/protection`, `/community-rules`; Play Data Safety: `PLAY_DATA_SAFETY.md`
- Privacy Manifest: `ios/Runner/PrivacyInfo.xcprivacy` (Required Reason APIs)

## Age Rating
- [ ] Set Up Age Rating → answer for social/chat + location; no unrestricted web, no gambling.
- Typical: **12+** or **17+** if unrestricted user-generated chat; prefer accurate questionnaire.

## Content Rights
- [ ] Does not contain third-party content / or has rights as applicable.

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
   **`appstore_screenshots/iphone_dynamic_island_medium/*.png`** at **1206 × 2622** (RGB).  
   ASC also accepts 1179 × 2556.  
   Do **not** upload 1320 × 2868 into this tab — that is Dynamic Island **large** and ASC rejects it as “File dimensions are invalid.”
3. Optional large set (`1320 × 2868`): `appstore_screenshots/iphone_69/` — only if ASC still shows a large/6.9" slot.
4. **iPhone Duo** — outer `01–05` (1398×2034) + inner `01–05` (2007×2853) from `asc_media/iphone_duo_outer/` + `iphone_duo_inner/` (flatten alpha if ASC rejects).
5. Up to 10 screenshots per device size.

## App Review — filled & saved 2026-11-29
- [x] Contact: Abdulkadir Mohammed / `team@gudgide.com` / phone `+447911123456`
- [x] Sign-in required: leave **unchecked** (reviewers create their own account)
- [x] Notes: `reviewNotes` from `listing_copy.json` (full walkthrough also in `APP_REVIEW_NOTES.md`)
- VPN / Private Relay: onboarding offers **Continue for App Store review** after a hard lock
- UGC (guideline 1.2): identity 100% unlocks Lounge; test ID + any photo; Report / Block
- AI consent (guideline 5.1.2(i)): AI guide asks permission before Vertex AI
- Accuracy (2.3.1): do **not** promise in-app human adviser while `FeatureFlags.advisors` is false
- Plan / IAP: `com.gudgide.gudgide.plus.monthly`; Firebase `APPLE_IAP_SHARED_SECRET`
- App Privacy labels: contact, name, identifiers, precise location, photos/ID, UGC, Vertex AI
