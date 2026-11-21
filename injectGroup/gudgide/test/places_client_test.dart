import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/places_client.dart';

void main() {
  group('PlacePrediction.fromMap', () {
    test('parses string-keyed maps from callable payloads', () {
      final p = PlacePrediction.fromMap({
        'placeId': 'osm:1',
        'primaryText': '10 Downing Street',
        'secondaryText': 'London',
        'fullText': '10 Downing Street, London',
        'houseNumber': '10',
        'street': 'Downing Street',
        'city': 'London',
        'postalCode': 'SW1A 2AA',
      });
      expect(p.primaryText, '10 Downing Street');
      expect(p.parts.houseNumber, '10');
      expect(p.parts.postalCode, 'SW1A 2AA');
    });

    test('tolerates Object?-keyed maps from Cloud Functions', () {
      final raw = <Object?, Object?>{
        'placeId': 'photon:n1',
        'primaryText': 'Victoria Island',
        'secondaryText': 'Lagos',
        'fullText': 'Victoria Island, Lagos',
        'street': 'Victoria Island',
        'city': 'Lagos',
      };
      final p = PlacePrediction.fromMap(
        raw.map((k, v) => MapEntry('$k', v)),
      );
      expect(p.placeId, 'photon:n1');
      expect(p.parts.city, 'Lagos');
    });
  });

  group('FakePlacesClient', () {
    test('returns UK samples for short queries', () async {
      final client = FakePlacesClient();
      final result = await client.autocomplete(input: 'Down', country: 'uk');
      expect(result.predictions, isNotEmpty);
      expect(result.source, 'nominatim');
    });

    test('finds Woodfield despite mistyped long query', () async {
      final client = FakePlacesClient();
      final result = await client.autocomplete(
        input: 'woodfiled business center carr hil',
        country: 'uk',
      );
      expect(result.predictions, isNotEmpty);
      expect(
        result.predictions.first.fullText.toLowerCase(),
        contains('woodfield'),
      );
    });

    test('reverseGeocode returns a UK sample address', () async {
      final client = FakePlacesClient();
      final parts = await client.reverseGeocode(
        latitude: 53.5,
        longitude: -1.1,
        country: 'uk',
      );
      expect(parts, isNotNull);
      expect(parts!.street.toLowerCase(), contains('woodfield'));
      expect(parts.postalCode, 'DN4 8DE');
    });
  });
}
