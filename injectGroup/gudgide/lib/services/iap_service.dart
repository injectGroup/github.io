import 'dart:async';
import 'dart:io' show Platform;

import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:gudgide/core/iap_products.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';

/// Result of confirming a store purchase with Cloud Functions.
class IapConfirmResult {
  const IapConfirmResult({
    required this.ok,
    this.planTier,
    this.expiresAtMs,
    this.message,
    this.revoked = false,
  });

  final bool ok;
  final String? planTier;
  final int? expiresAtMs;
  final String? message;

  /// True when Apple reported an expired subscription and Functions set Free.
  final bool revoked;
}

/// StoreKit / Play Billing wrapper for gudgide Plus.
///
/// Why: one process-wide listener (see [instance]) so unfinished App Store
/// transactions are drained on launch — otherwise StoreKit refuses to show
/// the purchase sheet for the same product id.
class IapService {
  IapService({
    InAppPurchase? store,
    FirebaseFunctions? functions,
  })  : _store = store ?? InAppPurchase.instance,
        _functions = functions ?? FirebaseFunctions.instance;

  /// Shared client used by Plan and app bootstrap.
  static final IapService instance = IapService();

  final InAppPurchase _store;
  final FirebaseFunctions _functions;

  StreamSubscription<List<PurchaseDetails>>? _purchaseSub;
  final List<void Function(PurchaseDetails details)> _listeners = [];
  ProductDetails? _plusMonthly;
  bool _available = false;
  bool _bootstrapped = false;
  String? _lastError;

  bool get isAvailable => _available;
  bool get bootstrapped => _bootstrapped;
  ProductDetails? get plusMonthly => _plusMonthly;
  String? get lastError => _lastError;

  /// Store display price when the product loaded (e.g. £7.99).
  String? get plusPriceLabel => _plusMonthly?.price;

  /// True when Plus can be purchased (product loaded from the store).
  bool get canPurchasePlus => _plusMonthly != null;

  /// Prefer StoreKit 1 before the first [InAppPurchase.instance] access.
  ///
  /// Why: StoreKit 2 leaves unfinished transactions that block the purchase
  /// sheet for the same product; SK1 still presents the system sheet reliably
  /// for auto-renewable Plus on our Flutter plugin version.
  static Future<void> preferStoreKit1BeforeRegister() async {
    if (kIsWeb) return;
    try {
      if (!Platform.isIOS && !Platform.isMacOS) return;
      // Why: SK2 unfinished txns block the Plus sheet on TestFlight; SK1 still
      // presents the system purchase UI reliably on our plugin version.
      // ignore: deprecated_member_use
      await InAppPurchaseStoreKitPlatform.enableStoreKit1();
      debugPrint('iap_storekit1_preferred');
    } catch (e, st) {
      debugPrint('iap_storekit1_prefer_failed: $e\n$st');
    }
  }

  /// Start the purchase stream early (call from [main] before runApp UI).
  Future<void> bootstrap() async {
    if (_bootstrapped) return;
    _bootstrapped = true;
    _available = await _store.isAvailable();
    if (!_available) {
      _lastError = 'Store billing is not available on this device.';
      return;
    }
    _purchaseSub?.cancel();
    _purchaseSub = _store.purchaseStream.listen(
      _dispatchPurchases,
      onError: (Object e, StackTrace st) {
        debugPrint('iap_purchase_stream_error: $e\n$st');
        _lastError = 'Store purchase stream failed.';
      },
    );
    // Why: unfinished txns redeliver on listen — finish them so Upgrade can
    // open a new sheet instead of silently no-oping.
    await refreshProducts();
  }

  /// Plan (and any other surface) registers for purchase updates.
  void addPurchaseListener(void Function(PurchaseDetails details) listener) {
    _listeners.add(listener);
  }

  void removePurchaseListener(void Function(PurchaseDetails details) listener) {
    _listeners.remove(listener);
  }

  /// @deprecated Prefer [bootstrap] + [addPurchaseListener].
  Future<void> init({
    required void Function(PurchaseDetails details) onPurchaseUpdate,
  }) async {
    addPurchaseListener(onPurchaseUpdate);
    await bootstrap();
  }

  void _dispatchPurchases(List<PurchaseDetails> purchases) {
    for (final p in purchases) {
      debugPrint(
        'iap_purchase_update id=${p.productID} status=${p.status.name} '
        'pendingComplete=${p.pendingCompletePurchase}',
      );
      if (_listeners.isEmpty) {
        // Why: still finish orphan updates when Plan is not open.
        unawaited(_finishIfNeeded(p));
        continue;
      }
      for (final listener in List.of(_listeners)) {
        listener(p);
      }
    }
  }

  Future<void> _finishIfNeeded(PurchaseDetails details) async {
    if (details.status == PurchaseStatus.pending) return;
    try {
      // Why: SK2 often reports pendingCompletePurchase=false even when the
      // txn must be finished to unblock the next sheet.
      await _store.completePurchase(details);
    } catch (e, st) {
      debugPrint('iap_finish_orphan_failed: $e\n$st');
    }
  }

  Future<void> refreshProducts() async {
    if (!_available) {
      _available = await _store.isAvailable();
      if (!_available) {
        _lastError = 'Store billing is not available on this device.';
        return;
      }
    }
    // Why: TestFlight / Sandbox often returns storekit_no_response on the first
    // Product.products call right after launch; a short retry usually lands.
    const attempts = 4;
    for (var i = 0; i < attempts; i++) {
      if (i > 0) {
        await Future<void>.delayed(Duration(milliseconds: 800 * i));
      }
      final response = await _store.queryProductDetails(IapProducts.all);
      if (response.error != null) {
        _lastError = _humanizeQueryError(response.error!);
        debugPrint(
          'iap_query_failed attempt=${i + 1} code=${response.error!.code} '
          'message=${response.error!.message} details=${response.error!.details}',
        );
      }
      if (response.notFoundIDs.isNotEmpty) {
        debugPrint(
          'iap_products_not_found attempt=${i + 1}: ${response.notFoundIDs}',
        );
      }
      _plusMonthly = null;
      for (final p in response.productDetails) {
        if (p.id == IapProducts.plusMonthly) {
          _plusMonthly = p;
        }
      }
      if (_plusMonthly != null) {
        _lastError = null;
        debugPrint(
          'iap_plus_loaded price=${_plusMonthly!.price} '
          'raw=${_plusMonthly!.rawPrice} currency=${_plusMonthly!.currencyCode}',
        );
        return;
      }
      final shouldRetry =
          response.error != null || response.notFoundIDs.isNotEmpty;
      if (!shouldRetry) break;
    }
    if (_plusMonthly == null) {
      _lastError ??= _missingProductMessage();
    }
  }

  String _missingProductMessage() {
    if (_runningOnIosSimulator) {
      return 'Plus cannot load on Simulator via `flutter run`. Open '
          'ios/Runner.xcworkspace → Scheme → Run → Options → StoreKit '
          'Configuration = Configuration.storekit → Product → Run. Or use '
          'TestFlight on a physical iPhone (${IapProducts.plusMonthly}).';
    }
    return 'Plus is not available from the App Store yet '
        '(${IapProducts.plusMonthly}). Confirm Paid Apps is Active in App '
        'Store Connect, then force-quit and retry on TestFlight.';
  }

  /// Starts the system purchase UI. Returns false if the product is missing
  /// or the store rejected starting the flow (no sheet).
  Future<bool> buyPlusMonthly() async {
    if (_plusMonthly == null) {
      await refreshProducts();
    }
    final ready = _plusMonthly;
    if (ready == null) {
      _lastError = _lastError ?? _missingProductMessage();
      debugPrint('iap_buy_blocked_no_product lastError=$_lastError');
      return false;
    }
    try {
      final param = PurchaseParam(productDetails: ready);
      final started = await _store.buyNonConsumable(purchaseParam: param);
      debugPrint('iap_buy_started=$started product=${ready.id}');
      if (!started) {
        _lastError =
            'App Store did not start the purchase sheet. Another purchase '
            'may be unfinished — force-quit the app, reopen, and try again. '
            'Or use Restore purchases.';
      }
      return started;
    } catch (e, st) {
      debugPrint('iap_buy_threw: $e\n$st');
      _lastError = 'Could not open the App Store purchase sheet. Try again.';
      return false;
    }
  }

  Future<void> restorePurchases() => _store.restorePurchases();

  Future<void> completePurchase(PurchaseDetails details) async {
    try {
      await _store.completePurchase(details);
    } catch (e, st) {
      debugPrint('iap_complete_failed: $e\n$st');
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
        revoked: data['revoked'] == true,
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
    // Why: singleton stays alive for the process; Plan only removes its listener.
  }

  Future<void> disposeForTests() async {
    await _purchaseSub?.cancel();
    _purchaseSub = null;
    _listeners.clear();
    _bootstrapped = false;
  }

  /// Maps StoreKit / network codes to copy the member can act on.
  String _humanizeQueryError(IAPError error) {
    final code = error.code;
    final details = '${error.message} ${error.details ?? ''}'.toLowerCase();
    final noResponse = code == 'storekit_no_response' ||
        code == 'storekit2_products_error' ||
        code == 'storekit2_failed_to_fetch_product' ||
        details.contains('nsurlerrordomain') ||
        details.contains('-1008') ||
        details.contains('-1009');
    if (!noResponse) {
      return '${error.message} ($code)';
    }

    // Why: `flutter run` never applies the Xcode scheme StoreKit file — only
    // Product → Run from Xcode does. Live Sandbox needs a physical device.
    if (_runningOnIosSimulator) {
      return 'App Store did not respond on Simulator. `flutter run` cannot '
          'load Plus — open ios/Runner.xcworkspace in Xcode, confirm '
          'Scheme → Run → Options → StoreKit Configuration = '
          'Configuration.storekit, then Product → Run. Or install TestFlight '
          'on a physical iPhone (${IapProducts.plusMonthly}).';
    }
    // Why: on physical TestFlight this almost always means Paid Apps / tax /
    // banking is not Active — the product never loads, so the sheet never opens.
    return 'App Store did not respond on this device. Open App Store Connect → '
        'Agreements, Tax, and Banking and confirm Paid Apps, Bank, and Tax are '
        'all Active. Then force-quit gudgide and retry Upgrade '
        '(${IapProducts.plusMonthly}).';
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
