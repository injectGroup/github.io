import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/payments.dart';

void main() {
  test('UK uses Stripe and NG uses Paystack', () {
    expect(PaymentsService.gatewayForRegion('UK'), PaymentGateway.stripe);
    expect(PaymentsService.gatewayForRegion('NG'), PaymentGateway.paystack);
  });

  test('checkout intent carries currency', () {
    final uk = PaymentsService.createCheckoutIntent(
      region: 'UK',
      product: 'plus',
      amountMinor: 999,
    );
    expect(uk['gateway'], 'stripe');
    expect(uk['currency'], 'gbp');

    final ng = PaymentsService.createCheckoutIntent(
      region: 'NG',
      product: 'plus',
      amountMinor: 1500000,
    );
    expect(ng['gateway'], 'paystack');
    expect(ng['currency'], 'ngn');
  });
}
