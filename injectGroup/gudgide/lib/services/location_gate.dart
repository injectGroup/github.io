import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:gudgide/core/constants.dart';

/// Hard ceiling for the GPS fix only (not the OS permission dialog).
///
/// Why: on web, `geolocator_web` maps `LocationSettings.timeLimit` with
/// `inMicroseconds` into the browser `PositionOptions.timeout` (ms), so a
/// 20s limit becomes ~5.5h. `requestPermission()` also awaits a full
/// `getCurrentPosition()` with a ~1-day browser timeout. Without a Dart
/// timeout the onboarding button sticks on “Finding you…”.
///
/// On iOS/Android the system permission sheet must wait for the user — wrapping
/// that sheet in this ceiling made Share my location time out with no prompt.
const Duration _locationFixTimeout = Duration(seconds: 18);

/// iOS MethodChannel that uses the modern authorization delegate + settings URLs.
const MethodChannel _iosLocationGateChannel =
    MethodChannel('gudgide/location_gate');

/// Why the allow-location gate could not return a fix.
enum LocationAccessBlock {
  /// Device location services / GPS master switch is off.
  servicesDisabled,

  /// User denied once; system may still re-prompt on some platforms.
  permissionDenied,

  /// User chose Don’t Allow / denied forever — only app settings can recover.
  permissionDeniedForever,

  /// Permission granted (or not needed) but the GPS fix exceeded the ceiling.
  timedOut,

  /// Catch-all (platform error, unable to determine, etc.).
  unavailable,
}

/// Outcome of one location gate attempt.
class LocationRequestResult {
  const LocationRequestResult.success(this.fix) : block = null;

  const LocationRequestResult.blocked(this.block) : fix = null;

  final LocationFix? fix;
  final LocationAccessBlock? block;

  bool get isSuccess => fix != null;
}

/// Result of a successful device location request for the onboarding gate.
class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  /// Approximate NG / UK boxes only — elsewhere returns null so the user confirms.
  Corridor? get inferredCorridor {
    if (_inNigeria(latitude, longitude)) return Corridor.nigeria;
    if (_inUnitedKingdom(latitude, longitude)) return Corridor.uk;
    return null;
  }

  String get regionLabel {
    switch (inferredCorridor) {
      case Corridor.nigeria:
        return 'Nigeria';
      case Corridor.uk:
        return 'United Kingdom';
      case null:
    }
    return 'outside Nigeria and the United Kingdom';
  }

  /// Coarse ISO alpha-2 from GPS boxes (NG/GB only). Null outside those boxes.
  String? get gpsCountryIso {
    switch (inferredCorridor) {
      case Corridor.nigeria:
        return 'NG';
      case Corridor.uk:
        return 'GB';
      case null:
        return null;
    }
  }
}

bool _inNigeria(double lat, double lng) =>
    lat >= 4.2 && lat <= 13.9 && lng >= 2.6 && lng <= 14.7;

bool _inUnitedKingdom(double lat, double lng) =>
    lat >= 49.8 && lat <= 60.9 && lng >= -8.7 && lng <= 1.9;

/// Requests device location for corridor routing. Injectable for tests.
abstract class LocationGateClient {
  Future<LocationFix?> requestLocation();

  /// Same attempt as [requestLocation], with a typed failure reason.
  Future<LocationRequestResult> requestLocationDetailed();

  /// Opens system location settings or the app’s settings page so the user
  /// can allow gudgide. No-op / false on web where these APIs do not apply.
  Future<bool> openDeviceLocationSettings({
    LocationAccessBlock? block,
  });
}

/// Production client using the platform Geolocation / Geolocator APIs.
class GeolocatorLocationGate implements LocationGateClient {
  @override
  Future<LocationFix?> requestLocation() async {
    final result = await requestLocationDetailed();
    return result.fix;
  }

  @override
  Future<LocationRequestResult> requestLocationDetailed() async {
    try {
      if (kIsWeb) {
        // Why: web permission + getCurrentPosition can hang for a browser day.
        return await _requestLocationUnbounded()
            .timeout(_locationFixTimeout);
      }
      // Native: never time out the OS permission sheet — only the GPS fix.
      return await _requestLocationUnbounded();
    } on TimeoutException {
      debugPrint(
        'Location gate timed out after ${_locationFixTimeout.inSeconds}s',
      );
      return const LocationRequestResult.blocked(LocationAccessBlock.timedOut);
    }
  }

  @override
  Future<bool> openDeviceLocationSettings({
    LocationAccessBlock? block,
  }) async {
    if (kIsWeb) return false;

    // Why: re-check live state so Settings opens for the current failure mode,
    // not a stale block from an earlier attempt.
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    final permission = await _checkPermission();

    final resolved = block ??
        (!serviceEnabled
            ? LocationAccessBlock.servicesDisabled
            : (permission == LocationPermission.deniedForever
                ? LocationAccessBlock.permissionDeniedForever
                : permission == LocationPermission.denied
                    ? LocationAccessBlock.permissionDenied
                    : LocationAccessBlock.timedOut));

    switch (resolved) {
      case LocationAccessBlock.servicesDisabled:
        return _openLocationServicesSettings();
      case LocationAccessBlock.permissionDenied:
      case LocationAccessBlock.permissionDeniedForever:
        return _openAppSettings();
      case LocationAccessBlock.timedOut:
      case LocationAccessBlock.unavailable:
        if (!serviceEnabled) return _openLocationServicesSettings();
        if (permission == LocationPermission.denied ||
            permission == LocationPermission.deniedForever) {
          return _openAppSettings();
        }
        // Permission already allowed but no fix — open Location Services.
        return _openLocationServicesSettings();
    }
  }

  Future<LocationRequestResult> _requestLocationUnbounded() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return const LocationRequestResult.blocked(
        LocationAccessBlock.servicesDisabled,
      );
    }

    var permission = await _checkPermission();
    debugPrint('Location gate: permission=$permission');

    // Why: web `requestPermission` already performs getCurrentPosition and
    // can hang after the user grants access. Prefer a single timed position
    // request (which also prompts) when permission is still "denied".
    if (permission == LocationPermission.denied) {
      if (kIsWeb) {
        // Fall through to getCurrentPosition — Chrome shows the prompt there.
      } else {
        permission = await _requestPermission();
        debugPrint('Location gate: after request permission=$permission');
      }
    }

    if (!kIsWeb) {
      if (permission == LocationPermission.deniedForever) {
        return const LocationRequestResult.blocked(
          LocationAccessBlock.permissionDeniedForever,
        );
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.unableToDetermine) {
        return const LocationRequestResult.blocked(
          LocationAccessBlock.permissionDenied,
        );
      }
    } else if (permission == LocationPermission.deniedForever) {
      return const LocationRequestResult.blocked(
        LocationAccessBlock.permissionDeniedForever,
      );
    }

    // Why: Simulator / cold GPS often already has a cached fix — prefer it
    // before waiting on a fresh reading that can hit the ceiling.
    // Web: geolocator_web throws UnsupportedError for getLastKnownPosition —
    // that crash aborted Find me before the browser prompt could appear.
    if (!kIsWeb) {
      try {
        final lastKnown = await Geolocator.getLastKnownPosition();
        if (lastKnown != null) {
          return LocationRequestResult.success(
            LocationFix(
              latitude: lastKnown.latitude,
              longitude: lastKnown.longitude,
            ),
          );
        }
      } catch (e, st) {
        debugPrint('Location gate lastKnown skipped: $e\n$st');
      }
    }

    try {
      // Low accuracy prefers Wi‑Fi / IP on desktop so Chrome resolves faster.
      // On web this is also what shows the browser Allow location prompt when
      // Permissions API still reports "denied" (not yet decided / promptable).
      final position = await Geolocator.getCurrentPosition(
        locationSettings: LocationSettings(
          accuracy: LocationAccuracy.low,
          // Why: native only — web maps timeLimit incorrectly (see file header).
          timeLimit: kIsWeb ? null : const Duration(seconds: 15),
        ),
      ).timeout(_locationFixTimeout);
      return LocationRequestResult.success(
        LocationFix(
          latitude: position.latitude,
          longitude: position.longitude,
        ),
      );
    } on TimeoutException {
      debugPrint(
        'Location gate GPS fix timed out after ${_locationFixTimeout.inSeconds}s',
      );
      return const LocationRequestResult.blocked(LocationAccessBlock.timedOut);
    } on PermissionDeniedException catch (e, st) {
      debugPrint('Location gate permission denied: $e\n$st');
      return const LocationRequestResult.blocked(
        LocationAccessBlock.permissionDenied,
      );
    } catch (e, st) {
      // Why: web PositionError / user dismiss often arrives as a generic error.
      debugPrint('Location gate getCurrentPosition failed: $e\n$st');
      if (kIsWeb) {
        return const LocationRequestResult.blocked(
          LocationAccessBlock.permissionDenied,
        );
      }
      return const LocationRequestResult.blocked(
        LocationAccessBlock.unavailable,
      );
    }
  }

  Future<LocationPermission> _checkPermission() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        final status = await _iosLocationGateChannel
            .invokeMethod<String>('checkPermission');
        return _permissionFromIosStatus(status);
      } on MissingPluginException {
        // Fall through to Geolocator when the channel is not registered yet.
      } on PlatformException catch (e, st) {
        debugPrint('Location gate iOS checkPermission failed: $e\n$st');
      }
    }
    return Geolocator.checkPermission();
  }

  Future<LocationPermission> _requestPermission() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        final status = await _iosLocationGateChannel
            .invokeMethod<String>('requestWhenInUsePermission');
        return _permissionFromIosStatus(status);
      } on MissingPluginException {
        // Fall through.
      } on PlatformException catch (e, st) {
        debugPrint('Location gate iOS requestPermission failed: $e\n$st');
        rethrow;
      }
    }
    return Geolocator.requestPermission();
  }

  Future<bool> _openAppSettings() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        final opened = await _iosLocationGateChannel
            .invokeMethod<bool>('openAppSettings');
        if (opened != null) return opened;
      } on MissingPluginException {
        // Fall through.
      } on PlatformException catch (e, st) {
        debugPrint('Location gate iOS openAppSettings failed: $e\n$st');
      }
    }
    return Geolocator.openAppSettings();
  }

  Future<bool> _openLocationServicesSettings() async {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      try {
        final opened = await _iosLocationGateChannel
            .invokeMethod<bool>('openLocationServicesSettings');
        if (opened != null) return opened;
      } on MissingPluginException {
        // Fall through.
      } on PlatformException catch (e, st) {
        debugPrint(
          'Location gate iOS openLocationServicesSettings failed: $e\n$st',
        );
      }
    }
    return Geolocator.openLocationSettings();
  }

  LocationPermission _permissionFromIosStatus(String? status) {
    switch (status) {
      case 'whileInUse':
        return LocationPermission.whileInUse;
      case 'always':
        return LocationPermission.always;
      case 'deniedForever':
        return LocationPermission.deniedForever;
      case 'denied':
      default:
        return LocationPermission.denied;
    }
  }
}

/// Deterministic client for widget tests and offline demos.
class FakeLocationGate implements LocationGateClient {
  FakeLocationGate({
    this.fix = const LocationFix(latitude: 6.5244, longitude: 3.3792),
    this.block,
  });

  final LocationFix? fix;
  final LocationAccessBlock? block;

  bool openedSettings = false;
  LocationAccessBlock? lastOpenedForBlock;

  @override
  Future<LocationFix?> requestLocation() async => fix;

  @override
  Future<LocationRequestResult> requestLocationDetailed() async {
    if (fix != null) return LocationRequestResult.success(fix);
    return LocationRequestResult.blocked(
      block ?? LocationAccessBlock.unavailable,
    );
  }

  @override
  Future<bool> openDeviceLocationSettings({
    LocationAccessBlock? block,
  }) async {
    openedSettings = true;
    lastOpenedForBlock = block;
    return true;
  }
}
