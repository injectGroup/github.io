# iOS Liquid Glass brand icon

## Intent

- **Glass / plate** = full-bleed **brand gold** (`#7B5800` / `GudGideColors.primary`) so the home-screen icon matches launch screens and the web favicon. SpringBoard applies the squircle mask. **Never** use a circle for the plate.
- **Mark** = **medium-thin outline** handshake in **pure white** (skeleton + light dilate; thinner than archived max-thick), composited on the gold plate (`fill: none`, no glass on the mark). Icon Composer glass fills were washing white→gray, so the composited PNG is the source of truth for color.

## Active files

| File | Role |
| --- | --- |
| `layer_foreground.png` / `.svg` | Brand thick-outline handshake source |
| `gg_launcher_handshake_outline_white.png` (+ `@1024`) | Pure white thick outline master |
| `gg_launcher_handshake_outline_bw*.png` | Same white mark (naming kept for tooling) |
| `gg_launcher_appicon_white_on_black_1024.png` | Solid master — white mark on **gold** plate (filename kept for tooling) |
| `previews/appicon_*_preview.png` | Design previews |
| `ios/Runner/AppIcon.icon` | Gold `fill` + transparent-plate `Handshake.png` |

## Archived variants

Prior versions are kept under `archive/` so we can restore without git archaeology:

| Folder | Variant |
| --- | --- |
| `archive/2026-11-17-dark-outline-on-light/` | Dark thick outline on light glass plate (pre white-on-black) |
| `archive/2026-11-17-max-thick-white-on-black/` | Max-thick white outline on black (lines too heavy) |

See that folder’s `ARCHIVE_NOTES.md` for restore steps.

## Appearances

| Appearance | Plate | Mark |
| --- | --- | --- |
| Default / light | Brand gold `#7B5800` + glass | Pure white thick outline |
| Dark | Brand gold `#7B5800` + glass | Pure white thick outline |
| Tinted | Gold plate + system tint | Pure white thick outline |
| Clear Light/Dark | System-derived over gold stack | Same white mark |

## Verify

1. Delete the app from the Home Screen (stale icons stick after hot reload).
2. Reinstall on **iOS 26+**.
3. Confirm **white** thick outline on **gold** plate (not black, not gray-on-light).
4. Confirm hollow outline (not solid fill) and no inset circle plate.
