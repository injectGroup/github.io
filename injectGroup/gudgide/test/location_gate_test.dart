import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/core/constants.dart';
import 'package:gudgide/services/location_gate.dart';

void main() {
  test('FakeLocationGate records which block opened settings', () async {
    final gate = FakeLocationGate(fix: null, block: LocationAccessBlock.timedOut);

    final opened = await gate.openDeviceLocationSettings(
      block: LocationAccessBlock.permissionDeniedForever,
    );

    expect(opened, isTrue);
    expect(gate.openedSettings, isTrue);
    expect(
      gate.lastOpenedForBlock,
      LocationAccessBlock.permissionDeniedForever,
    );
  });

  test('LocationFix infers Nigeria and UK corridors', () {
    expect(
      const LocationFix(latitude: 6.52, longitude: 3.38).inferredCorridor,
      Corridor.nigeria,
    );
    expect(
      const LocationFix(latitude: 51.5, longitude: -0.12).inferredCorridor,
      Corridor.uk,
    );
    expect(
      const LocationFix(latitude: 40.7, longitude: -74.0).inferredCorridor,
      isNull,
    );
  });

  // Why: web Find me regressed when getLastKnownPosition threw UnsupportedError
  // before getCurrentPosition. GeolocatorLocationGate must skip last-known on
  // web; FakeLocationGate still covers the injectable success path used by UI.
  test('FakeLocationGate success path still returns a fix for Find me', () async {
    final gate = FakeLocationGate(
      fix: const LocationFix(latitude: 53.5, longitude: -1.1),
    );
    final result = await gate.requestLocationDetailed();
    expect(result.isSuccess, isTrue);
    expect(result.fix?.inferredCorridor, Corridor.uk);
  });
}
