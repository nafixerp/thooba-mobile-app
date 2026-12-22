import 'package:flutter_test/flutter_test.dart';
import 'package:thooba_gold/models/models.dart';

void main() {
  _brandAndCatalogueTests();

  group('Customer.fromJson', () {
    test('parses the real /auth/me payload', () {
      final c = Customer.fromJson({
        'id': 1,
        'reg_no': 'CUS000001',
        'name': 'Anand Krishnan',
        'phone': '9000010000',
        'email': 'anand.krishnan@mail.test',
        'wallet_amount': 15000,
        'total_gram': 0.69,
        'points': 100,
        'kyc_status': 'VERIFIED',
        'must_change_password': false,
        'active_schemes': 1,
        'agent': {'name': 'Rahul Menon', 'phone': '9847011111'},
      });

      expect(c.id, 1);
      expect(c.name, 'Anand Krishnan');
      expect(c.walletAmount, 15000);
      expect(c.totalGram, closeTo(0.69, 0.0001));
      expect(c.mustChangePassword, isFalse);
      expect(c.agentName, 'Rahul Menon');
    });

    test('survives missing and oddly typed fields', () {
      final c = Customer.fromJson({'id': '7', 'wallet_amount': '250.50'});

      expect(c.id, 7);
      expect(c.name, '');
      expect(c.walletAmount, 250.50);
      expect(c.agentName, isNull);
      expect(c.mustChangePassword, isFalse);
    });

    test('reads must_change_password sent as 1', () {
      expect(
        Customer.fromJson({
          'id': 1,
          'must_change_password': 1,
        }).mustChangePassword,
        isTrue,
      );
    });
  });

  group('MyScheme.progressFraction', () {
    test('uses the server progress percentage when present', () {
      final s = MyScheme.fromJson({
        'id': 1,
        'account_no': 'SCH26000001',
        'scheme': 'Gold Plus',
        'installment_amount': 5000,
        'paid_installments': 3,
        'total_installments': 12,
        'progress': 25,
        'status': 'ACTIVE',
      });

      expect(s.progressFraction, closeTo(0.25, 0.0001));
      expect(s.isActive, isTrue);
    });

    test('falls back to the paid/total ratio', () {
      final s = MyScheme.fromJson({
        'id': 1,
        'paid_installments': 3,
        'total_installments': 12,
        'status': 'ACTIVE',
      });

      expect(s.progressFraction, closeTo(0.25, 0.0001));
    });

    test('never divides by zero', () {
      final s = MyScheme.fromJson({'id': 1, 'total_installments': 0});
      expect(s.progressFraction, 0);
    });

    test('clamps a progress above 100', () {
      final s = MyScheme.fromJson({'id': 1, 'progress': 140});
      expect(s.progressFraction, 1.0);
    });
  });

  group('Payment', () {
    test('reports its approval state', () {
      final p = Payment.fromJson({
        'id': 4,
        'receipt_no': 'RCT26083100004',
        'amount': 5000,
        'tax': 150,
        'total': 5150,
        'date': '2026-08-31',
        'mode': 'UPI',
        'status': 'PENDING',
        'txn_ref': 'UPI539680',
      });

      expect(p.isPending, isTrue);
      expect(p.isApproved, isFalse);
      expect(p.total, 5150);
      expect(p.txnRef, 'UPI539680');
    });
  });

  group('Installment', () {
    test('computes the balance and reads the agent due-list shape', () {
      final i = Installment.fromJson({
        'installment_id': 4,
        'customer_scheme_id': 1,
        'account_no': 'SCH26000001',
        'customer': 'Anand Krishnan',
        'phone': '9000010000',
        'customer_id': 1,
        'installment_no': 4,
        'due_date': '2026-09-01',
        'amount': 5000,
        'paid_amount': 1500,
        'overdue': false,
        'status': 'PARTIAL',
      });

      expect(i.no, 4);
      expect(i.balance, 3500);
      expect(i.customerName, 'Anand Krishnan');
      expect(i.overdue, isFalse);
    });

    test('never reports a negative balance', () {
      final i = Installment.fromJson({
        'no': 1,
        'amount': 1000,
        'paid_amount': 1200,
      });

      expect(i.balance, 0);
    });
  });

  group('AppConfig', () {
    test('reads feature flags and gateway state', () {
      final c = AppConfig.fromJson({
        'app_name': 'NAFO',
        'currency_symbol': '₹',
        'features': {'otp_login': true, 'online_payment': false},
        'payment': {
          'gateway_enabled': false,
          'razorpay_key': null,
          'upi_id': 'ishqjewellery@sbi',
          'theme_color': '#C9A227',
        },
        'otp': {'length': 6, 'resend_after': 60},
      });

      expect(c.appName, 'NAFO');
      expect(c.has('otp_login'), isTrue);
      expect(c.has('online_payment'), isFalse);
      expect(c.has('nonexistent'), isFalse);
      expect(c.gatewayEnabled, isFalse);
      expect(c.upiId, 'ishqjewellery@sbi');
      expect(c.otpLength, 6);
    });

    test('falls back cleanly on an empty payload', () {
      final c = AppConfig.fromJson({});
      expect(c.appName, 'Thooba Jewellery');
      expect(c.currencySymbol, '₹');
      expect(c.gatewayEnabled, isFalse);
      expect(c.otpLength, 6);
    });
  });

  group('HomeData', () {
    test('flattens banners, rates, schemes and offers', () {
      final h = HomeData.fromJson({
        'banners': [
          {'id': 1, 'image': 'http://x/b.jpg', 'title': 'Onam offer'},
        ],
        'rates': [
          {'metal': 'Gold 22K', 'rate': 7250, 'unit': 'GRAM'},
        ],
        'schemes': [
          {'id': 1, 'name': 'Gold Saving 11', 'code': 'GS11', 'amount': 2000},
        ],
        'offers': [
          {
            'id': 1,
            'title': 'Festive',
            'discount': 10,
            'image': 'http://x/o.jpg',
          },
        ],
      });

      expect(h.banners.length, 1);
      expect(h.rates.first.rate, 7250);
      expect(h.schemes.first.code, 'GS11');
      expect(h.offers.first.discount, 10);
      expect(h.hasPosters, isTrue);
    });

    test('handles a payload with every list missing', () {
      final h = HomeData.fromJson({});
      expect(h.banners, isEmpty);
      expect(h.hasPosters, isFalse);
    });
  });

  group('AgentDashboard', () {
    test('parses the nested agent block', () {
      final d = AgentDashboard.fromJson({
        'agent': {
          'name': 'Rahul Menon',
          'agent_code': 'AGT00001',
          'commission_percent': 2.5,
        },
        'total_customers': 4,
        'active_schemes': 4,
        'collection_today': 5150,
        'pending_commission': 0,
        'overdue': 0,
      });

      expect(d.name, 'Rahul Menon');
      expect(d.commissionPercent, 2.5);
      expect(d.totalCustomers, 4);
      expect(d.collectionToday, 5150);
    });
  });
}

// ---------------------------------------------------------------------------
// Added after the branding + single-login change.
// ---------------------------------------------------------------------------
void _brandAndCatalogueTests() {
  group('AppConfig branding', () {
    test('prefers the shop name over the .env app name', () {
      final c = AppConfig.fromJson({
        'app_name': 'NAFO',
        'company_name': 'Ishq Jewellery',
        'tagline': 'Gold And Diamonds',
        'company_phone': '+91 98470 00000',
      });

      expect(c.appName, 'Ishq Jewellery');
      expect(c.tagline, 'Gold And Diamonds');
      expect(c.companyPhone, '+91 98470 00000');
    });

    test('falls back to app_name when no shop name is set', () {
      expect(AppConfig.fromJson({'app_name': 'NAFO'}).appName, 'NAFO');
    });
  });

  group('Product', () {
    test('parses a catalogue row', () {
      final p = Product.fromJson({
        'id': 3,
        'name': 'Antique Necklace',
        'category': 'Necklaces',
        'weight': 12.5,
        'price': 96000,
        'image': 'http://x/n.jpg',
      });

      expect(p.name, 'Antique Necklace');
      expect(p.category, 'Necklaces');
      expect(p.weight, 12.5);
      expect(p.price, 96000);
    });

    test('survives a row with only an id', () {
      final p = Product.fromJson({'id': 1});
      expect(p.name, '');
      expect(p.price, 0);
      expect(p.image, isNull);
    });
  });

  group('Category', () {
    test('parses a category row', () {
      final c = Category.fromJson({'id': 2, 'name': 'Rings'});
      expect(c.id, 2);
      expect(c.name, 'Rings');
    });
  });
}
