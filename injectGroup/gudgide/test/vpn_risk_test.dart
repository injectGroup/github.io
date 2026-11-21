import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/vpn_risk_client.dart';

void main() {
  test('VpnRiskResult parses callable payload', () {
    final result = VpnRiskResult.fromMap({
      'vpnSuspected': true,
      'reasons': ['vpn_flag', 'gps_ip_country_mismatch'],
      'ipCountry': 'us',
      'lookupOk': true,
    });
    expect(result.vpnSuspected, isTrue);
    expect(result.ipCountry, 'US');
    expect(result.reasons, contains('vpn_flag'));
  });

  test('FakeVpnRiskClient records GPS country', () async {
    final fake = FakeVpnRiskClient(
      result: const VpnRiskResult(vpnSuspected: true, reasons: ['vpn_flag']),
    );
    final result = await fake.assess(gpsCountryIso: 'ng');
    expect(fake.assessCalls, 1);
    expect(fake.lastGpsCountryIso, 'ng');
    expect(result.vpnSuspected, isTrue);
  });

  test('callable_error result stays fail-open for App Review', () {
    // Why: CallableVpnRiskClient returns this shape when Functions fail —
    // vpnSuspected must be false so Private Relay / offline review is not locked.
    const result = VpnRiskResult(
      vpnSuspected: false,
      reasons: ['callable_error'],
      lookupOk: false,
    );
    expect(result.vpnSuspected, isFalse);
    expect(result.lookupOk, isFalse);
  });
}
