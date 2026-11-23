import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Callable client for destination soft-gate + admin country launch.
class DestinationLaunchService {
  DestinationLaunchService({FirebaseFunctions? functions})
      : _functionsOrNull = functions;

  final FirebaseFunctions? _functionsOrNull;

  // Why: lazy so unit tests can exercise isLaunched without Firebase.initializeApp.
  FirebaseFunctions get _functions =>
      _functionsOrNull ?? FirebaseFunctions.instance;

  /// Cached launched ISO codes (defaults to GB+NG when offline).
  List<String> _cachedCodes = const ['GB', 'NG'];
  DateTime? _cachedAt;

  List<String> get cachedCodes => _cachedCodes;

  bool isLaunched(String? code) {
    final c = (code ?? '').trim().toUpperCase();
    if (c.length != 2) return false;
    return _cachedCodes.contains(c);
  }

  Future<List<String>> fetchLaunchedDestinations({bool force = false}) async {
    final fresh = _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < const Duration(minutes: 10);
    if (!force && fresh && _cachedCodes.isNotEmpty) return _cachedCodes;
    try {
      final result =
          await _functions.httpsCallable('getLaunchedDestinations').call();
      final data = result.data;
      final raw = data is Map ? data['codes'] : null;
      if (raw is List) {
        final codes = raw
            .map((e) => '$e'.trim().toUpperCase())
            .where((e) => e.length == 2)
            .toSet()
            .toList()
          ..sort();
        if (codes.isNotEmpty) {
          _cachedCodes = codes;
          _cachedAt = DateTime.now();
          return _cachedCodes;
        }
      }
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('getLaunchedDestinations failed: ${e.code} ${e.message}');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('getLaunchedDestinations failed: $e');
    }
    return _cachedCodes;
  }

  Future<bool> optIn({
    required String email,
    required String destinationCountry,
    String source = 'onboarding',
  }) async {
    try {
      await _functions.httpsCallable('optInDestinationLaunch').call({
        'email': email.trim().toLowerCase(),
        'destinationCountry': destinationCountry.trim().toUpperCase(),
        'source': source,
      });
      return true;
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('optInDestinationLaunch failed: ${e.code} ${e.message}');
      }
      return false;
    } catch (e) {
      if (kDebugMode) debugPrint('optInDestinationLaunch failed: $e');
      return false;
    }
  }

  Future<Map<String, dynamic>?> adminLaunch({
    required String destinationCountry,
    String? title,
    String? body,
  }) async {
    try {
      final result =
          await _functions.httpsCallable('adminLaunchDestination').call({
        'destinationCountry': destinationCountry.trim().toUpperCase(),
        if (title != null && title.trim().isNotEmpty) 'title': title.trim(),
        if (body != null && body.trim().isNotEmpty) 'body': body.trim(),
      });
      final data = result.data;
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return {'ok': true};
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('adminLaunchDestination failed: ${e.code} ${e.message}');
      }
      rethrow;
    }
  }

  Future<Map<String, dynamic>?> adminStats({
    String? campaignId,
    String? destinationCountry,
  }) async {
    try {
      final result =
          await _functions.httpsCallable('adminGetCountryLaunchStats').call({
        'campaignId': ?campaignId,
        if (destinationCountry != null)
          'destinationCountry': destinationCountry.trim().toUpperCase(),
      });
      final data = result.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return null;
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('adminGetCountryLaunchStats failed: ${e.code} ${e.message}');
      }
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> listCampaigns({int limit = 20}) async {
    try {
      final result =
          await _functions.httpsCallable('listCountryLaunchCampaigns').call({
        'limit': limit,
      });
      final data = result.data;
      final raw = data is Map ? data['campaigns'] : null;
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList(growable: false);
    } on FirebaseFunctionsException catch (e) {
      if (kDebugMode) {
        debugPrint('listCountryLaunchCampaigns failed: ${e.code} ${e.message}');
      }
      return const [];
    }
  }
}

/// Fixed product copy for unlaunched destinations (not free LLM).
abstract final class DestinationLaunchCopy {
  static const softGateMessage =
      "Sorry — we have not yet launched our services for this country. "
      "You can open and keep your account and we will notify you as soon as we do, "
      "or share your email and we will send a notification.";
}
