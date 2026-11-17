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

**Where to look:** the iOS **Home Screen launcher icon** only. Liquid Glass does **not** appear inside Flutter chrome (chat, tab bar, sheets).

**Device:** use an **iOS 26+** simulator (e.g. iPhone 17 Pro Max). Older runtimes cannot render Icon Composer glass.

1. Delete the app from the Home Screen, then reinstall (`flutter run` / Xcode). Hot reload does **not** refresh the launcher icon.
2. Leave the running app (go Home) and find **gudgide** — black plate + white handshake mark.
3. On iOS 26+, long-press the wallpaper → **Customise** → try **Clear** / **Tinted**. Default keeps the solid black fill looking mostly opaque; Clear/Tinted is where refraction and glass read clearly next to system icons.
4. Confirm the install shipped layers: `Assets.car` in the installed `Runner.app` should contain `AppIcon.iconstack` and `Handshake`.
