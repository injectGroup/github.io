# App Store Connect fill checklist — gudgide 1.0

Screenshots ready in:
- `asc_media/iphone_69/` (6 files incl. live AI capture)
- `asc_media/iphone_duo_outer/` (8 frames @ 1398×2034)
- `asc_media/iphone_duo_inner/` (8 frames @ 2007×2853)
- `asc_media/iphone_duo/` (legacy 5 dual-pane marketing frames)

## App Information
- Subtitle: `UK diaspora AI companion` (already set)
- Primary category: **Lifestyle**
- Secondary category: **Education**
- Privacy Policy URL: `https://gudgide.web.app/privacy` (static HTML — must load without app login)
- Also: `/terms`, `/protection`, `/community-rules`; Play Data Safety: `PLAY_DATA_SAFETY.md`
- Privacy Manifest: `ios/Runner/PrivacyInfo.xcprivacy` (Required Reason APIs)

## Age Rating
- Set Up Age Rating → answer for social/chat + location; no unrestricted web, no gambling.
- Typical: **12+** or **17+** if unrestricted user-generated chat; prefer accurate questionnaire.

## Content Rights
- Does not contain third-party content / or has rights as applicable.

## Version 1.0 — English (U.S.)
Paste from `listing_copy.json`:
- Promotional Text
- Description (on clipboard now)
- Keywords
- Support URL: `https://gudgide.web.app`
- Marketing URL: `https://gudgide.web.app`
- What's New
- Copyright: `2026 Recapture Me Ltd`

## Screenshots
1. Product Page → App Previews and Screenshots → **View All Sizes in Media Manager**
2. **iPhone 6.9" / Dynamic Island** — upload `iphone_69/*.png` in order
3. **iPhone Duo** — ✅ added 2026-11-29 via Media Manager (10/10): outer `01–05` (1398×2034) + inner `01–05` (2007×2853) from `iphone_duo_outer/` + `iphone_duo_inner/`
4. One Duo set accepts both outer and inner sizes (up to 10). Regenerate RGB flats with `python3 scripts/compose_appstore_screenshots.py` then flatten alpha before upload.

## App Review
- Contact: team@gudgide.com / Recapture Me Ltd
- Sign-in: untick "Sign-in required"; reviewers create their own account in the app
- Notes for review: paste the `reviewNotes` value from `listing_copy.json`; the full reviewer walkthrough is in `APP_REVIEW_NOTES.md`
- VPN / Private Relay: onboarding offers **Continue for App Store review** after a hard lock — do not leave reviewers stuck
- UGC (guideline 1.2): identity 100% unlocks Lounge; reviewers may use any test ID number + any photo (no government DB check). Then Report / Block on messages; Community Rules section 6
- AI consent (guideline 5.1.2(i)): the AI guide asks permission in chat before it sends messages to Google Vertex AI
- Accuracy (2.3.1): listing must **not** promise in-app human adviser hand-off while `FeatureFlags.advisors` is false — point to OISC register instead
- Plan / IAP: create auto-renewable subscription `com.gudgide.gudgide.plus.monthly` in ASC; set Firebase secret `APPLE_IAP_SHARED_SECRET`; paste updated `reviewNotes` (Sandbox Plus path)
- App Privacy labels: declare contact info, name, identifiers, precise location, photos or ID images, user content (chat and Workspace), and third-party AI processing (Google Vertex AI)
