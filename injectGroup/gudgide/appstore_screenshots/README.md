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
| `iphone_dynamic_island_medium/` | **Required** — iPhone with Dynamic Island (medium) | **1206 × 2622** |
| `iphone_69/` | Optional — Dynamic Island large / 6.9" (if tab exists) | 1320 × 2868 |
| `iphone_duo_outer/` | iPhone Duo (outer) | 1398 × 2034 |
| `iphone_duo_inner/` | iPhone Duo (inner) | 2007 × 2853 |

**ASC upload (2026):** The required iPhone tab is Dynamic Island **medium** — accepted portrait sizes are **1206×2622** or **1179×2556**. Uploading **1320×2868** into that tab fails with “File dimensions are invalid.” PNGs must also be **opaque RGB** (no alpha).

Style: cream background, gudgide Outfit/Inter type, orange keyword accents. Framed captures are placed as-is (no second device chrome). Copy is **global diaspora** (AI + community, travel, living & thriving abroad).

Listing caption mirror: `asc_media/listing_copy.json` → `screenshotCaptions`.
