import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Why: register after plugins so onboarding can use the modern iOS
    // permission + settings channel when Geolocator's Apple callbacks stall.
    if let registrar =
      engineBridge.pluginRegistry.registrar(forPlugin: "gudgide.LocationGateChannel")
    {
      LocationGateChannel.register(with: registrar)
    }
  }
}
