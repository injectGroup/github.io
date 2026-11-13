import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

/// Dual gateway selector — Stripe for UK, Paystack for Nigeria.
enum PaymentGateway { stripe, paystack }

class PaymentsService {
  PaymentsService({FirebaseFunctions? functions})
      : _functions = functions ?? FirebaseFunctions.instance;

  final FirebaseFunctions _functions;

  static PaymentGateway gatewayForRegion(String region) {
    return region.toUpperCase() == 'UK'
        ? PaymentGateway.stripe
        : PaymentGateway.paystack;
  }

  static String label(PaymentGateway g) => switch (g) {
        PaymentGateway.stripe => 'Stripe (UK)',
        PaymentGateway.paystack => 'Paystack (Nigeria)',
      };

  /// MVP: returns a checkout intent descriptor; wire SDKs with live keys later.
  static Map<String, Object> createCheckoutIntent({
    required String region,
    required String product,
    required int amountMinor,
  }) {
    final gateway = gatewayForRegion(region);
    return {
      'gateway': gateway.name,
      'product': product,
      'amountMinor': amountMinor,
      'currency': gateway == PaymentGateway.stripe ? 'gbp' : 'ngn',
      'status': 'ready_for_sdk',
    };
  }

  /// Emails branded payment notice to the user and reports to team@gudgide.com.
  Future<void> reportCheckoutEvent({
    required Map<String, Object> intent,
    String? email,
    String status = 'recorded',
  }) async {
    try {
      final callable = _functions.httpsCallable('reportPaymentEvent');
      await callable.call(<String, dynamic>{
        'product': intent['product'],
        'gateway': intent['gateway'],
        'currency': intent['currency'],
        'amountMinor': intent['amountMinor'],
        'status': status,
        if (email != null && email.isNotEmpty) 'email': email,
      });
    } on FirebaseFunctionsException catch (e) {
      // Why: Plan UX must not block on mail; ops can retry from logs.
      if (kDebugMode) {
        debugPrint('reportPaymentEvent failed: ${e.code} ${e.message}');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('reportPaymentEvent failed: $e');
      }
    }
  }
}
