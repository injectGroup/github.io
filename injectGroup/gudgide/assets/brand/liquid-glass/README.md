# iOS Liquid Glass brand icon

## Intent

- **Glass** = system plate / Clear / Tinted material (background)
- **Mark** = Gudgide handshake glyph (dark on light, white on dark) — not a flat opaque black tile

## Files

| File | Role |
| --- | --- |
| `layer_foreground.png` / `.svg` | Transparent handshake source |
| `layer_foreground_black.svg` | Black mark reference |
| `previews/appicon_*_preview.png` | Design previews |
| `ios/Runner/AppIcon.icon` | Active launcher: `GlassPlate.svg` + `Handshake.png` |

## Appearances

`icon.json` uses `system-light` / `system-dark` document fills (not solid black) plus a glass disc layer and handshake with light/dark/tinted fill-specializations.

## In-app

Glass is **background chrome only** (`LiquidGlassMaterial` behind Material `NavigationBar` / sheet header). Gudgide clay `AppIcon`s and brand colors stay.

## Verify Home Screen

Delete app → reinstall on iOS 26+. Customise wallpaper → Clear/Tinted. Hot reload does not refresh the launcher icon.
