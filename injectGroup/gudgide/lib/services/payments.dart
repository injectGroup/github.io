/// Dual gateway selector — Stripe for UK, Paystack for Nigeria.
enum PaymentGateway { stripe, paystack }

class PaymentsService {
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
}
