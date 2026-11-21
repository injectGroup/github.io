import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Result of a network-trust / VPN risk check for the onboarding gate.
class VpnRiskResult {
  const VpnRiskResult({
    required this.vpnSuspected,
    this.reasons = const [],
    this.ipCountry,
    this.lookupOk = true,
  });

  final bool vpnSuspected;
  final List<String> reasons;
  final String? ipCountry;
  final bool lookupOk;

  factory VpnRiskResult.fromMap(Map<String, dynamic> data) {
    final reasonsRaw = data['reasons'];
    final reasons = reasonsRaw is List
        ? reasonsRaw.map((e) => e.toString()).toList()
        : const <String>[];
    return VpnRiskResult(
      vpnSuspected: data['vpnSuspected'] == true,
      reasons: reasons,
      ipCountry: (data['ipCountry'] as String?)?.trim().toUpperCase(),
      lookupOk: data['lookupOk'] != false,
    );
  }
}

/// Assesses whether the current network looks like a VPN/proxy.
abstract class VpnRiskClient {
  Future<VpnRiskResult> assess({String? gpsCountryIso});
}

/// Production client calling Cloud Function `assessVpnRisk`.
class CallableVpnRiskClient implements VpnRiskClient {
  CallableVpnRiskClient({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  @override
  Future<VpnRiskResult> assess({String? gpsCountryIso}) async {
    try {
      final callable = _functions.httpsCallable('assessVpnRisk');
      final result = await callable.call(<String, dynamic>{
        if (gpsCountryIso != null && gpsCountryIso.isNotEmpty)
          'gpsCountryIso': gpsCountryIso.toUpperCase(),
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return VpnRiskResult.fromMap(data);
    } on FirebaseFunctionsException catch (e) {
      debugPrint('assessVpnRisk_failed: ${e.code} ${e.message}');
      // Why: fail open when the callable is down — App Review / Private Relay
      // networks often cannot complete IP intel; locking would block Guideline
      // 2.1. Real VPN hits still lock when lookup succeeds (vpnSuspected true).
      return const VpnRiskResult(
        vpnSuspected: false,
        reasons: ['callable_error'],
        lookupOk: false,
      );
    } catch (e) {
      debugPrint('assessVpnRisk_failed: $e');
      return const VpnRiskResult(
        vpnSuspected: false,
        reasons: ['callable_error'],
        lookupOk: false,
      );
    }
  }
}

/// Deterministic client for widget tests and offline demos.
class FakeVpnRiskClient implements VpnRiskClient {
  FakeVpnRiskClient({
    this.result = const VpnRiskResult(vpnSuspected: false, lookupOk: true),
  });

  VpnRiskResult result;
  int assessCalls = 0;
  String? lastGpsCountryIso;

  @override
  Future<VpnRiskResult> assess({String? gpsCountryIso}) async {
    assessCalls += 1;
    lastGpsCountryIso = gpsCountryIso;
    return result;
  }
}
