import Flutter
import UIKit

/// Registers a Flutter platform view backed by Apple's native Liquid Glass
/// material (`UIGlassEffect`, iOS 26+). Purely decorative — user interaction
/// is disabled so all taps are handled by the Flutter widgets layered above.
///
/// Each view is configured from its creation params and afterwards updated
/// in place through the `ios_liquid_glass/native_glass` channel. Style,
/// corner-radius and interface-style changes never tear the view down, so
/// they can't flash an empty frame.
final class NativeGlassViewFactory: NSObject, FlutterPlatformViewFactory {
  private let channel: FlutterMethodChannel
  private let views = NSMapTable<NSNumber, NativeGlassView>.strongToWeakObjects()

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(
      name: "ios_liquid_glass/native_glass",
      binaryMessenger: messenger
    )
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    let view = NativeGlassView(frame: frame, arguments: args)
    views.setObject(view, forKey: NSNumber(value: viewId))
    return view
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "update" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let params = call.arguments as? [String: Any],
          let id = params["id"] as? NSNumber else {
      result(FlutterError(code: "bad_args", message: "update requires an id", details: nil))
      return
    }
    // A view disposed while the message was in flight is simply gone.
    views.object(forKey: id)?.apply(params)
    result(nil)
  }
}

final class NativeGlassView: NSObject, FlutterPlatformView {
  private let container: UIView
  private let effectView: UIVisualEffectView
  private var config: GlassConfig?

  init(frame: CGRect, arguments args: Any?) {
    container = UIView(frame: frame)
    container.backgroundColor = .clear
    container.isUserInteractionEnabled = false
    container.clipsToBounds = true
    container.layer.cornerCurve = .continuous

    effectView = UIVisualEffectView(effect: nil)
    effectView.frame = container.bounds
    effectView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    effectView.isUserInteractionEnabled = false
    effectView.clipsToBounds = true
    effectView.layer.cornerCurve = .continuous
    effectView.backgroundColor = .clear
    container.addSubview(effectView)

    super.init()
    apply(args as? [String: Any] ?? [:])
  }

  func view() -> UIView {
    return container
  }

  /// Applies creation params or a runtime update, touching only what
  /// changed — re-assigning an unchanged effect re-renders the material for
  /// nothing.
  func apply(_ params: [String: Any]) {
    let next = GlassConfig(params)
    let previous = config
    config = next

    if previous?.cornerRadius != next.cornerRadius {
      container.layer.cornerRadius = next.cornerRadius
      effectView.layer.cornerRadius = next.cornerRadius
    }
    if previous?.interfaceStyle != next.interfaceStyle {
      // Trait overrides flow down to the effect view and show in the next
      // frame. The glass still adapts to the brightness of what's behind it
      // and animates toward that afterwards.
      container.overrideUserInterfaceStyle = next.interfaceStyle
    }
    if previous?.effectSignature != next.effectSignature {
      effectView.effect = Self.makeEffect(next)
    }
  }

  private static func makeEffect(_ config: GlassConfig) -> UIVisualEffect {
    if #available(iOS 26.0, *) {
      let glass = UIGlassEffect(style: config.variant == "clear" ? .clear : .regular)
      glass.isInteractive = config.interactive
      if let tintArgb = config.tintArgb {
        glass.tintColor = color(fromArgb: tintArgb)
      }
      return glass
    }
    // Defensive fallback; Dart only instantiates this view when
    // LiquidGlassPlatform.supportsNativeGlass is true (iOS 26+).
    return UIBlurEffect(style: .systemUltraThinMaterial)
  }

  private static func color(fromArgb argb: UInt32) -> UIColor {
    UIColor(
      red: CGFloat((argb >> 16) & 0xFF) / 255.0,
      green: CGFloat((argb >> 8) & 0xFF) / 255.0,
      blue: CGFloat(argb & 0xFF) / 255.0,
      alpha: CGFloat((argb >> 24) & 0xFF) / 255.0
    )
  }
}

/// A view configuration parsed from creation params or an `update` call.
/// Missing keys fall back to the Dart-side defaults.
private struct GlassConfig {
  let cornerRadius: CGFloat
  let variant: String
  let interactive: Bool
  let tintArgb: UInt32?
  let interfaceStyle: UIUserInterfaceStyle

  init(_ params: [String: Any]) {
    cornerRadius = CGFloat((params["cornerRadius"] as? NSNumber)?.doubleValue ?? 32.0)
    variant = params["variant"] as? String ?? "regular"
    interactive = params["interactive"] as? Bool ?? true
    tintArgb = (params["tintColor"] as? NSNumber)?.uint32Value
    switch params["interfaceStyle"] as? String {
    case "light": interfaceStyle = .light
    case "dark": interfaceStyle = .dark
    default: interfaceStyle = .unspecified
    }
  }

  /// Everything baked into the `UIGlassEffect` instance itself.
  var effectSignature: String {
    "\(variant)|\(interactive)|\(tintArgb.map { String($0) } ?? "none")"
  }
}
