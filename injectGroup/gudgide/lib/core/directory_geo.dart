import 'dart:math' as math;

/// Discover Near Me radius presets (miles). `null` means UK-wide / no cap.
/// Why: community-first rings (2 / 5) before town/city (10+) so sparse hubs
/// can start local, then widen when thin.
enum DiscoverRadius {
  mi2(2),
  mi5(5),
  mi10(10),
  mi25(25),
  mi50(50),
  ukWide(null);

  const DiscoverRadius(this.miles);
  final double? miles;

  String get label => switch (this) {
        DiscoverRadius.mi2 => '2 miles',
        DiscoverRadius.mi5 => '5 miles',
        DiscoverRadius.mi10 => '10 miles',
        DiscoverRadius.mi25 => '25 miles',
        DiscoverRadius.mi50 => '50 miles',
        DiscoverRadius.ukWide => 'UK-wide',
      };

  DiscoverRadius get nextWider => switch (this) {
        DiscoverRadius.mi2 => DiscoverRadius.mi5,
        DiscoverRadius.mi5 => DiscoverRadius.mi10,
        DiscoverRadius.mi10 => DiscoverRadius.mi25,
        DiscoverRadius.mi25 => DiscoverRadius.mi50,
        DiscoverRadius.mi50 => DiscoverRadius.ukWide,
        DiscoverRadius.ukWide => DiscoverRadius.ukWide,
      };
}

/// Great-circle distance in miles (WGS84 sphere).
double milesBetween({
  required double lat1,
  required double lng1,
  required double lat2,
  required double lng2,
}) {
  const earthMiles = 3958.7613;
  final rLat1 = _rad(lat1);
  final rLat2 = _rad(lat2);
  final dLat = _rad(lat2 - lat1);
  final dLng = _rad(lng2 - lng1);
  final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(rLat1) *
          math.cos(rLat2) *
          math.sin(dLng / 2) *
          math.sin(dLng / 2);
  final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  return earthMiles * c;
}

double _rad(double deg) => deg * math.pi / 180;

/// Format a short distance label for listing rows.
String formatMiles(double miles) {
  if (miles < 0.1) return 'Nearby';
  if (miles < 10) return '${miles.toStringAsFixed(1)} mi';
  return '${miles.round()} mi';
}
