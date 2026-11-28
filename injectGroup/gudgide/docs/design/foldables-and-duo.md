# Foldables & iPhone Duo readiness

**Status:** Tier 2 adaptive target (includes Play Tier 3 floor)  
**Code:** [`lib/core/adaptive/`](../../lib/core/adaptive/), [`lib/app_shell.dart`](../../lib/app_shell.dart)  
**Contract:** Shell section cards stay unchanged — only navigation chrome and multi-pane adapt.

## Goal

Resize cleanly on iPhone Duo (outer / inner / folded poses) and Android foldables (FLAT, HALF_OPENED tabletop/book, dual-screen hinges). Compact keeps the liquid bottom nav; medium+ or a separating vertical hinge uses a side rail; high-value tabs use TwoPane when expanded.

## Official resources

### Apple — iPhone Duo

| Resource | URL |
| --- | --- |
| Get Ready for iPhone Duo (hub) | https://developer.apple.com/iphone-duo/ |
| Prepare checklist (resizability skill + Device Hub) | https://developer.apple.com/iphone-duo/prepare/ |
| Preparing your app for iPhone Duo (tech) | https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo |
| Designing for iPhone Duo (HIG) | https://developer.apple.com/design/human-interface-guidelines/designing-for-iphone-duo |
| News: submit + Apr 2027 screenshots | https://developer.apple.com/news/?id=kkphp5qo |
| App Store screenshot specs | https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/ |
| Tech Talk: Prepare your app | https://developer.apple.com/videos/play/tech-talks/111461/ |
| Tech Talk: adaptive layouts / poses | https://developer.apple.com/videos/play/tech-talks/111463/ |
| Export Xcode Duo skill | `xcrun agent skills export` then ask “get my app ready for iPhone Duo” |

### Android — foldables & dual-screen

| Resource | URL |
| --- | --- |
| Learn about foldables | https://developer.android.com/develop/adaptive-apps/guides/foldables/learn-about-foldables |
| Make your app fold aware | https://developer.android.com/develop/adaptive-apps/guides/foldables/make-your-app-fold-aware |
| Foldables quality guidelines | https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/experiences/foldables |
| Adaptive app quality (tiers) | https://developer.android.com/docs/quality-guidelines/adaptive-app-quality |
| Google Play adaptive standards | https://developer.android.com/blog/posts/google-play-adaptive-quality-standards |
| Capture foldable Play screenshots | https://developer.android.com/google/play/requirements/screenshots-android-cli |
| Phones / tablets / foldables overview | https://developer.android.com/develop/ui/compose/layouts/adaptive |
| Surface Duo emulator | https://learn.microsoft.com/en-us/dual-screen/android/emulator/ |
| Flutter Dual Screen / TwoPane | https://github.com/microsoft/flutter-dualscreen |
| Flutter MediaQuery displayFeatures | https://api.flutter.dev/flutter/widgets/MediaQueryData/displayFeatures.html |
| Samsung Foldables & large screens | https://developer.samsung.com/one-ui/foldable/foldable.html |

## Flutter ↔ platform mapping

| Platform concept | gudgide Flutter equivalent |
| --- | --- |
| Size classes | `AdaptiveWindow` + breakpoints in `lib/core/adaptive/breakpoints.dart` |
| Don’t use orientation for layout | Prefer width vs height / `displayFeatures`; see passport & id-card |
| Reserved region / fold / hinge | `FoldingInfo.fromMediaQuery` (`folding_info.dart`) |
| Arrangement across fold | `dual_screen` `TwoPane` + `AdaptiveWindow.useTwoPane` |
| Vertical system tab bars (Duo) | Custom `NavigationRail` in `AppShell` (liquid nav does not auto-verticalize) |
| Jetpack postures | `FoldingInfo.isTabletop` / `isBook` from half-opened + axis |
| App continuity | `IndexedStack` tab state; avoid dispose-on-resize |

## Breakpoints

| Token | Min width (logical px) | Shell chrome |
| --- | --- | --- |
| `compact` | &lt; 600 | Liquid bottom nav |
| `medium` | ≥ 600 | NavigationRail |
| `expanded` | ≥ 840 | NavigationRail + prefer TwoPane |

Also use side rail when `FoldingInfo.hasSeparatingVerticalHinge` even below 600 (spanned dual-screen).

Admin panel grids map prior magic numbers onto these tokens (`medium` ≈ 560–720, `expanded` ≈ 840+).

## Store deadlines (April 2027)

- **App Store:** iPhone Duo screenshots required for apps built with iOS 27.1 SDK or later.
  - Outer: 1398 × 2034 / 2034 × 1398
  - Inner: 2007 × 2853 / 2853 × 2007
- **Google Play:** ≥ Tier 3 adaptive quality; 3 foldable screenshots (1:1 unfolded, 4:3 unfolded, folded 10:16).

## Device Hub & foldable AVD smoke matrix

### iOS (Xcode 27.1 Device Hub)

| Pose | Check |
| --- | --- |
| Outer closed portrait | Compact shell; bottom nav; no clipped primary CTAs |
| Inner open portrait | Rail or wide layout; content fills; no letterbox |
| Inner open landscape | Rail; bars usable; sheets clear of fold |
| Partially folded (book) | Important controls not under crease; TwoPane if hinge reported |
| Fold / unfold mid-session | Tab index, scroll, and form text preserved (`IndexedStack`) |

### Android (Studio AVDs)

| Device profile | Check |
| --- | --- |
| Foldable 1:1 inner | Full window Tier 3; rail when unfolded; state on fold |
| Foldable 4:3 inner | Same; capture 4:3 + folded 10:16 shots |
| Pixel Fold / Surface Duo emulator | Hinge-separating TwoPane; dialogs not over hinge |
| Multi-window resize | No crash; shell switches chrome at breakpoint |

### Capture checklist

- [ ] App Store Connect: Duo outer + inner screenshots
- [ ] Play Console: foldable 1:1, 4:3, folded portrait
- [ ] Manual: Chat · Discover · Journey · Workspace · Profile · Admin on unfolded
- [ ] Passport two-page spread on vertical hinge / wide aspect
- [ ] Keyboard open: nav hidden; no dead band under fields

## Audit anti-patterns

1. Hardcoded phone screen sizes (`UIScreen.main.bounds`, fixed 390×844 layouts)
2. Layout from `MediaQuery.orientationOf` alone (prefer size + `displayFeatures`)
3. Single-shot size read at launch that never updates after fold
4. Primary taps / text centered on a separating hinge
5. Disposing tab state when window size changes

## Out of scope (this pass)

- Enabling iPad `TARGETED_DEVICE_FAMILY`
- Tier-1 PiP / multi-instance / rear-camera selfie continuity
- Replacing liquid glass with Apple system vertical tab chrome
