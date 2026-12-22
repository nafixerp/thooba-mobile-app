import 'package:flutter_test/flutter_test.dart';
import 'package:thooba_gold/models/models.dart';

void main() {
  test('browser checkout does not require Razorpay SDK fields', () {
    final methods = PaymentMethods.fromJson({
      'gateway_enabled': true,
      'gateway': 'omniware',
      'checkout': 'browser',
    });
    final order = GatewayOrder.fromJson({
      'order_no': 'ORD-DEMO',
      'checkout_url': 'https://example.test/pay/signed-demo',
      'amount': 1000,
    });
    expect(methods.browserCheckout, isTrue);
    expect(order.checkoutUrl, 'https://example.test/pay/signed-demo');
    expect(order.razorpayOrderId, isEmpty);
  });

  test('Razorpay SDK checkout retains its order and amount', () {
    final methods = PaymentMethods.fromJson({
      'gateway_enabled': true,
      'gateway': 'razorpay',
      'checkout': 'sdk',
    });
    final order = GatewayOrder.fromJson({
      'razorpay_order_id': 'order_demo',
      'razorpay_key': 'rzp_test_demo',
      'amount_paise': 100000,
      'amount': 1000,
    });
    expect(methods.browserCheckout, isFalse);
    expect(order.razorpayOrderId, 'order_demo');
    expect(order.amountPaise, 100000);
    expect(order.checkoutUrl, isNull);
  });
}
