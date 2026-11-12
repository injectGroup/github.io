import 'package:geolocator/geolocator.dart';
import 'package:gudgide/core/constants.dart';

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
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return null;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    final denied = permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever ||
        permission == LocationPermission.unableToDetermine;
    if (denied) {
      return null;
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 20),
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
