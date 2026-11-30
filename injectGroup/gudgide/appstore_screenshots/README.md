# App Store screenshots

## Source captures (drop here)

PNG captures of the live app UI (device chrome OK — the composer crops it):

| File | Screen |
| --- | --- |
| `chat.png` | Community + AI chat |
| `journey.png` | Journey stages |
| `discover.png` | Discover |
| `documents.png` | Workspace documents |
| `documents-passport.png` | Passport / ID docs |
| `calendar.png` | Workspace calendar |
| `progress-card.png` | Progress card |

Launch hero art comes from `assets/launch/diaspora_bot_pile.jpg` (exact AiLaunchScreen image).

## Generated marketing frames

Regenerate with:

```bash
python3 scripts/compose_appstore_screenshots.py
```

| Folder | ASC slot | Size (px) |
| --- | --- | --- |
| `iphone_69/` | iPhone 6.9" / Dynamic Island | 1320 × 2868 |
| `iphone_duo_outer/` | iPhone Duo (outer) | 1398 × 2034 |
| `iphone_duo_inner/` | iPhone Duo (inner) | 2007 × 2853 |

**ASC upload:** PNGs must be **opaque RGB** (no alpha). ASC often rejects RGBA with “File dimensions are invalid” even when width/height are correct. `iphone_69/` was flattened to RGB on 2026-11-30 — re-flatten after regenerating if compose outputs alpha again.

Style: cream background, gudgide Outfit/Inter type, orange keyword accents. Framed captures are placed as-is (no second device chrome). Copy is **global diaspora** (AI + community, travel, living & thriving abroad).

Listing caption mirror: `asc_media/listing_copy.json` → `screenshotCaptions`.
