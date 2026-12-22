/// Plain data models mirroring the Laravel API payloads.
///
/// Every parser is defensive: the API is under active development, so a
/// missing or differently-typed field must not crash a screen.
library;

double _d(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString()) ?? 0;
}

int _i(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toInt();
  return int.tryParse(v.toString()) ?? 0;
}

String _s(dynamic v) => v?.toString() ?? '';

String? _sn(dynamic v) {
  final s = v?.toString();
  return (s == null || s.isEmpty) ? null : s;
}

bool _b(dynamic v) => v == true || v == 1 || v == '1' || v == 'true';

class Branch {
  const Branch({required this.id, required this.code, required this.name});

  final int id;
  final String code;
  final String name;

  factory Branch.fromJson(Map<String, dynamic> j) =>
      Branch(id: _i(j['id']), code: _s(j['code']), name: _s(j['name']));
}

/// Server-driven branding, feature flags and gateway keys.
class AppConfig {
  AppConfig({
    required this.appName,
    required this.currencySymbol,
    required this.features,
    required this.gatewayEnabled,
    this.tagline,
    this.companyPhone,
    this.companyEmail,
    this.companyAddress,
    this.razorpayKey,
    this.themeColor,
    this.upiId,
    this.upiName,
    this.logo,
    this.supportPhone,
    this.supportWhatsapp,
    this.otpLength = 6,
    this.otpResendAfter = 60,
  });

  /// The shop's own name, set in the admin panel (e.g. "Ishq Jewellery").
  final String appName;
  final String? tagline;
  final String? companyPhone;
  final String? companyEmail;
  final String? companyAddress;
  final String currencySymbol;
  final Map<String, bool> features;
  final bool gatewayEnabled;
  final String? razorpayKey;
  final String? themeColor;
  final String? upiId;
  final String? upiName;
  final String? logo;
  final String? supportPhone;
  final String? supportWhatsapp;
  final int otpLength;
  final int otpResendAfter;

  bool has(String feature) => features[feature] ?? false;

  static AppConfig fallback() => AppConfig(
    appName: 'Thooba Jewellery',
    currencySymbol: '₹',
    features: const {},
    gatewayEnabled: false,
  );

  factory AppConfig.fromJson(Map<String, dynamic> j) {
    final payment = (j['payment'] as Map?) ?? const {};
    final otp = (j['otp'] as Map?) ?? const {};
    final features = (j['features'] as Map?) ?? const {};

    final name = _sn(j['company_name']) ?? _sn(j['app_name']);

    return AppConfig(
      appName: name ?? 'Thooba Jewellery',
      tagline: _sn(j['tagline']),
      companyPhone: _sn(j['company_phone']),
      companyEmail: _sn(j['company_email']),
      companyAddress: _sn(j['company_address']),
      currencySymbol: _s(j['currency_symbol']).isEmpty
          ? '₹'
          : _s(j['currency_symbol']),
      features: features.map((k, v) => MapEntry(k.toString(), _b(v))),
      gatewayEnabled: _b(payment['gateway_enabled']),
      razorpayKey: _sn(payment['razorpay_key']),
      themeColor: _sn(payment['theme_color']),
      upiId: _sn(payment['upi_id']),
      upiName: _sn(payment['upi_name']),
      logo: _sn(j['logo']),
      supportPhone: _sn(j['support_phone']),
      supportWhatsapp: _sn(j['support_whatsapp']),
      otpLength: otp['length'] == null ? 6 : _i(otp['length']),
      otpResendAfter: otp['resend_after'] == null
          ? 60
          : _i(otp['resend_after']),
    );
  }
}

/// The signed-in customer.
class Customer {
  Customer({
    required this.id,
    required this.regNo,
    required this.name,
    required this.phone,
    required this.mustChangePassword,
    this.email,
    this.photo,
    this.address,
    this.district,
    this.kycStatus,
    this.referralCode,
    this.walletAmount = 0,
    this.totalGram = 0,
    this.points = 0,
    this.activeSchemes = 0,
    this.agentName,
    this.agentPhone,
    this.joinDate,
    this.branchId,
    this.branchCode,
    this.branchName,
    this.dob,
    this.anniversaryDate,
    this.pincode,
    this.nomineeName,
    this.nomineeRelation,
    this.nomineePhone,
  });

  final int id;
  final String regNo;
  final String name;
  final String phone;
  final bool mustChangePassword;
  final String? email;
  final String? photo;
  final String? address;
  final String? district;
  final String? kycStatus;
  final String? referralCode;
  final double walletAmount;
  final double totalGram;
  final double points;
  final int activeSchemes;
  final String? agentName;
  final String? agentPhone;
  final String? joinDate;
  final int? branchId;
  final String? branchCode;
  final String? branchName;

  /// yyyy-mm-dd, for the birthday / anniversary wishes.
  final String? dob;
  final String? anniversaryDate;

  final String? pincode;

  /// Who receives the savings if something happens to the customer.
  final String? nomineeName;
  final String? nomineeRelation;
  final String? nomineePhone;

  factory Customer.fromJson(Map<String, dynamic> j) {
    final agent = j['agent'] as Map?;

    return Customer(
      id: _i(j['id']),
      regNo: _s(j['reg_no']),
      name: _s(j['name']),
      phone: _s(j['phone']),
      mustChangePassword: _b(j['must_change_password']),
      email: _sn(j['email']),
      photo: _sn(j['photo']),
      address: _sn(j['address']),
      district: _sn(j['district']),
      kycStatus: _sn(j['kyc_status']),
      referralCode: _sn(j['referral_code']),
      walletAmount: _d(j['wallet_amount']),
      totalGram: _d(j['total_gram']),
      points: _d(j['points']),
      activeSchemes: _i(j['active_schemes']),
      agentName: agent == null ? null : _sn(agent['name']),
      agentPhone: agent == null ? null : _sn(agent['phone']),
      joinDate: _sn(j['join_date']),
      branchId: j['branch_id'] == null ? null : _i(j['branch_id']),
      branchCode: _sn(j['branch_code']),
      branchName: _sn(j['branch_name']),
      dob: _sn(j['dob']),
      anniversaryDate: _sn(j['anniversary_date']),
      pincode: _sn(j['pincode']),
      nomineeName: _sn(j['nominee_name']),
      nomineeRelation: _sn(j['nominee_relation']),
      nomineePhone: _sn(j['nominee_phone']),
    );
  }
}

/// The signed-in agent.
class Agent {
  Agent({
    required this.id,
    required this.agentCode,
    required this.name,
    required this.phone,
    required this.mustChangePassword,
    this.username,
    this.email,
    this.image,
    this.commissionPercent = 0,
    this.joinDate,
    this.branchId,
    this.branchCode,
    this.branchName,
  });

  final int id;
  final String agentCode;
  final String name;
  final String phone;
  final bool mustChangePassword;
  final String? username;
  final String? email;
  final String? image;
  final double commissionPercent;
  final String? joinDate;
  final int? branchId;
  final String? branchCode;
  final String? branchName;

  factory Agent.fromJson(Map<String, dynamic> j) => Agent(
    id: _i(j['id']),
    agentCode: _s(j['agent_code']),
    name: _s(j['name']),
    phone: _s(j['phone']),
    mustChangePassword: _b(j['must_change_password']),
    username: _sn(j['username']),
    email: _sn(j['email']),
    image: _sn(j['image']),
    commissionPercent: _d(j['commission_percent']),
    joinDate: _sn(j['join_date']),
    branchId: j['branch_id'] == null ? null : _i(j['branch_id']),
    branchCode: _sn(j['branch_code']),
    branchName: _sn(j['branch_name']),
  );
}

/// A scheme offered by the company (the catalogue a customer can join).
class Scheme {
  Scheme({
    required this.id,
    required this.name,
    required this.code,
    required this.amount,
    required this.totalInstallments,
    required this.paymentInterval,
    this.minAmount = 0,
    this.maxAmount = 0,
    this.flexibleAmount = false,
    this.durationMonths = 0,
    this.bonusType,
    this.bonusValue = 0,
    this.maturityValue = 0,
    this.gstPercent = 0,
    this.description,
    this.image,
    this.branchCode,
    this.branchName,
  });

  final int id;
  final String name;
  final String code;
  final double amount;
  final int totalInstallments;
  final String paymentInterval;
  final double minAmount;
  final double maxAmount;
  final bool flexibleAmount;
  final int durationMonths;
  final String? bonusType;
  final double bonusValue;
  final double maturityValue;
  final double gstPercent;
  final String? description;
  final String? image;
  final String? branchCode;
  final String? branchName;

  factory Scheme.fromJson(Map<String, dynamic> j) => Scheme(
    id: _i(j['id']),
    name: _s(j['name']),
    code: _s(j['code']),
    amount: _d(j['amount']),
    totalInstallments: _i(j['total_installments']),
    paymentInterval: _s(j['payment_interval']),
    minAmount: _d(j['min_amount']),
    maxAmount: _d(j['max_amount']),
    flexibleAmount: _b(j['flexible_amount']),
    durationMonths: _i(j['duration_months']),
    bonusType: _sn(j['bonus_type']),
    bonusValue: _d(j['bonus_value']),
    maturityValue: _d(j['maturity_value']),
    gstPercent: _d(j['gst_percent']),
    description: _sn(j['description']),
    image: _sn(j['image']),
    branchCode: _sn(j['branch_code']),
    branchName: _sn(j['branch_name']),
  );
}

/// A scheme the customer has actually joined.
class MyScheme {
  MyScheme({
    required this.id,
    required this.accountNo,
    required this.schemeName,
    required this.installmentAmount,
    required this.paidInstallments,
    required this.totalInstallments,
    required this.status,
    this.pendingInstallments = 0,
    this.progress = 0,
    this.totalPaid = 0,
    this.totalGram = 0,
    this.startDate,
    this.maturityDate,
  });

  final int id;
  final String accountNo;
  final String schemeName;
  final double installmentAmount;
  final int paidInstallments;
  final int totalInstallments;
  final String status;
  final int pendingInstallments;
  final double progress;
  final double totalPaid;
  final double totalGram;
  final String? startDate;
  final String? maturityDate;

  bool get isActive => status.toUpperCase() == 'ACTIVE';

  /// 0..1, safe for a LinearProgressIndicator.
  double get progressFraction {
    if (progress > 0) return (progress / 100).clamp(0.0, 1.0);
    if (totalInstallments == 0) return 0;
    return (paidInstallments / totalInstallments).clamp(0.0, 1.0);
  }

  factory MyScheme.fromJson(Map<String, dynamic> j) => MyScheme(
    id: _i(j['id']),
    accountNo: _s(j['account_no']),
    schemeName: _s(j['scheme']),
    installmentAmount: _d(j['installment_amount']),
    paidInstallments: _i(j['paid_installments']),
    totalInstallments: _i(j['total_installments']),
    status: _s(j['status']).isEmpty ? 'ACTIVE' : _s(j['status']),
    pendingInstallments: _i(j['pending_installments']),
    progress: _d(j['progress']),
    totalPaid: _d(j['total_paid']),
    totalGram: _d(j['total_gram']),
    startDate: _sn(j['start_date']),
    maturityDate: _sn(j['maturity_date']),
  );
}

/// One row of the installment schedule.
class Installment {
  Installment({
    required this.no,
    required this.dueDate,
    required this.amount,
    required this.status,
    this.paidAmount = 0,
    this.gram = 0,
    this.installmentId,
    this.customerSchemeId,
    this.customerName,
    this.customerPhone,
    this.customerId,
    this.accountNo,
    this.schemeName,
    this.overdue = false,
  });

  final int no;
  final String dueDate;
  final double amount;
  final String status;
  final double paidAmount;
  final double gram;

  // Only present on the agent due-list payload.
  final int? installmentId;
  final int? customerSchemeId;
  final String? customerName;
  final String? customerPhone;
  final int? customerId;
  final String? accountNo;
  final String? schemeName;
  final bool overdue;

  double get balance => (amount - paidAmount).clamp(0, double.infinity);

  factory Installment.fromJson(Map<String, dynamic> j) => Installment(
    no: _i(j['no'] ?? j['installment_no']),
    dueDate: _s(j['due_date']),
    amount: _d(j['amount']),
    status: _s(j['status']),
    paidAmount: _d(j['paid_amount']),
    gram: _d(j['gram']),
    installmentId: j['installment_id'] == null ? null : _i(j['installment_id']),
    customerSchemeId: j['customer_scheme_id'] == null
        ? null
        : _i(j['customer_scheme_id']),
    customerName: _sn(j['customer']),
    customerPhone: _sn(j['phone']),
    customerId: j['customer_id'] == null ? null : _i(j['customer_id']),
    accountNo: _sn(j['account_no']),
    schemeName: _sn(j['scheme']),
    overdue: _b(j['overdue']),
  );
}

/// A payment (submitted by the customer, collected by an agent, or online).
class Payment {
  Payment({
    required this.id,
    required this.receiptNo,
    required this.amount,
    required this.total,
    required this.date,
    required this.mode,
    required this.status,
    this.tax = 0,
    this.gram = 0,
    this.txnRef,
    this.screenshot,
    this.customerName,
    this.regNo,
  });

  final int id;
  final String receiptNo;
  final double amount;
  final double total;
  final String date;
  final String mode;
  final String status;
  final double tax;
  final double gram;
  final String? txnRef;
  final String? screenshot;
  final String? customerName;
  final String? regNo;

  bool get isPending => status.toUpperCase() == 'PENDING';
  bool get isApproved => status.toUpperCase() == 'APPROVED';
  bool get isRejected => status.toUpperCase() == 'REJECTED';

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
    id: _i(j['id']),
    receiptNo: _s(j['receipt_no']),
    amount: _d(j['amount']),
    total: _d(j['total']),
    date: _s(j['date']),
    mode: _s(j['mode']),
    status: _s(j['status']),
    tax: _d(j['tax']),
    gram: _d(j['gram']),
    txnRef: _sn(j['txn_ref']),
    screenshot: _sn(j['screenshot']),
    customerName: _sn(j['customer']),
    regNo: _sn(j['reg_no']),
  );
}

/// Home screen payload: banners, live rates, schemes, offer posters.
class HomeData {
  HomeData({
    required this.banners,
    required this.rates,
    required this.schemes,
    required this.offers,
  });

  final List<Banner> banners;
  final List<MetalRate> rates;
  final List<Scheme> schemes;
  final List<Offer> offers;

  bool get hasPosters => banners.isNotEmpty || offers.isNotEmpty;

  static HomeData empty() =>
      HomeData(banners: [], rates: [], schemes: [], offers: []);

  factory HomeData.fromJson(Map<String, dynamic> j) => HomeData(
    banners: ((j['banners'] as List?) ?? [])
        .map((e) => Banner.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    rates: ((j['rates'] as List?) ?? [])
        .map((e) => MetalRate.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    schemes: ((j['schemes'] as List?) ?? [])
        .map((e) => Scheme.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    offers: ((j['offers'] as List?) ?? [])
        .map((e) => Offer.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
  );
}

class Banner {
  Banner({required this.id, required this.image, this.title, this.link});

  final int id;
  final String image;
  final String? title;
  final String? link;

  factory Banner.fromJson(Map<String, dynamic> j) => Banner(
    id: _i(j['id']),
    image: _s(j['image']),
    title: _sn(j['title']),
    link: _sn(j['link']),
  );
}

class Offer {
  Offer({
    required this.id,
    required this.title,
    this.code,
    this.discount = 0,
    this.image,
  });

  final int id;
  final String title;
  final String? code;
  final double discount;
  final String? image;

  factory Offer.fromJson(Map<String, dynamic> j) => Offer(
    id: _i(j['id']),
    title: _s(j['title']),
    code: _sn(j['code']),
    discount: _d(j['discount']),
    image: _sn(j['image']),
  );
}

/// A jewellery item in the shop catalogue.
class Product {
  Product({
    required this.id,
    required this.name,
    this.category,
    this.weight = 0,
    this.price = 0,
    this.image,
    this.description,
  });

  final int id;
  final String name;
  final String? category;
  final double weight;
  final double price;
  final String? image;
  final String? description;

  factory Product.fromJson(Map<String, dynamic> j) => Product(
    id: _i(j['id']),
    name: _s(j['name']),
    category: _sn(j['category']),
    weight: _d(j['weight']),
    price: _d(j['price']),
    image: _sn(j['image']),
    description: _sn(j['description']),
  );
}

/// A catalogue category (Rings, Necklaces, ...).
class Category {
  Category({required this.id, required this.name, this.image});

  final int id;
  final String name;
  final String? image;

  factory Category.fromJson(Map<String, dynamic> j) =>
      Category(id: _i(j['id']), name: _s(j['name']), image: _sn(j['image']));
}

class MetalRate {
  MetalRate({required this.metal, required this.rate, this.code, this.unit});

  final String metal;
  final double rate;
  final String? code;
  final String? unit;

  factory MetalRate.fromJson(Map<String, dynamic> j) => MetalRate(
    metal: _s(j['metal']),
    rate: _d(j['rate']),
    code: _sn(j['code']),
    unit: _sn(j['unit']),
  );
}

/// Wallet / points summary.
class WalletSummary {
  WalletSummary({
    this.walletAmount = 0,
    this.totalGram = 0,
    this.pointsBalance = 0,
    this.pointsRedeemed = 0,
    this.pointsTotal = 0,
    this.goldRate = 0,
    this.goldValue = 0,
  });

  final double walletAmount;
  final double totalGram;
  final double pointsBalance;
  final double pointsRedeemed;
  final double pointsTotal;
  final double goldRate;
  final double goldValue;

  factory WalletSummary.fromJson(Map<String, dynamic> j) => WalletSummary(
    walletAmount: _d(j['wallet_amount']),
    totalGram: _d(j['total_gram']),
    pointsBalance: _d(j['points_balance']),
    pointsRedeemed: _d(j['points_redeemed']),
    pointsTotal: _d(j['points_total']),
    goldRate: _d(j['gold_rate']),
    goldValue: _d(j['gold_value']),
  );
}

/// What the payment screen should offer: gateway, UPI id, bank accounts.
class PaymentMethods {
  PaymentMethods({
    required this.gatewayEnabled,
    this.gateway = 'razorpay',
    this.browserCheckout = false,
    this.razorpayKey,
    this.themeColor,
    this.upiId,
    this.upiName,
    this.qrImage,
    this.banks = const [],
  });

  final bool gatewayEnabled;

  /// razorpay, hdfc or omniware - one gateway for the whole ERP, set on the server.
  final String gateway;

  /// HDFC and Omniware: the bank's own page opens in the browser.
  final bool browserCheckout;
  final String? razorpayKey;
  final String? themeColor;
  final String? upiId;
  final String? upiName;
  final String? qrImage;
  final List<BankAccount> banks;

  factory PaymentMethods.fromJson(Map<String, dynamic> j) {
    final upi = (j['manual_upi'] as Map?) ?? const {};

    return PaymentMethods(
      gatewayEnabled: _b(j['gateway_enabled']),
      gateway: _s(j['gateway']).isEmpty ? 'razorpay' : _s(j['gateway']),
      browserCheckout:
          _s(j['checkout']) == 'browser' ||
          _s(j['gateway']) == 'hdfc' ||
          _s(j['gateway']) == 'omniware',
      razorpayKey: _sn(j['razorpay_key']),
      themeColor: _sn(j['theme_color']),
      upiId: _sn(upi['upi_id']),
      upiName: _sn(upi['name']),
      qrImage: _sn(upi['qr_image']),
      banks: ((j['banks'] as List?) ?? [])
          .map((e) => BankAccount.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

class BankAccount {
  BankAccount({
    required this.id,
    required this.bankName,
    this.beneficiaryName,
    this.accountNo,
    this.ifsc,
    this.branch,
    this.upiId,
    this.qrImage,
  });

  final int id;
  final String bankName;
  final String? beneficiaryName;
  final String? accountNo;
  final String? ifsc;
  final String? branch;
  final String? upiId;
  final String? qrImage;

  factory BankAccount.fromJson(Map<String, dynamic> j) => BankAccount(
    id: _i(j['id']),
    bankName: _s(j['bank_name']),
    beneficiaryName: _sn(j['beneficiary_name']),
    accountNo: _sn(j['account_no']),
    ifsc: _sn(j['ifsc']),
    branch: _sn(j['branch']),
    upiId: _sn(j['upi_id']),
    qrImage: _sn(j['qr_image']),
  );
}

/// A Razorpay order, ready to hand to the checkout sheet.
class GatewayOrder {
  GatewayOrder({
    required this.orderNo,
    required this.razorpayOrderId,
    required this.razorpayKey,
    this.checkoutUrl,
    required this.amountPaise,
    required this.amount,
    required this.currency,
    required this.name,
    this.description,
    this.themeColor,
    this.prefillName,
    this.prefillContact,
    this.prefillEmail,
  });

  final String orderNo;
  final String razorpayOrderId;
  final String razorpayKey;

  /// HDFC / Omniware: the bank's payment page.
  final String? checkoutUrl;
  final int amountPaise;
  final double amount;
  final String currency;
  final String name;
  final String? description;
  final String? themeColor;
  final String? prefillName;
  final String? prefillContact;
  final String? prefillEmail;

  factory GatewayOrder.fromJson(Map<String, dynamic> j) {
    final prefill = (j['prefill'] as Map?) ?? const {};

    return GatewayOrder(
      orderNo: _s(j['order_no']),
      razorpayOrderId: _s(j['razorpay_order_id']),
      razorpayKey: _s(j['razorpay_key']),
      checkoutUrl: _sn(j['checkout_url']),
      amountPaise: _i(j['amount_paise']),
      amount: _d(j['amount']),
      currency: _s(j['currency']).isEmpty ? 'INR' : _s(j['currency']),
      name: _s(j['name']),
      description: _sn(j['description']),
      themeColor: _sn(j['theme_color']),
      prefillName: _sn(prefill['name']),
      prefillContact: _sn(prefill['contact']),
      prefillEmail: _sn(prefill['email']),
    );
  }
}

/// Agent home screen counters.
class AgentDashboard {
  AgentDashboard({
    this.name = '',
    this.agentCode = '',
    this.commissionPercent = 0,
    this.totalCustomers = 0,
    this.activeCustomers = 0,
    this.activeSchemes = 0,
    this.collectionToday = 0,
    this.collectionMonth = 0,
    this.collectionTotal = 0,
    this.pendingApproval = 0,
    this.pendingCommission = 0,
    this.dueToday = 0,
    this.overdue = 0,
  });

  final String name;
  final String agentCode;
  final double commissionPercent;
  final int totalCustomers;
  final int activeCustomers;
  final int activeSchemes;
  final double collectionToday;
  final double collectionMonth;
  final double collectionTotal;
  final double pendingApproval;
  final double pendingCommission;
  final int dueToday;
  final int overdue;

  factory AgentDashboard.fromJson(Map<String, dynamic> j) {
    final agent = (j['agent'] as Map?) ?? const {};

    return AgentDashboard(
      name: _s(agent['name']),
      agentCode: _s(agent['agent_code']),
      commissionPercent: _d(agent['commission_percent']),
      totalCustomers: _i(j['total_customers']),
      activeCustomers: _i(j['active_customers']),
      activeSchemes: _i(j['active_schemes']),
      collectionToday: _d(j['collection_today']),
      collectionMonth: _d(j['collection_month']),
      collectionTotal: _d(j['collection_total']),
      pendingApproval: _d(j['pending_approval']),
      pendingCommission: _d(j['pending_commission']),
      dueToday: _i(j['due_today']),
      overdue: _i(j['overdue']),
    );
  }
}

/// One customer in the agent's book.
class AgentCustomer {
  AgentCustomer({
    required this.id,
    required this.regNo,
    required this.name,
    required this.phone,
    this.photo,
    this.walletAmount = 0,
    this.totalGram = 0,
    this.activeSchemes = 0,
    this.status = true,
  });

  final int id;
  final String regNo;
  final String name;
  final String phone;
  final String? photo;
  final double walletAmount;
  final double totalGram;
  final int activeSchemes;
  final bool status;

  factory AgentCustomer.fromJson(Map<String, dynamic> j) => AgentCustomer(
    id: _i(j['id']),
    regNo: _s(j['reg_no']),
    name: _s(j['name']),
    phone: _s(j['phone']),
    photo: _sn(j['photo']),
    walletAmount: _d(j['wallet_amount']),
    totalGram: _d(j['total_gram']),
    activeSchemes: _i(j['active_schemes']),
    status: j['status'] == null ? true : _b(j['status']),
  );
}

/// Agent commission statement.
class CommissionSummary {
  CommissionSummary({
    this.commissionPercent = 0,
    this.collectedTotal = 0,
    this.earned = 0,
    this.paid = 0,
    this.pending = 0,
    this.payouts = const [],
  });

  final double commissionPercent;
  final double collectedTotal;
  final double earned;
  final double paid;
  final double pending;
  final List<Payout> payouts;

  factory CommissionSummary.fromJson(Map<String, dynamic> j) =>
      CommissionSummary(
        commissionPercent: _d(j['commission_percent']),
        collectedTotal: _d(j['collected_total']),
        earned: _d(j['earned']),
        paid: _d(j['paid']),
        pending: _d(j['pending']),
        payouts: ((j['payouts'] as List?) ?? [])
            .map((e) => Payout.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class Payout {
  Payout({
    this.from,
    this.to,
    this.collectedAmount = 0,
    this.amount = 0,
    this.receivedDate,
    this.mode,
    this.status = 'PENDING',
  });

  final String? from;
  final String? to;
  final double collectedAmount;
  final double amount;
  final String? receivedDate;
  final String? mode;
  final String status;

  factory Payout.fromJson(Map<String, dynamic> j) => Payout(
    from: _sn(j['from']),
    to: _sn(j['to']),
    collectedAmount: _d(j['collected_amount']),
    amount: _d(j['amount']),
    receivedDate: _sn(j['received_date']),
    mode: _sn(j['mode']),
    status: _s(j['status']),
  );
}

/// One line of the customer's ledger statement.
class PassbookLine {
  PassbookLine({
    required this.date,
    required this.particulars,
    this.voucherNo,
    this.debit = 0,
    this.credit = 0,
    this.balance = 0,
  });

  final String date;
  final String particulars;
  final String? voucherNo;
  final double debit;
  final double credit;
  final double balance;

  factory PassbookLine.fromJson(Map<String, dynamic> j) => PassbookLine(
    date: _s(j['date']),
    particulars: _s(j['particulars']),
    voucherNo: _sn(j['voucher_no']),
    debit: _d(j['debit']),
    credit: _d(j['credit']),
    balance: _d(j['balance']),
  );
}

/// A points ledger entry.
class PointTxn {
  PointTxn({
    required this.type,
    required this.points,
    required this.date,
    this.source,
    this.note,
  });

  final String type;
  final double points;
  final String date;
  final String? source;
  final String? note;

  factory PointTxn.fromJson(Map<String, dynamic> j) => PointTxn(
    type: _s(j['type']),
    points: _d(j['points']),
    date: _s(j['date']),
    source: _sn(j['source']),
    note: _sn(j['note']),
  );
}

class AppNotification {
  AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    this.kind,
    this.readAt,
    this.sentAt,
  });

  final int id;
  final String title;
  final String message;
  final String type;

  /// What the server says it is about, e.g. "birthday" or "anniversary".
  final String? kind;
  final String? readAt;
  final String? sentAt;

  bool get isRead => readAt != null;
  bool get isWish =>
      kind == 'birthday' || kind == 'anniversary' || type == 'BIRTHDAY';

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
    id: _i(j['id']),
    title: _s(j['title']),
    message: _s(j['message']),
    type: _s(j['type']),
    kind: j['data'] is Map ? _sn((j['data'] as Map)['kind']) : null,
    readAt: _sn(j['read_at']),
    sentAt: _sn(j['sent_at']),
  );
}
