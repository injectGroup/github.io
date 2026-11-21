import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Structured parts returned with a prediction or place details call.
class PlaceAddressParts {
  const PlaceAddressParts({
    this.houseNumber = '',
    this.street = '',
    this.city = '',
    this.region = '',
    this.postalCode = '',
    this.line2 = '',
    this.fullText = '',
    this.lat,
    this.lng,
  });

  final String houseNumber;
  final String street;
  final String city;
  final String region;
  final String postalCode;
  final String line2;
  final String fullText;
  final double? lat;
  final double? lng;

  bool get hasAny =>
      houseNumber.isNotEmpty ||
      street.isNotEmpty ||
      city.isNotEmpty ||
      region.isNotEmpty ||
      postalCode.isNotEmpty;

  factory PlaceAddressParts.fromMap(Map<String, dynamic> data) {
    return PlaceAddressParts(
      houseNumber: '${data['houseNumber'] ?? ''}'.trim(),
      street: '${data['street'] ?? ''}'.trim(),
      city: '${data['city'] ?? ''}'.trim(),
      region: '${data['region'] ?? ''}'.trim(),
      postalCode: '${data['postalCode'] ?? ''}'.trim(),
      line2: '${data['line2'] ?? ''}'.trim(),
      fullText: '${data['fullText'] ?? ''}'.trim(),
      lat: (data['lat'] as num?)?.toDouble(),
      lng: (data['lng'] as num?)?.toDouble(),
    );
  }
}

/// One address suggestion from Google Places (or Nominatim fallback).
class PlacePrediction {
  const PlacePrediction({
    required this.placeId,
    required this.primaryText,
    required this.secondaryText,
    required this.fullText,
    this.parts = const PlaceAddressParts(),
  });

  final String placeId;
  final String primaryText;
  final String secondaryText;
  final String fullText;
  final PlaceAddressParts parts;

  factory PlacePrediction.fromMap(Map<String, dynamic> data) {
    final parts = PlaceAddressParts.fromMap(data);
    return PlacePrediction(
      placeId: '${data['placeId'] ?? ''}',
      primaryText: '${data['primaryText'] ?? ''}',
      secondaryText: '${data['secondaryText'] ?? ''}',
      fullText: '${data['fullText'] ?? ''}',
      parts: parts,
    );
  }
}

class PlacesAutocompleteResult {
  const PlacesAutocompleteResult({
    required this.predictions,
    required this.source,
  });

  final List<PlacePrediction> predictions;

  /// `google` | `nominatim` | `none` | `error`
  final String source;

  bool get isGoogle => source == 'google';
}

/// Profile address finder — Cloud Function proxy (CORS-safe on Flutter web).
abstract class PlacesClient {
  Future<PlacesAutocompleteResult> autocomplete({
    required String input,
    required String country,
  });

  Future<PlaceAddressParts?> placeDetails({required String placeId});

  /// Reverse-geocode a GPS fix for Find me.
  Future<PlaceAddressParts?> reverseGeocode({
    required double latitude,
    required double longitude,
    required String country,
  });

  /// UK postcode → lat/lng for Discover Near Me.
  Future<({double lat, double lng})?> geocodeUkPostcode(String postalCode);
}

class CloudPlacesClient implements PlacesClient {
  CloudPlacesClient({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  @override
  Future<PlacesAutocompleteResult> autocomplete({
    required String input,
    required String country,
  }) async {
    final trimmed = input.trim();
    if (trimmed.length < 2) {
      return const PlacesAutocompleteResult(
        predictions: [],
        source: 'none',
      );
    }
    try {
      final callable = _functions.httpsCallable('placesAutocomplete');
      final result = await callable.call(<String, dynamic>{
        'input': trimmed,
        'country': country,
      });
      final data = _asStringKeyedMap(result.data);
      if (data == null) {
        debugPrint('placesAutocomplete: unexpected payload ${result.data}');
        return const PlacesAutocompleteResult(
          predictions: [],
          source: 'error',
        );
      }
      final list = <PlacePrediction>[];
      final raw = data['predictions'];
      if (raw is List) {
        for (final row in raw) {
          final map = _asStringKeyedMap(row);
          if (map != null) {
            list.add(PlacePrediction.fromMap(map));
          }
        }
      }
      return PlacesAutocompleteResult(
        predictions: list,
        source: '${data['source'] ?? 'none'}',
      );
    } on FirebaseFunctionsException catch (e, st) {
      debugPrint('placesAutocomplete failed: ${e.code} ${e.message}\n$st');
      return const PlacesAutocompleteResult(
        predictions: [],
        source: 'error',
      );
    } catch (e, st) {
      debugPrint('placesAutocomplete failed: $e\n$st');
      return const PlacesAutocompleteResult(
        predictions: [],
        source: 'error',
      );
    }
  }

  @override
  Future<PlaceAddressParts?> placeDetails({required String placeId}) async {
    final id = placeId.trim();
    // Why: osm / photon suggestions already carry components; pc: resolves coords.
    if (id.isEmpty || id.startsWith('osm:') || id.startsWith('photon:')) {
      return null;
    }
    try {
      final callable = _functions.httpsCallable('placesPlaceDetails');
      final result = await callable.call(<String, dynamic>{'placeId': id});
      final data = _asStringKeyedMap(result.data);
      if (data == null || data['ok'] != true) return null;
      return PlaceAddressParts.fromMap(data);
    } catch (e, st) {
      debugPrint('placesPlaceDetails failed: $e\n$st');
      return null;
    }
  }

  @override
  Future<({double lat, double lng})?> geocodeUkPostcode(String postalCode) async {
    final code = postalCode.trim();
    if (code.isEmpty) return null;
    try {
      final callable = _functions.httpsCallable('placesGeocode');
      final result = await callable.call(<String, dynamic>{
        'postalCode': code,
        'country': 'uk',
      });
      final data = _asStringKeyedMap(result.data);
      if (data == null || data['ok'] != true) return null;
      final lat = (data['lat'] as num?)?.toDouble();
      final lng = (data['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) return null;
      return (lat: lat, lng: lng);
    } catch (e, st) {
      debugPrint('placesGeocode failed: $e\n$st');
      return null;
    }
  }

  @override
  Future<PlaceAddressParts?> reverseGeocode({
    required double latitude,
    required double longitude,
    required String country,
  }) async {
    try {
      final callable = _functions.httpsCallable('placesReverseGeocode');
      final result = await callable.call(<String, dynamic>{
        'latitude': latitude,
        'longitude': longitude,
        'country': country,
      });
      final data = _asStringKeyedMap(result.data);
      if (data == null || data['ok'] != true) {
        debugPrint('placesReverseGeocode: not ok ${result.data}');
        return null;
      }
      return PlaceAddressParts.fromMap(data);
    } on FirebaseFunctionsException catch (e, st) {
      debugPrint('placesReverseGeocode failed: ${e.code} ${e.message}\n$st');
      return null;
    } catch (e, st) {
      debugPrint('placesReverseGeocode failed: $e\n$st');
      return null;
    }
  }
}

/// Why: Cloud Functions payloads on web/iOS can arrive as maps with dynamic
/// keys (or nested JS maps). A hard `as Map` cast throws and looked like
/// "search broken" with an empty result list + error source.
Map<String, dynamic>? _asStringKeyedMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, dynamic val) => MapEntry('$key', val));
  }
  return null;
}

/// Offline / widget-test stand-in with a few UK + NG samples.
class FakePlacesClient implements PlacesClient {
  @override
  Future<PlacesAutocompleteResult> autocomplete({
    required String input,
    required String country,
  }) async {
    final q = input.trim().toLowerCase();
    if (q.length < 2) {
      return const PlacesAutocompleteResult(predictions: [], source: 'none');
    }
    final isNg = country == 'nigeria' || country == 'ng';
    final pool = isNg
        ? const [
            PlacePrediction(
              placeId: 'fake-ng-1',
              primaryText: '24 Moleye Street',
              secondaryText: 'Yaba, Lagos, Nigeria',
              fullText: '24 Moleye Street, Yaba, Lagos, Nigeria',
              parts: PlaceAddressParts(
                houseNumber: '24',
                street: 'Moleye Street',
                city: 'Lagos',
                region: 'Lagos',
                fullText: '24 Moleye Street, Yaba, Lagos, Nigeria',
              ),
            ),
            PlacePrediction(
              placeId: 'fake-ng-2',
              primaryText: 'Victoria Island',
              secondaryText: 'Lagos, Nigeria',
              fullText: 'Victoria Island, Lagos, Nigeria',
              parts: PlaceAddressParts(
                street: 'Victoria Island',
                city: 'Lagos',
                region: 'Lagos',
                fullText: 'Victoria Island, Lagos, Nigeria',
              ),
            ),
          ]
        : const [
            PlacePrediction(
              placeId: 'fake-uk-1',
              primaryText: '10 Downing Street',
              secondaryText: 'London SW1A 2AA, UK',
              fullText: '10 Downing Street, London SW1A 2AA, UK',
              parts: PlaceAddressParts(
                houseNumber: '10',
                street: 'Downing Street',
                city: 'London',
                postalCode: 'SW1A 2AA',
                fullText: '10 Downing Street, London SW1A 2AA, UK',
              ),
            ),
            PlacePrediction(
              placeId: 'fake-uk-2',
              primaryText: 'Suit 15 Woodfield Business Centre',
              secondaryText: 'Carr Hill, Doncaster DN4 8DE, UK',
              fullText:
                  'Suit 15 Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE, UK',
              parts: PlaceAddressParts(
                houseNumber: '15',
                street: 'Woodfield Business Centre',
                line2: 'Carr Hill',
                city: 'Doncaster',
                postalCode: 'DN4 8DE',
                fullText:
                    'Suit 15 Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE, UK',
              ),
            ),
          ];
    final tokens = q
        .toLowerCase()
        .split(RegExp(r'[^a-z0-9]+'))
        .where((t) => t.length >= 3)
        .toList();
    final hits = pool.where((p) {
      final hay = p.fullText.toLowerCase();
      if (hay.contains(q) || p.primaryText.toLowerCase().contains(q)) {
        return true;
      }
      // Why: tolerate mistypes like woodfiled / center / hil against the sample.
      if (tokens.isEmpty) return false;
      var hits = 0;
      for (final t in tokens) {
        if (hay.contains(t)) {
          hits += 1;
          continue;
        }
        for (final word in hay.split(RegExp(r'[^a-z0-9]+'))) {
          if (word.length >= 5 &&
              t.length >= 5 &&
              (word.startsWith(t.substring(0, t.length.clamp(0, 5))) ||
                  t.startsWith(word.substring(0, word.length.clamp(0, 5))))) {
            hits += 1;
            break;
          }
        }
      }
      return hits >= (tokens.length >= 4 ? 2 : 1);
    }).toList();
    return PlacesAutocompleteResult(
      predictions: hits.isEmpty ? const [] : hits,
      source: 'nominatim',
    );
  }

  @override
  Future<PlaceAddressParts?> placeDetails({required String placeId}) async {
    // Why: look up by id directly — autocomplete filters can hide short queries.
    final uk = await autocomplete(input: 'Downing', country: 'uk');
    final ng = await autocomplete(input: 'Moleye', country: 'ng');
    for (final p in [...uk.predictions, ...ng.predictions]) {
      if (p.placeId == placeId) return p.parts;
    }
    return null;
  }

  @override
  Future<PlaceAddressParts?> reverseGeocode({
    required double latitude,
    required double longitude,
    required String country,
  }) async {
    final isNg = country == 'nigeria' || country == 'ng';
    if (isNg) {
      return const PlaceAddressParts(
        houseNumber: '24',
        street: 'Moleye Street',
        city: 'Lagos',
        region: 'Lagos',
        fullText: '24 Moleye Street, Yaba, Lagos, Nigeria',
      );
    }
    return const PlaceAddressParts(
      houseNumber: '15',
      street: 'Woodfield Business Centre',
      line2: 'Carr Hill',
      city: 'Doncaster',
      postalCode: 'DN4 8DE',
      fullText:
          'Suit 15 Woodfield Business Centre, Carr Hill, Doncaster DN4 8DE, UK',
      lat: 53.508,
      lng: -1.128,
    );
  }

  @override
  Future<({double lat, double lng})?> geocodeUkPostcode(String postalCode) async {
    final code = postalCode.trim().toUpperCase().replaceAll(' ', '');
    if (code.startsWith('SW1')) return (lat: 51.5034, lng: -0.1276);
    if (code.startsWith('WC1')) return (lat: 51.52, lng: -0.1246);
    if (code.startsWith('DN4')) return (lat: 53.508, lng: -1.128);
    if (code.isEmpty) return null;
    return (lat: 51.5074, lng: -0.1278);
  }
}
