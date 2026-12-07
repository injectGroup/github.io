import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/iap_products.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

/// Result of confirming a store purchase with Cloud Functions.
class IapConfirmResult {
  const IapConfirmResult({
    required this.ok,
    this.planTier,
    this.expiresAtMs,
    this.message,
  });

  final bool ok;
  final String? planTier;
  final int? expiresAtMs;
  final String? message;
}

/// StoreKit / Play Billing wrapper for gudgide Plus.
class IapService {
  IapService({
    InAppPurchase? store,
    FirebaseFunctions? functions,
  })  : _store = store ?? InAppPurchase.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  final InAppPurchase _store;
  final FirebaseFunctions _functions;

  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  ProductDetails? _plusMonthly;
  bool _available = false;
  String? _lastError;

  bool get isAvailable => _available;
  ProductDetails? get plusMonthly => _plusMonthly;
  String? get lastError => _lastError;

  /// Store display price when the product loaded (e.g. £7.99).
  String? get plusPriceLabel => _plusMonthly?.price;

  Future<void> init({
    required void Function(PurchaseDetails details) onPurchaseUpdate,
  }) async {
    _available = await _store.isAvailable();
    if (!_available) {
      _lastError = 'Store billing is not available on this device.';
      return;
    }
    _purchaseSub?.cancel();
    _purchaseSub = _store.purchaseStream.listen(
      (purchases) {
        for (final p in purchases) {
          onPurchaseUpdate(p);
        }
      },
      onError: (Object e, StackTrace st) {
        debugPrint('iap_purchase_stream_error: $e\n$st');
        _lastError = 'Store purchase stream failed.';
      },
    );
    await refreshProducts();
  }

  Future<void> refreshProducts() async {
    if (!_available) return;
    // Why: TestFlight / Sandbox often returns storekit_no_response on the first
    // Product.products call right after launch; a short retry usually lands.
    const attempts = 3;
    for (var i = 0; i < attempts; i++) {
      if (i > 0) {
        await Future<void>.delayed(Duration(milliseconds: 700 * i));
      }
      final response = await _store.queryProductDetails(IapProducts.all);
      if (response.error != null) {
        _lastError = _humanizeQueryError(response.error!);
        debugPrint('iap_query_failed attempt=${i + 1}: ${response.error}');
      }
      if (response.notFoundIDs.isNotEmpty) {
        debugPrint('iap_products_not_found attempt=${i + 1}: ${response.notFoundIDs}');
      }
      _plusMonthly = null;
      for (final p in response.productDetails) {
        if (p.id == IapProducts.plusMonthly) {
          _plusMonthly = p;
        }
      }
      if (_plusMonthly != null) {
        _lastError = null;
        return;
      }
      final shouldRetry = response.error != null || response.notFoundIDs.isNotEmpty;
      if (!shouldRetry) break;
    }
    _lastError ??=
        'Plus is not available from the store yet. Product id must be '
        '${IapProducts.plusMonthly}. On TestFlight confirm Paid Apps is Active '
        'in App Store Connect and that Plus is attached to the app version.';
  }

  Future<bool> buyPlusMonthly() async {
    final product = _plusMonthly;
    if (product == null) {
      await refreshProducts();
    }
    final ready = _plusMonthly;
    if (ready == null) {
      _lastError = _lastError ??
          'Plus subscription is not available from the store on this account.';
      return false;
    }
    final param = PurchaseParam(productDetails: ready);
    return _store.buyNonConsumable(purchaseParam: param);
  }

  Future<void> restorePurchases() => _store.restorePurchases();

  Future<void> completePurchase(PurchaseDetails details) async {
    if (details.pendingCompletePurchase) {
      await _store.completePurchase(details);
    }
  }

  /// Verifies the receipt / purchase token and grants Plus on the user doc.
  Future<IapConfirmResult> confirmWithServer(PurchaseDetails details) async {
    try {
      final callable = _functions.httpsCallable('confirmApplePurchase');
      final result = await callable.call(<String, dynamic>{
        'productId': details.productID,
        'purchaseId': details.purchaseID,
        'verificationData': details.verificationData.serverVerificationData,
        'localVerificationData':
            details.verificationData.localVerificationData,
        'source': details.verificationData.source,
        'status': details.status.name,
      });
      final data = Map<String, dynamic>.from(result.data as Map);
      return IapConfirmResult(
        ok: data['ok'] == true,
        planTier: data['planTier'] as String?,
        expiresAtMs: (data['expiresAtMs'] as num?)?.toInt(),
        message: data['message'] as String?,
      );
    } on FirebaseFunctionsException catch (e) {
      debugPrint('confirmApplePurchase_failed: ${e.code} ${e.message}');
      return IapConfirmResult(
        ok: false,
        message: e.message ?? e.code,
      );
    } catch (e) {
      debugPrint('confirmApplePurchase_failed: $e');
      return IapConfirmResult(ok: false, message: e.toString());
    }
  }

  Future<void> dispose() async {
    await _purchaseSub?.cancel();
    _purchaseSub = null;
  }

  /// Maps StoreKit / network codes to copy the member can act on.
  ///
  /// Why: Simulator without a working Configuration.storekit (or live Sandbox
  /// offline) often returns storekit_no_response / storekit2_products_error
  /// with NSURLError -1008 — raw codes are useless on Plan.
  String _humanizeQueryError(IAPError error) {
    final code = error.code;
    final details = '${error.message} ${error.details ?? ''}'.toLowerCase();
    final noResponse = code == 'storekit_no_response' ||
        code == 'storekit2_products_error' ||
        details.contains('nsurlerrordomain') ||
        details.contains('-1008') ||
        details.contains('-1009');
    if (!noResponse) return error.message;

    // Why: `flutter run` never applies the Xcode scheme StoreKit file — only
    // Product → Run from Xcode does. Live Sandbox needs a physical device.
    if (_runningOnIosSimulator) {
      return 'App Store did not respond on Simulator. `flutter run` cannot '
          'load Plus — open ios/Runner.xcworkspace in Xcode, confirm '
          'Scheme → Run → Options → StoreKit Configuration = '
          'Configuration.storekit, then Product → Run. Or install TestFlight '
          'on a physical iPhone (${IapProducts.plusMonthly}).';
    }
    return 'App Store did not respond. Force-quit and retry on TestFlight. '
        'Confirm Paid Apps is Active, and that Plus '
        '(${IapProducts.plusMonthly}) is on the same App Store version '
        'submission as the build (first subscription rule).';
  }

  /// True when this process is the iOS Simulator (not a physical device).
  static bool get _runningOnIosSimulator {
    if (kIsWeb) return false;
    try {
      return Platform.isIOS &&
          Platform.environment.containsKey('SIMULATOR_DEVICE_NAME');
    } catch (_) {
      return false;
    }
  }
}
