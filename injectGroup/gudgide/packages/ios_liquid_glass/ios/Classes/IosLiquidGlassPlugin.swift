import Flutter
import UIKit

public class IosLiquidGlassPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let factory = NativeGlassViewFactory(messenger: registrar.messenger())
    registrar.register(factory, withId: "ios_liquid_glass/native_glass")

    // Register a plugin instance so Flutter calls `detachFromEngine` on
    // hot restart — otherwise the UIKit tab-bar overlay survives the Dart
    // isolate reset and stays visible on PIN / splash.
    let instance = IosLiquidGlassPlugin()
    let lifecycleChannel = FlutterMethodChannel(
      name: "ios_liquid_glass/plugin",
      binaryMessenger: registrar.messenger()
    )
    registrar.addMethodCallDelegate(instance, channel: lifecycleChannel)

    if #available(iOS 26.0, *) {
      NativeTabShellBridge.shared.attach(messenger: registrar.messenger())
    }
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    result(FlutterMethodNotImplemented)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    if #available(iOS 26.0, *) {
      // Why: uninstall alone left the MethodChannel bound to a torn-down
      // BinaryMessengerRelay; native selectTab / layout callbacks then spammed
      // "Communicating on a dead channel" after engine recycle / flutter run sync.
      NativeTabShellBridge.shared.detachMessenger()
    }
  }
}
