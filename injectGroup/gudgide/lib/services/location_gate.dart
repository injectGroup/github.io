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
}

/// Production client using the platform Geolocation / Geolocator APIs.
class GeolocatorLocationGate implements LocationGateClient {
  @override
  Future<LocationFix?> requestLocation() async {
    try {
      return await _requestLocationUnbounded()
          .timeout(_locationAttemptTimeout);
    } on TimeoutException {
      debugPrint(
        'Location gate timed out after ${_locationAttemptTimeout.inSeconds}s',
      );
      return null;
    }
  }

  Future<LocationFix?> _requestLocationUnbounded() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return null;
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
      final denied = permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever ||
          permission == LocationPermission.unableToDetermine;
      if (denied) {
        return null;
      }
    } else if (permission == LocationPermission.deniedForever) {
      return null;
    }

    // Low accuracy prefers Wi‑Fi / IP on desktop so Chrome resolves faster.
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return LocationFix(
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }
}

/// Deterministic client for widget tests and offline demos.
class FakeLocationGate implements LocationGateClient {
  FakeLocationGate({
    this.fix = const LocationFix(latitude: 6.5244, longitude: 3.3792),
  });

  final LocationFix? fix;

  @override
  Future<LocationFix?> requestLocation() async => fix;
}
