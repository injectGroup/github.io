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
    // Why: bind to the implicit engine messenger (UIScene launch path) so
    // permission replies never land on a recycled launch-engine relay
    // ("Communicating on a dead channel").
    LocationGateChannel.register(
      messenger: engineBridge.applicationRegistrar.messenger()
    )
  }
}
