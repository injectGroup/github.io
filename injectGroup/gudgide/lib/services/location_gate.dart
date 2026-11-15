import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:gudgide/core/constants.dart';

/// Hard ceiling for the whole location attempt (permission + fix).
///
/// Why: on web, `geolocator_web` maps `LocationSettings.timeLimit` with
/// `inMicroseconds` into the browser `PositionOptions.timeout` (ms), so a
/// 20s limit becomes ~5.5h. `requestPermission()` also awaits a full
/// `getCurrentPosition()` with a ~1-day browser timeout. Without a Dart
/// timeout the onboarding button sticks on “Finding you…”.
const Duration _locationAttemptTimeout = Duration(seconds: 18);

/// Why the allow-location gate could not return a fix.
enum LocationAccessBlock {
  /// Device location services / GPS master switch is off.
  servicesDisabled,

  /// User denied once; system may still re-prompt on some platforms.
  permissionDenied,

  /// User chose Don’t Allow / denied forever — only app settings can recover.
  permissionDeniedForever,

  /// Permission + fix attempt exceeded [_locationAttemptTimeout].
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
        return 'outside Nigeria and the United Kingdom';
    }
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
      return await _requestLocationUnbounded()
          .timeout(_locationAttemptTimeout);
    } on TimeoutException {
      debugPrint(
        'Location gate timed out after ${_locationAttemptTimeout.inSeconds}s',
      );
      return const LocationRequestResult.blocked(LocationAccessBlock.timedOut);
    }
  }

  @override
  Future<bool> openDeviceLocationSettings({
    LocationAccessBlock? block,
  }) async {
    if (kIsWeb) return false;
    // Why: master location off → OS Location settings; permission blocked →
    // app Settings so the user can enable Location for gudgide.
    switch (block) {
      case LocationAccessBlock.servicesDisabled:
        return Geolocator.openLocationSettings();
      case LocationAccessBlock.permissionDenied:
      case LocationAccessBlock.permissionDeniedForever:
      case LocationAccessBlock.timedOut:
      case LocationAccessBlock.unavailable:
      case null:
        return Geolocator.openAppSettings();
    }
  }

  Future<LocationRequestResult> _requestLocationUnbounded() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return const LocationRequestResult.blocked(
        LocationAccessBlock.servicesDisabled,
      );
    }

    var permission = await Geolocator.checkPermission();

    // Why: web `requestPermission` already performs getCurrentPosition and
    // can hang after the user grants access. Prefer a single timed position
    // request (which also prompts) when permission is still "denied".
    if (permission == LocationPermission.denied) {
      if (kIsWeb) {
        // Fall through to getCurrentPosition — Chrome shows the prompt there.
      } else {
        permission = await Geolocator.requestPermission();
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

    // Low accuracy prefers Wi‑Fi / IP on desktop so Chrome resolves faster.
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return LocationRequestResult.success(
      LocationFix(
        latitude: position.latitude,
        longitude: position.longitude,
      ),
    );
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
