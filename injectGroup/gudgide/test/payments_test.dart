import 'package:flutter_test/flutter_test.dart';
import 'package:gudgide/services/payments.dart';

void main() {
  test('UK and NG map to corridor gateways', () {
    expect(PaymentsService.gatewayForRegion('UK'), PaymentGateway.uk);
    expect(PaymentsService.gatewayForRegion('NG'), PaymentGateway.nigeria);
  });

  test('checkout intent carries currency', () {
    final uk = PaymentsService.createCheckoutIntent(
      region: 'UK',
      product: 'plus',
      amountMinor: 999,
    );
    expect(uk['gateway'], 'uk');
    expect(uk['currency'], 'gbp');

    final ng = PaymentsService.createCheckoutIntent(
      region: 'NG',
      product: 'plus',
      amountMinor: 1500000,
    );
    expect(ng['gateway'], 'nigeria');
    expect(ng['currency'], 'ngn');
  });
}
