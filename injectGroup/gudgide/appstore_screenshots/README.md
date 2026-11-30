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
| `iphone_69/` | **Required** — iPhone with Dynamic Island (**medium**) | **1206 × 2622** |
| `iphone_dynamic_island_medium/` | Same set (alias) | 1206 × 2622 |
| `iphone_69_large/` | Optional large / 6.9" only if ASC shows that tab | 1320 × 2868 |
| `iphone_duo_outer/` | iPhone Duo (outer) | 1398 × 2034 |
| `iphone_duo_inner/` | iPhone Duo (inner) | 2007 × 2853 |

**ASC upload (2026):** Upload **`iphone_69/`** into **iPhone with Dynamic Island (medium display)**. That tab accepts **1206×2622** or **1179×2556** only. Old 1320×2868 files caused “File dimensions are invalid” — those are kept in `iphone_69_large/`. PNGs must be opaque RGB.

Style: cream background, gudgide Outfit/Inter type, orange keyword accents. Framed captures are placed as-is (no second device chrome). Copy is **global diaspora** (AI + community, travel, living & thriving abroad).

Listing caption mirror: `asc_media/listing_copy.json` → `screenshotCaptions`.
