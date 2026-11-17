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
    let channel = FlutterMethodChannel(
      name: channelName,
      binaryMessenger: registrar.messenger()
    )
    let instance = LocationGateChannel()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "checkPermission":
      result(Self.statusString(for: locationManager.authorizationStatus))
    case "requestWhenInUsePermission":
      requestWhenInUsePermission(result: result)
    case "openAppSettings":
      openSettings(preferSystemLocationServices: false, result: result)
    case "openLocationServicesSettings":
      openSettings(preferSystemLocationServices: true, result: result)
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

  private func openSettings(
    preferSystemLocationServices: Bool,
    result: @escaping FlutterResult
  ) {
    // Why: Apple does not publish a stable public deep link. On newer
    // simulators `UIApplication.openSettingsURLString` ("app-settings:") can
    // fail with no navigation, while App-Prefs → Privacy → Location still
    // opens. Prefer the destination that matches the failure mode, then fall
    // back so the button never no-ops.
    let locationServices = "App-Prefs:root=Privacy&path=LOCATION"
    let locationServicesAlt = "Prefs:root=Privacy&path=LOCATION"
    let appSettings = UIApplication.openSettingsURLString

    let candidates: [String]
    if preferSystemLocationServices {
      candidates = [locationServices, locationServicesAlt, appSettings]
    } else {
      candidates = [appSettings, locationServices, locationServicesAlt]
    }

    openFirstAvailable(urls: candidates, result: result)
  }

  private func openFirstAvailable(urls: [String], result: @escaping FlutterResult) {
    guard let raw = urls.first, let url = URL(string: raw) else {
      result(false)
      return
    }

    let remaining = Array(urls.dropFirst())
    // Why: canOpenURL is unreliable for App-Prefs; attempt open and fall back.
    UIApplication.shared.open(url, options: [:]) { success in
      if success {
        result(true)
        return
      }
      if remaining.isEmpty {
        result(false)
        return
      }
      self.openFirstAvailable(urls: remaining, result: result)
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
