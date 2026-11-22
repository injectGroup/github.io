# gudgide fork of ios_liquid_glass 0.10.0

Vendored so we can clear `NativeTabShellBridge`'s MethodChannel in
`detachFromEngine`. Upstream left the singleton channel bound after the
Flutter engine recycled, which logged a continuous
`Communicating on a dead channel` stream on iOS.

When upgrading, re-apply the `detachMessenger()` change in
`ios/Classes/IosLiquidGlassPlugin.swift` and
`ios/Classes/NativeTabShellViewController.swift`.
