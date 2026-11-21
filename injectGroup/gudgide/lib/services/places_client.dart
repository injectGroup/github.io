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
  });

  final String houseNumber;
  final String street;
  final String city;
  final String region;
  final String postalCode;
  final String line2;
  final String fullText;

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
    // Why: osm / photon / postcodes.io suggestions already carry components.
    if (id.isEmpty ||
        id.startsWith('osm:') ||
        id.startsWith('photon:') ||
        id.startsWith('pc:')) {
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
    final hits = pool
        .where(
          (p) =>
              p.fullText.toLowerCase().contains(q) ||
              p.primaryText.toLowerCase().contains(q),
        )
        .toList();
    return PlacesAutocompleteResult(
      predictions: hits.isEmpty ? pool : hits,
      source: 'nominatim',
    );
  }

  @override
  Future<PlaceAddressParts?> placeDetails({required String placeId}) async {
    final result = await autocomplete(input: '10', country: 'uk');
    for (final p in result.predictions) {
      if (p.placeId == placeId) return p.parts;
    }
    return null;
  }
}
