import CoreLocation
import Flutter
import UIKit

/// Why: geolocator_apple still relies on the deprecated
/// `locationManager:didChangeAuthorizationStatus:` callback. On newer iOS
/// simulators/devices the modern `locationManagerDidChangeAuthorization`
/// path is what actually completes, so a Dart-only request can hang with no
/// system prompt completion — and both Geolocator settings APIs open the same
/// generic app Settings URL. This channel owns permission + settings for iOS.
final class LocationGateChannel: NSObject, FlutterPlugin, CLLocationManagerDelegate {
  static let channelName = "gudgide/location_gate"

  private let locationManager = CLLocationManager()
  private var permissionResult: FlutterResult?
  private var waitingForPermission = false

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = LocationGateChannel()
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    instance.channel = channel
    registrar.addMethodCallDelegate(instance, channel: channel)
    // Why: publish so Flutter can call detachFromEngine on hot restart / engine
    // recycle and we can drop a pending FlutterResult + CLLocationManager.
    registrar.publish(instance)
  }

  /// Why: UIScene implicit-engine path exposes `applicationRegistrar.messenger()`
  /// (not a full `FlutterPluginRegistrar`) — bind the channel to that live
  /// BinaryMessenger so replies never hit a recycled launch-engine relay.
  static func register(messenger: FlutterBinaryMessenger) {
    sharedBind?.detach()
    let instance = LocationGateChannel()
    sharedBind = instance
    instance.bind(to: messenger)
  }

  private static var sharedBind: LocationGateChannel?

  private var channel: FlutterMethodChannel?

  private func bind(to messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: Self.channelName, binaryMessenger: messenger)
    self.channel = channel
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    detach()
  }

  func detach() {
    waitingForPermission = false
    permissionResult = nil
    locationManager.delegate = nil
    channel?.setMethodCallHandler(nil)
    channel = nil
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "checkPermission":
      result(Self.statusString(for: locationManager.authorizationStatus))
    case "requestWhenInUsePermission":
      requestWhenInUsePermission(result: result)
    case "openAppSettings", "openLocationServicesSettings":
      openAppSettings(result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func requestWhenInUsePermission(result: @escaping FlutterResult) {
    let status = locationManager.authorizationStatus
    if status != .notDetermined {
      result(Self.statusString(for: status))
      return
    }

    if Bundle.main.object(forInfoDictionaryKey: "NSLocationWhenInUseUsageDescription") == nil {
      result(
        FlutterError(
          code: "MISSING_USAGE_DESCRIPTION",
          message: "NSLocationWhenInUseUsageDescription is missing from Info.plist",
          details: nil
        )
      )
      return
    }

    if waitingForPermission {
      result(
        FlutterError(
          code: "REQUEST_IN_PROGRESS",
          message: "A location permission request is already in progress",
          details: nil
        )
      )
      return
    }

    waitingForPermission = true
    permissionResult = result
    locationManager.delegate = self
    locationManager.requestWhenInUseAuthorization()
  }

  /// Why: App Review (guideline 2.5.1) rejects the private `App-Prefs:` and
  /// `Prefs:` schemes. `openSettingsURLString` is the only public deep link, so
  /// both Settings actions open the app's own Settings page, where Location
  /// is one tap away.
  private func openAppSettings(result: @escaping FlutterResult) {
    guard let url = URL(string: UIApplication.openSettingsURLString) else {
      result(false)
      return
    }
    UIApplication.shared.open(url, options: [:]) { success in
      result(success)
    }
  }

  func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
    finishPermissionIfNeeded(status: manager.authorizationStatus)
  }

  func locationManager(
    _ manager: CLLocationManager,
    didChangeAuthorization status: CLAuthorizationStatus
  ) {
    finishPermissionIfNeeded(status: status)
  }

  private func finishPermissionIfNeeded(status: CLAuthorizationStatus) {
    guard waitingForPermission else { return }
    guard status != .notDetermined else { return }
    waitingForPermission = false
    let reply = permissionResult
    permissionResult = nil
    reply?(Self.statusString(for: status))
  }

  private static func statusString(for status: CLAuthorizationStatus) -> String {
    switch status {
    case .notDetermined:
      return "denied"
    case .restricted, .denied:
      return "deniedForever"
    case .authorizedAlways:
      return "always"
    case .authorizedWhenInUse:
      return "whileInUse"
    @unknown default:
      return "denied"
    }
  }
}
