# Good Guid — agent notes

This project's Baseline target is Baseline Widely available.

The product UI is a Flutter canvas (iOS/Android/Web). Modern Web Guidance applies primarily to the thin `web/` shell (`index.html`, PWA manifest, CDN scripts). Prefer Flutter analogues for forms autofill (`autofillHints`), reduced motion (`MediaQuery.disableAnimations`), and overlays (`showDialog` / bottom sheets)—not HTML `<dialog>` / Popover / CSS-only patterns for in-app chrome.
