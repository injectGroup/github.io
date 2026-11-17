# iOS Liquid Glass app icon (layers)

Home-screen only. In-app Flutter icons are unchanged.

## Files

| File | Role |
| --- | --- |
| `layer_foreground.png` | Transparent white handshake (1024²) derived from `gudgide_app_icon_1024.png` |
| `layer_foreground.svg` | Potrace vector of the same mark (source for Icon Composer) |
| `ios/Runner/AppIcon.icon` | Active Liquid Glass icon bundle (Icon Composer) |

## Background

Solid black is set in `AppIcon.icon/icon.json` (`fill.solid`) so the system can apply Liquid Glass, Clear, and Tinted appearances. Do not bake glass/blur into the SVG.

## Edit / reopen

1. Open `ios/Runner/AppIcon.icon` in **Icon Composer** (Xcode 26+).
2. Or re-import `layer_foreground.svg`, set black fill, enable glass on the Handshake group, save over `AppIcon.icon`.
3. Keep `ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon` (name without `.icon`).
4. Legacy PNGs live in `Assets.xcassets/AppIconLegacy.appiconset` (not the active app icon).

## Verify on device / simulator

Delete the app from the Home Screen, then reinstall (`flutter run` / Xcode). Hot reload does not refresh the launcher icon. On iOS 26+, long-press wallpaper → Customise to check Default / Dark / Clear / Tinted.
