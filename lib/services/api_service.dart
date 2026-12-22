import '../core/api_client.dart';
import '../models/models.dart';

List<Map<String, dynamic>> _rows(dynamic data) {
  // Endpoints return either a bare list or a Laravel paginator.
  final list = data is Map
      ? (data['data'] as List? ?? const [])
      : (data as List? ?? const []);
  return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
}

Map<String, dynamic> _obj(dynamic data) =>
    Map<String, dynamic>.from((data as Map?) ?? const {});

/// Public endpoints — no token needed. Used by the landing screen.
class PublicApi {
  PublicApi(this._api);

  final ApiClient _api;

  Future<AppConfig> appConfig() async =>
      AppConfig.fromJson(_obj(await _api.get('/app-config')));

  Future<HomeData> home() async =>
      HomeData.fromJson(_obj(await _api.get('/home')));

  Future<List<Branch>> branches() async =>
      _rows(await _api.get('/branches')).map(Branch.fromJson).toList();

  Future<List<Scheme>> schemes({int? branchId}) async => _rows(
    await _api.get(
      '/schemes',
      query: {if (branchId != null) 'branch_id': branchId},
    ),
  ).map(Scheme.fromJson).toList();

  Future<List<MetalRate>> rates() async =>
      _rows(await _api.get('/rates')).map(MetalRate.fromJson).toList();

  Future<List<BankAccount>> banks() async =>
      _rows(await _api.get('/banks')).map(BankAccount.fromJson).toList();

  /// Jewellery catalogue. `/products` is paginated, so _rows unwraps it.
  Future<List<Product>> products({int? categoryId}) async => _rows(
    await _api.get(
      '/products',
      query: {if (categoryId != null) 'category_id': categoryId},
    ),
  ).map(Product.fromJson).toList();

  Future<List<Category>> categories() async =>
      _rows(await _api.get('/categories')).map(Category.fromJson).toList();

  /// `type` is TERMS, PRIVACY, ABOUT, ...
  Future<List<Map<String, dynamic>>> content(String type) async {
    final data = await _api.get('/content/$type');
    if (data is Map) return [Map<String, dynamic>.from(data)];
    return _rows(data);
  }
}

/// Customer authentication: password, OTP, registration, password change.
class AuthApi {
  AuthApi(this._api);

  final ApiClient _api;

  Future<({String token, Customer customer})> login({
    required String loginId,
    int? branchId,
    required String password,
  }) async {
    final res = await _api.postRaw(
      '/auth/login',
      body: {
        'login_id': loginId,
        if (branchId != null) 'branch_id': branchId,
        'password': password,
      },
    );

    return (
      token: res['token'] as String,
      customer: Customer.fromJson(_obj(res['data'])),
    );
  }

  /// Password self registration, used while the server has OTP switched off.
  Future<({String token, Customer customer})> register({
    required String name,
    required String phone,
    required String password,
    String? email,
    String? referredBy,
    int? branchId,
  }) async {
    final res = await _api.postRaw(
      '/auth/register',
      body: {
        'name': name,
        'phone': phone,
        'password': password,
        if (branchId != null) 'branch_id': branchId,
        if (email != null && email.isNotEmpty) 'email': email,
        if (referredBy != null && referredBy.isNotEmpty)
          'referred_by': referredBy,
      },
    );

    return (
      token: res['token'] as String,
      customer: Customer.fromJson(_obj(res['data'])),
    );
  }

  /// Asks the server to text an OTP. In debug the server echoes the code back,
  /// which we surface so the tester does not need a real SIM.
  Future<({int resendAfter, String? debugCode})> requestOtp({
    required String phone,
    String purpose = 'LOGIN',
  }) async {
    final data = _obj(
      await _api.post(
        '/auth/otp/request',
        body: {'phone': phone, 'purpose': purpose},
      ),
    );

    return (
      resendAfter: (data['resend_after'] as num?)?.toInt() ?? 60,
      debugCode: data['code']?.toString(),
    );
  }

  Future<({String token, Customer customer})> verifyOtp({
    required String phone,
    required String otp,
    int? branchId,
  }) async {
    final res = await _api.postRaw(
      '/auth/otp/verify',
      body: {
        'phone': phone,
        'otp': otp,
        if (branchId != null) 'branch_id': branchId,
      },
    );

    return (
      token: res['token'] as String,
      customer: Customer.fromJson(_obj(res['data'])),
    );
  }

  /// OTP-verified self registration. A blank password means "use my phone
  /// number", and the server then flags must_change_password.
  Future<({String token, Customer customer})> registerWithOtp({
    required String name,
    required String phone,
    required String otp,
    String? email,
    String? password,
    String? referredBy,
    int? branchId,
  }) async {
    final res = await _api.postRaw(
      '/auth/otp/register',
      body: {
        'name': name,
        'phone': phone,
        'otp': otp,
        if (branchId != null) 'branch_id': branchId,
        if (email != null && email.isNotEmpty) 'email': email,
        if (password != null && password.isNotEmpty) 'password': password,
        if (referredBy != null && referredBy.isNotEmpty)
          'referred_by': referredBy,
      },
    );

    return (
      token: res['token'] as String,
      customer: Customer.fromJson(_obj(res['data'])),
    );
  }

  Future<void> resetPassword({
    required String phone,
    required String otp,
    required String password,
  }) => _api.post(
    '/auth/forgot-password',
    body: {
      'phone': phone,
      'otp': otp,
      'password': password,
      'password_confirmation': password,
    },
  );

  Future<Customer> me() async =>
      Customer.fromJson(_obj(await _api.get('/auth/me')));

  Future<Customer> changePassword({
    required String currentPassword,
    required String password,
  }) async {
    final res = await _api.postRaw(
      '/auth/change-password',
      body: {
        'current_password': currentPassword,
        'password': password,
        'password_confirmation': password,
      },
    );

    return Customer.fromJson(_obj(res['data']));
  }

  Future<Customer> updateProfile(Map<String, dynamic> fields) async =>
      Customer.fromJson(_obj(await _api.put('/auth/profile', body: fields)));

  /// Uploads a new profile photo (multipart POST to the same endpoint).
  Future<Customer> uploadPhoto(String filePath) async => Customer.fromJson(
    _obj(
      await _api.upload(
        '/auth/profile',
        fields: const {},
        filePath: filePath,
        fileField: 'photo',
      ),
    ),
  );

  Future<void> logout() => _api.post('/auth/logout');
}

/// Everything a signed-in customer does.
class CustomerApi {
  Future<List<AppNotification>> notifications() async => _rows(
    await _api.get('/notifications'),
  ).map(AppNotification.fromJson).toList();

  Future<void> markNotificationRead(int id) =>
      _api.post('/notifications/$id/read');

  CustomerApi(this._api);

  final ApiClient _api;

  Future<List<MyScheme>> mySchemes() async =>
      _rows(await _api.get('/my/schemes')).map(MyScheme.fromJson).toList();

  Future<
    ({MyScheme scheme, List<Installment> installments, List<Payment> payments})
  >
  schemeDetail(int id) async {
    final d = _obj(await _api.get('/my/schemes/$id'));

    return (
      scheme: MyScheme.fromJson({...d, 'id': id}),
      installments: ((d['installments'] as List?) ?? [])
          .map((e) => Installment.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      payments: ((d['payments'] as List?) ?? [])
          .map((e) => Payment.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Future<String> joinScheme({
    required int schemeId,
    double? installmentAmount,
  }) async {
    final d = _obj(
      await _api.post(
        '/my/schemes/join',
        body: {
          'scheme_id': schemeId,
          if (installmentAmount != null)
            'installment_amount': installmentAmount,
        },
      ),
    );

    return d['account_no']?.toString() ?? '';
  }

  Future<List<Payment>> payments() async =>
      _rows(await _api.get('/my/payments')).map(Payment.fromJson).toList();

  /// Manual payment: customer paid by GPay/UPI/bank and uploads the proof.
  Future<Payment> submitManualPayment({
    required double amount,
    required String mode,
    int? customerSchemeId,
    String? txnRef,
    int? bankId,
    String? remarks,
    String? screenshotPath,

    /// The online order this proof is for, when a gateway payment failed.
    String? gatewayOrderId,
  }) async {
    final data = await _api.upload(
      '/my/payments',
      fields: {
        'amount': amount,
        'payment_mode': mode,
        if (customerSchemeId != null) 'customer_scheme_id': customerSchemeId,
        if (txnRef != null && txnRef.isNotEmpty) 'txn_ref': txnRef,
        if (bankId != null) 'bank_id': bankId,
        if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
        if (gatewayOrderId != null && gatewayOrderId.isNotEmpty)
          'gateway_order_id': gatewayOrderId,
      },
      filePath: screenshotPath,
    );

    return Payment.fromJson(_obj(data));
  }

  Future<WalletSummary> wallet() async =>
      WalletSummary.fromJson(_obj(await _api.get('/my/wallet')));

  Future<List<PointTxn>> points() async =>
      _rows(await _api.get('/my/points')).map(PointTxn.fromJson).toList();

  Future<void> redeemPoints(double points, {String? note}) => _api.post(
    '/my/points/redeem',
    body: {'points': points, if (note != null && note.isNotEmpty) 'note': note},
  );

  Future<({double opening, double closing, List<PassbookLine> lines})>
  passbook() async {
    final d = _obj(await _api.get('/my/passbook'));

    return (
      opening: (d['opening'] as num?)?.toDouble() ?? 0,
      closing: (d['closing'] as num?)?.toDouble() ?? 0,
      lines: ((d['lines'] as List?) ?? [])
          .map(
            (e) => PassbookLine.fromJson(Map<String, dynamic>.from(e as Map)),
          )
          .toList(),
    );
  }
}

/// Razorpay order lifecycle.
class PaymentApi {
  PaymentApi(this._api);

  final ApiClient _api;

  Future<PaymentMethods> methods() async =>
      PaymentMethods.fromJson(_obj(await _api.get('/payment/methods')));

  Future<GatewayOrder> createOrder({
    required double amount,
    int? customerSchemeId,
  }) async => GatewayOrder.fromJson(
    _obj(
      await _api.post(
        '/payment/order',
        body: {
          'amount': amount,
          if (customerSchemeId != null) 'customer_scheme_id': customerSchemeId,
        },
      ),
    ),
  );

  /// Hands the checkout result back for signature verification. Only after
  /// this succeeds is the money actually booked against the scheme.
  Future<Payment> verify({
    required String orderId,
    required String paymentId,
    required String signature,
  }) async {
    final d = _obj(
      await _api.post(
        '/payment/verify',
        body: {
          'razorpay_order_id': orderId,
          'razorpay_payment_id': paymentId,
          'razorpay_signature': signature,
        },
      ),
    );

    return Payment.fromJson(_obj(d['payment']));
  }

  /// After the bank's page: the server asks the bank itself and answers
  /// paid / failed / still waiting.
  Future<({bool paid, String status, String? reason, Payment? payment})>
  orderStatus(String orderNo) async {
    final d = _obj(await _api.get('/payment/order/$orderNo'));
    final p = d['payment'];
    return (
      paid: d['paid'] == true,
      status: '${d['status'] ?? ''}',
      reason: d['failure_reason'] as String?,
      payment: p is Map ? Payment.fromJson(Map<String, dynamic>.from(p)) : null,
    );
  }

  Future<void> reportFailure({required String orderId, String? reason}) =>
      _api.post(
        '/payment/failed',
        body: {
          'razorpay_order_id': orderId,
          if (reason != null) 'reason': reason,
        },
      );
}

/// Agent login and field operations.
class AgentApi {
  AgentApi(this._api);

  final ApiClient _api;

  Future<({String token, Agent agent})> login({
    required String username,
    int? branchId,
    required String password,
  }) async {
    final res = await _api.postRaw(
      '/agent/login',
      body: {
        'agent_code': username,
        if (branchId != null) 'branch_id': branchId,
        'password': password,
      },
    );

    return (
      token: res['token'] as String,
      agent: Agent.fromJson(_obj(res['data'])),
    );
  }

  Future<Agent> me() async => Agent.fromJson(_obj(await _api.get('/agent/me')));

  Future<Agent> changePassword({
    required String currentPassword,
    required String password,
  }) async {
    final res = await _api.postRaw(
      '/agent/change-password',
      body: {
        'current_password': currentPassword,
        'password': password,
        'password_confirmation': password,
      },
    );

    return Agent.fromJson(_obj(res['data']));
  }

  Future<void> logout() => _api.post('/agent/logout');

  Future<AgentDashboard> dashboard() async =>
      AgentDashboard.fromJson(_obj(await _api.get('/agent/dashboard')));

  Future<List<AgentCustomer>> customers({String? search}) async => _rows(
    await _api.get(
      '/agent/customers',
      query: {if (search != null && search.isNotEmpty) 'search': search},
    ),
  ).map(AgentCustomer.fromJson).toList();

  Future<
    ({AgentCustomer customer, List<MyScheme> schemes, List<Payment> payments})
  >
  customerDetail(int id) async {
    final d = _obj(await _api.get('/agent/customers/$id'));

    return (
      customer: AgentCustomer.fromJson(d),
      schemes: ((d['schemes'] as List?) ?? [])
          .map((e) => MyScheme.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      payments: ((d['recent_payments'] as List?) ?? [])
          .map((e) => Payment.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }

  Future<AgentCustomer> addCustomer({
    required String name,
    required String phone,
    String? email,
    String? address,
    String? pincode,
    DateTime? dob,
    DateTime? anniversaryDate,
  }) async => AgentCustomer.fromJson(
    _obj(
      await _api.post(
        '/agent/customers',
        body: {
          'name': name,
          'phone': phone,
          if (email != null && email.isNotEmpty) 'email': email,
          if (address != null && address.isNotEmpty) 'address': address,
          if (pincode != null && pincode.isNotEmpty) 'pincode': pincode,
          if (dob != null) 'dob': _ymd(dob),
          if (anniversaryDate != null)
            'anniversary_date': _ymd(anniversaryDate),
        },
      ),
    ),
  );

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<String> joinScheme({
    required int customerId,
    required int schemeId,
    double? installmentAmount,
  }) async {
    final d = _obj(
      await _api.post(
        '/agent/schemes/join',
        body: {
          'customer_id': customerId,
          'scheme_id': schemeId,
          if (installmentAmount != null)
            'installment_amount': installmentAmount,
        },
      ),
    );

    return d['account_no']?.toString() ?? '';
  }

  Future<Payment> collect({
    required int customerId,
    required double amount,
    required String mode,
    int? customerSchemeId,
    String? txnRef,
    String? remarks,
    String? screenshotPath,
  }) async {
    final data = await _api.upload(
      '/agent/collections',
      fields: {
        'customer_id': customerId,
        'amount': amount,
        'payment_mode': mode,
        if (customerSchemeId != null) 'customer_scheme_id': customerSchemeId,
        if (txnRef != null && txnRef.isNotEmpty) 'txn_ref': txnRef,
        if (remarks != null && remarks.isNotEmpty) 'remarks': remarks,
      },
      filePath: screenshotPath,
    );

    return Payment.fromJson(_obj(data));
  }

  Future<List<Payment>> collections({String? status}) async => _rows(
    await _api.get(
      '/agent/collections',
      query: {if (status != null && status.isNotEmpty) 'status': status},
    ),
  ).map(Payment.fromJson).toList();

  Future<List<Installment>> dueList({int days = 7}) async => _rows(
    await _api.get('/agent/due-list', query: {'days': days}),
  ).map(Installment.fromJson).toList();

  Future<CommissionSummary> commission() async =>
      CommissionSummary.fromJson(_obj(await _api.get('/agent/commission')));
}

/// Single entry point so screens only ever import one object.
class Api {
  Api._();

  static final _client = ApiClient.instance;

  static final public = PublicApi(_client);
  static final auth = AuthApi(_client);
  static final customer = CustomerApi(_client);
  static final payment = PaymentApi(_client);
  static final agent = AgentApi(_client);
}
