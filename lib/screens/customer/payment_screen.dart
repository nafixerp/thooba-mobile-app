import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';
import 'gateway_webview_screen.dart';

enum _PayMethod { gateway, upi, bank }

/// Pay an installment.
///
/// Two routes, as requested:
///  1. Razorpay checkout (UPI / GPay / card / netbanking) — verified server side
///     and booked immediately.
///  2. Pay to our UPI or bank yourself, then upload the GPay screenshot and
///     reference; the office approves it. Customers only see this while online
///     payment is unavailable.
/// When an online payment fails, the customer can send its proof (money
/// deducted) for the office to check: the "payment problem" panel.
class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, this.scheme});

  /// When null the customer is making a general payment, not against a scheme.
  final m.MyScheme? scheme;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen>
    with WidgetsBindingObserver {
  final _amount = TextEditingController();
  final _txnRef = TextEditingController();
  final _remarks = TextEditingController();

  m.PaymentMethods? _methods;
  _PayMethod _method = _PayMethod.gateway;
  m.BankAccount? _bank;

  XFile? _screenshot;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  Razorpay? _razorpay;
  String? _pendingOrderId;

  /// Set while the customer is reporting a failed online payment.
  String? _problemOrderId;

  /// The scheme this payment goes to. Opened from "Pay Now" without one, the
  /// customer's active schemes are loaded: one is picked automatically, with
  /// several the customer chooses. The server needs a scheme for every payment.
  m.MyScheme? _scheme;
  List<m.MyScheme> _schemeChoices = const [];

  /// razorpay_flutter has no web implementation, so the gateway is offered
  /// on mobile only; the web build falls back to the manual routes.
  bool get _gatewaySupported => !kIsWeb;

  @override
  void initState() {
    super.initState();

    _scheme = widget.scheme;
    _prefillAmount();

    if (_gatewaySupported) {
      _razorpay = Razorpay()
        ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _onGatewaySuccess)
        ..on(Razorpay.EVENT_PAYMENT_ERROR, _onGatewayError)
        ..on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    }

    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _razorpay?.clear();
    _amount.dispose();
    _txnRef.dispose();
    _remarks.dispose();
    super.dispose();
  }

  void _prefillAmount() {
    final s = _scheme;
    _amount.text = (s != null && s.installmentAmount > 0)
        ? s.installmentAmount.toStringAsFixed(0)
        : '';
  }

  Future<void> _load() async {
    try {
      final methods = await Api.payment.methods();

      if (widget.scheme == null) {
        final active = (await Api.customer.mySchemes())
            .where((s) => s.isActive)
            .toList();
        _schemeChoices = active;
        if (active.length == 1 && _scheme == null) {
          _scheme = active.first;
          _prefillAmount();
        }
      }

      if (!mounted) return;
      setState(() {
        _methods = methods;
        _bank = methods.banks.isNotEmpty ? methods.banks.first : null;
        // Only default to the gateway when it is actually usable.
        _method = (methods.gatewayEnabled && _gatewaySupported)
            ? _PayMethod.gateway
            : _PayMethod.upi;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  double get _amountValue => double.tryParse(_amount.text.trim()) ?? 0;

  bool _validAmount() {
    if (_scheme == null) {
      showSnack(
        context,
        _schemeChoices.isEmpty && widget.scheme == null
            ? 'Join a scheme first, then pay its installments here'
            : 'Choose the scheme you are paying for',
        error: true,
      );
      return false;
    }
    if (_amountValue <= 0) {
      showSnack(context, 'Enter the amount you want to pay', error: true);
      return false;
    }
    return true;
  }

  /* ------------------------------------------------------------------ */
  /*  Razorpay                                                           */
  /* ------------------------------------------------------------------ */

  String? _browserOrderNo;
  Timer? _pollTimer;
  int _polls = 0;

  /// True while the bank's page is open on top of this screen. Status checks
  /// wait until it closes, so a result never pops the wrong screen.
  bool _inBankPage = false;

  Future<void> _openBankPage(m.GatewayOrder order) async {
    final url = order.checkoutUrl;
    if (url == null || url.isEmpty)
      throw ApiException('The payment page could not be opened.');
    _browserOrderNo = order.orderNo;

    // The bank's page inside the app; UPI apps open from it and come back.
    _inBankPage = true;
    final returned = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => GatewayWebViewScreen(
          url: url,
          title: switch (_methods?.gateway) {
            'hdfc' => 'HDFC Bank secure payment',
            'omniware' => 'Federal Bank secure payment',
            _ => 'Secure payment',
          },
        ),
      ),
    );
    _inBankPage = false;
    if (!mounted) return;

    if (returned != true) {
      // Left the bank's page before it finished: one check, and unless it
      // was paid after all, free the screen at once instead of waiting.
      _polls = 0;
      await _checkBrowserPayment();
      if (!mounted || _browserOrderNo == null) return;
      _browserOrderNo = null;
      setState(() => _busy = false);
      await _showProblemDialog(orderId: order.orderNo, cancelled: true);
      return;
    }

    // The bank sent the customer back: ask the server now, then keep
    // checking for a while in case the bank confirms a little later.
    _startPolling();
    await _checkBrowserPayment();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the bank's page: check at once.
    if (state == AppLifecycleState.resumed &&
        _browserOrderNo != null &&
        !_inBankPage) {
      _checkBrowserPayment();
    }
  }

  void _startPolling() {
    _polls = 0;
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _checkBrowserPayment(),
    );
  }

  bool _checking = false;

  Future<void> _checkBrowserPayment() async {
    final orderNo = _browserOrderNo;
    if (orderNo == null || _checking || _inBankPage) return;
    _checking = true;
    try {
      final r = await Api.payment.orderStatus(orderNo);
      if (!mounted) return;
      if (r.paid && r.payment != null) {
        _pollTimer?.cancel();
        _browserOrderNo = null;
        setState(() => _busy = false);
        await _showSuccess(r.payment!, online: true);
        if (mounted) Navigator.pop(context, true);
      } else if (r.status == 'FAILED' && ++_polls > 3) {
        // The bank lets the customer retry on its page, so give it a moment first.
        _pollTimer?.cancel();
        _browserOrderNo = null;
        setState(() => _busy = false);
        await _showProblemDialog(
          orderId: orderNo,
          cancelled: false,
          message: r.reason ?? 'The payment failed or was cancelled.',
        );
      } else if (++_polls > 60) {
        // About 5 minutes: stop waiting here; the payment still updates if it goes through.
        _pollTimer?.cancel();
        _browserOrderNo = null;
        setState(() => _busy = false);
        await _showProblemDialog(
          orderId: orderNo,
          cancelled: false,
          message:
              'We are still waiting for the bank. If money was debited it '
              'usually shows in your payments shortly.',
        );
      }
    } catch (_) {
      // Network blip: the next check tries again.
    } finally {
      _checking = false;
    }
  }

  /* ------------------------------------------------------------------ */
  /*  Online payment                                                     */
  /* ------------------------------------------------------------------ */

  Future<void> _payWithGateway() async {
    if (!_validAmount()) return;

    setState(() => _busy = true);

    try {
      final order = await Api.payment.createOrder(
        amount: _amountValue,
        customerSchemeId: _scheme?.id,
      );

      if (_methods?.browserCheckout == true ||
          (order.checkoutUrl ?? '').isNotEmpty) {
        await _openBankPage(order);
        return;
      }

      _pendingOrderId = order.razorpayOrderId;

      _razorpay!.open({
        'key': order.razorpayKey,
        'order_id': order.razorpayOrderId,
        'amount': order.amountPaise,
        'currency': order.currency,
        'name': order.name,
        'description': order.description ?? 'Scheme payment',
        'theme': {'color': order.themeColor ?? '#C9A227'},
        'prefill': {
          'name': order.prefillName ?? '',
          'contact': order.prefillContact ?? '',
          'email': order.prefillEmail ?? '',
        },
        'retry': {'enabled': true, 'max_count': 1},
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.message, error: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.toString(), error: true);
    }
  }

  /// Checkout succeeded. The payment is only real once the server has
  /// verified the signature, so we wait for that before telling the user.
  Future<void> _onGatewaySuccess(PaymentSuccessResponse response) async {
    try {
      final payment = await Api.payment.verify(
        orderId: response.orderId ?? _pendingOrderId ?? '',
        paymentId: response.paymentId ?? '',
        signature: response.signature ?? '',
      );

      if (!mounted) return;
      setState(() => _busy = false);
      await _showSuccess(payment, online: true);

      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(
        context,
        '${e.message}\nReference: ${response.paymentId ?? '-'}',
        error: true,
      );
    }
  }

  Future<void> _onGatewayError(PaymentFailureResponse response) async {
    // Let the server close the order out so it is not left hanging.
    if (_pendingOrderId != null) {
      try {
        await Api.payment.reportFailure(
          orderId: _pendingOrderId!,
          reason: response.message ?? 'Cancelled at checkout',
        );
      } catch (_) {
        // Reporting is best-effort; the webhook also closes stale orders.
      }
    }

    if (!mounted) return;
    setState(() => _busy = false);

    final cancelled = response.code == Razorpay.PAYMENT_CANCELLED;
    await _showProblemDialog(
      orderId: _pendingOrderId,
      cancelled: cancelled,
      message: response.message,
    );
  }

  /// After a failed or cancelled checkout: try again, or report it if the
  /// money already left the customer's account.
  Future<void> _showProblemDialog({
    required String? orderId,
    required bool cancelled,
    String? message,
  }) async {
    final report = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          cancelled ? Icons.info_outline : Icons.error_outline,
          size: 44,
          color: cancelled ? AppColors.warning : AppColors.danger,
        ),
        title: Text(cancelled ? 'Payment not completed' : 'Payment failed'),
        content: Text(
          '${cancelled ? 'The payment was cancelled.' : (message?.isNotEmpty == true ? message! : 'The payment could not be completed.')}'
          '\n\nIf money was deducted from your account, send us the proof. '
          'The office will check it and add it to your account.',
          textAlign: TextAlign.center,
          style: const TextStyle(height: 1.45),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowDirection: VerticalDirection.down,
        actionsOverflowButtonSpacing: 8,
        actions: [
          if (orderId != null)
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(ctx, true),
              icon: const Icon(Icons.support_agent),
              label: const Text('Money deducted? Send proof'),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Try again'),
          ),
        ],
      ),
    );

    if (report == true && mounted) {
      setState(() {
        _problemOrderId = orderId;
        _screenshot = null;
        _txnRef.clear();
        _remarks.clear();
      });
    }
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    if (!mounted) return;
    setState(() => _busy = false);
    showSnack(
      context,
      'Continue in ${response.walletName ?? 'the wallet app'}',
    );
  }

  /* ------------------------------------------------------------------ */
  /*  Manual UPI / bank + screenshot                                     */
  /* ------------------------------------------------------------------ */

  Future<void> _pickScreenshot(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1400,
      );
      if (file == null || !mounted) return;
      setState(() => _screenshot = file);
    } catch (e) {
      if (!mounted) return;
      showSnack(context, 'Could not open the picker: $e', error: true);
    }
  }

  /// Opens GPay / PhonePe / any UPI app with the amount pre-filled.
  Future<void> _openUpiApp() async {
    final upi = _methods?.upiId;
    if (upi == null || upi.isEmpty) {
      showSnack(context, 'No UPI ID is configured yet', error: true);
      return;
    }
    if (!_validAmount()) return;

    final uri = Uri(
      scheme: 'upi',
      host: 'pay',
      queryParameters: {
        'pa': upi,
        'pn': _methods?.upiName ?? 'Thooba Jewellery',
        'am': _amountValue.toStringAsFixed(2),
        'cu': 'INR',
        'tn': _scheme != null
            ? 'Scheme ${_scheme!.accountNo}'
            : 'Scheme payment',
      },
    );

    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        showSnack(
          context,
          'No UPI app found. Pay to $upi manually, then upload the screenshot.',
          error: true,
        );
      }
    } catch (_) {
      if (!mounted) return;
      showSnack(
        context,
        'Could not open a UPI app. Pay to $upi manually, then upload the screenshot.',
        error: true,
      );
    }
  }

  Future<void> _submitManual() async {
    if (!_validAmount()) return;

    if (_screenshot == null && _txnRef.text.trim().isEmpty) {
      showSnack(
        context,
        'Add the transaction reference or a payment screenshot so we can verify it',
        error: true,
      );
      return;
    }

    setState(() => _busy = true);

    try {
      final problem = _problemOrderId != null;
      final bank = !problem && _method == _PayMethod.bank;
      final payment = await Api.customer.submitManualPayment(
        amount: _amountValue,
        mode: bank ? 'BANK' : 'UPI',
        customerSchemeId: _scheme?.id,
        txnRef: _txnRef.text.trim(),
        bankId: bank ? _bank?.id : null,
        remarks: _remarks.text.trim(),
        screenshotPath: _screenshot?.path,
        gatewayOrderId: _problemOrderId,
      );

      if (!mounted) return;
      setState(() => _busy = false);
      await _showSuccess(payment, online: false);

      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.message, error: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.toString(), error: true);
    }
  }

  Future<void> _showSuccess(m.Payment payment, {required bool online}) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: Icon(
          online ? Icons.check_circle : Icons.hourglass_top,
          size: 48,
          color: online ? AppColors.success : AppColors.warning,
        ),
        title: Text(online ? 'Payment successful' : 'Payment submitted'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              online
                  ? 'We have received ${Fmt.money(payment.total)}.'
                  : 'We received your payment details for '
                        '${Fmt.money(payment.total)}. The office will confirm it '
                        'shortly — you will see it as Approved once they do.',
              textAlign: TextAlign.center,
              style: const TextStyle(height: 1.45),
            ),
            const SizedBox(height: 14),
            SelectableText(
              'Receipt ${payment.receiptNo}',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  /* ------------------------------------------------------------------ */

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Make a Payment')),
      body: BusyOverlay(busy: _busy, child: _body()),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    final methods = _methods!;
    final gatewayUsable = methods.gatewayEnabled && _gatewaySupported;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        if (widget.scheme == null && _schemeChoices.length > 1) ...[
          DropdownButtonFormField<int>(
            initialValue: _scheme?.id,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Paying for scheme'),
            items: [
              for (final s in _schemeChoices)
                DropdownMenuItem(
                  value: s.id,
                  child: Text(
                    '${s.schemeName} · ${s.accountNo}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: _problemOrderId != null
                ? null
                : (id) => setState(() {
                    _scheme = _schemeChoices.firstWhere((s) => s.id == id);
                    _prefillAmount();
                  }),
          ),
          const SizedBox(height: 16),
        ],
        if (widget.scheme == null && _schemeChoices.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _note(
              'You have no active scheme yet. Join a scheme first, then pay '
              'its installments here.',
            ),
          ),
        if (_scheme != null) _schemeSummary(_scheme!),

        const SizedBox(height: 4),
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          enabled: _problemOrderId == null,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
          decoration: const InputDecoration(
            labelText: 'Amount to pay',
            prefixText: '₹ ',
          ),
        ),

        if (_scheme != null && _problemOrderId == null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              for (final mult in [1, 2, 3])
                ActionChip(
                  label: Text(
                    mult == 1 ? '1 installment' : '$mult installments',
                  ),
                  onPressed: () => setState(() {
                    _amount.text = (_scheme!.installmentAmount * mult)
                        .toStringAsFixed(0);
                  }),
                ),
            ],
          ),
        ],

        const SizedBox(height: 24),

        if (_problemOrderId != null) ...[
          _problemPanel(),
        ] else ...[
          const Text(
            'How do you want to pay?',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
          const SizedBox(height: 10),

          // Customers pay online. Paying to our UPI / bank directly is offered
          // only while online payment is unavailable.
          if (gatewayUsable)
            _methodTile(
              method: _PayMethod.gateway,
              icon: Icons.bolt,
              title: 'Pay online (instant)',
              subtitle: 'UPI, GPay, card or netbanking — confirmed immediately',
            ),

          if (!gatewayUsable) ...[
            _note(
              kIsWeb && methods.gatewayEnabled
                  ? 'Online checkout is available in the Android and iOS app. '
                        'Here, pay directly to our UPI or bank and upload the proof.'
                  : 'Online payment is not available right now. Pay directly to '
                        'our UPI / GPay or bank and upload the screenshot; the '
                        'office will confirm it.',
            ),
            const SizedBox(height: 10),
            _methodTile(
              method: _PayMethod.upi,
              icon: Icons.qr_code_2,
              title: 'Pay to our UPI / GPay',
              subtitle: 'Pay yourself, then upload the screenshot for approval',
            ),
            if (methods.banks.isNotEmpty)
              _methodTile(
                method: _PayMethod.bank,
                icon: Icons.account_balance_outlined,
                title: 'Bank transfer',
                subtitle: 'NEFT / IMPS to our account, then upload the receipt',
              ),
          ],

          const SizedBox(height: 24),

          if (_method == _PayMethod.gateway && gatewayUsable) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _payWithGateway,
              icon: const Icon(Icons.lock_outline),
              label: Text(
                _amountValue > 0
                    ? 'Pay ${Fmt.money(_amountValue)} securely'
                    : 'Pay securely',
              ),
            ),
            const SizedBox(height: 10),
            Center(
              child: Text(switch (methods.gateway) {
                'hdfc' => 'Secured by HDFC Bank',
                'omniware' => 'Secured by Federal Bank (Omniware)',
                _ => 'Powered by Razorpay',
              }, style: const TextStyle(fontSize: 11, color: Colors.black45)),
            ),
          ] else ...[
            _manualPanel(methods),
          ],
        ],
      ],
    );
  }

  /// "Payment problem" support window: proof for a failed online payment.
  Widget _problemPanel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.warning.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.warning.withValues(alpha: 0.45),
            ),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.support_agent, color: AppColors.warning),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Payment problem\n'
                  'Money deducted but the payment failed? Upload the screenshot '
                  'from your bank or UPI app and the reference number. The '
                  'office will check it and add it to your account.',
                  style: TextStyle(height: 1.45, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _txnRef,
          decoration: const InputDecoration(
            labelText: 'Transaction / UTR reference',
            prefixIcon: Icon(Icons.tag),
            hintText: 'e.g. 412345678901',
          ),
        ),
        const SizedBox(height: 14),
        _screenshotPicker(),
        const SizedBox(height: 14),
        TextField(
          controller: _remarks,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'What happened? (optional)',
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _busy ? null : _submitManual,
          icon: const Icon(Icons.send_outlined),
          label: const Text('Send to office'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _busy
              ? null
              : () => setState(() => _problemOrderId = null),
          child: const Text('Back to payment'),
        ),
      ],
    );
  }

  Widget _schemeSummary(m.MyScheme s) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.schemeName,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            s.accountNo,
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${s.paidInstallments} of ${s.totalInstallments} paid',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Text(
                'Due ${Fmt.moneyShort(s.installmentAmount)}',
                style: const TextStyle(
                  color: AppColors.goldLight,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _methodTile({
    required _PayMethod method,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = _method == method;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => setState(() => _method = method),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.gold : const Color(0x1A000000),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: AppColors.goldDark),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: Colors.black54,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? AppColors.gold : Colors.black26,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _manualPanel(m.PaymentMethods methods) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_method == _PayMethod.upi) _upiDetails(methods),
        if (_method == _PayMethod.bank) _bankDetails(methods),

        const SizedBox(height: 20),
        const Text(
          'Confirm your payment',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        const SizedBox(height: 4),
        const Text(
          'Upload the GPay / UPI screenshot and the reference number so the '
          'office can match it against your account.',
          style: TextStyle(fontSize: 12.5, color: Colors.black54, height: 1.4),
        ),
        const SizedBox(height: 14),

        TextField(
          controller: _txnRef,
          decoration: const InputDecoration(
            labelText: 'Transaction / UTR reference',
            prefixIcon: Icon(Icons.tag),
            hintText: 'e.g. 412345678901',
          ),
        ),
        const SizedBox(height: 14),

        _screenshotPicker(),
        const SizedBox(height: 14),

        TextField(
          controller: _remarks,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Remarks (optional)',
            alignLabelWithHint: true,
          ),
        ),

        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: _busy ? null : _submitManual,
          icon: const Icon(Icons.upload_outlined),
          label: const Text('Submit for approval'),
        ),
      ],
    );
  }

  Widget _upiDetails(m.PaymentMethods methods) {
    final upi = methods.upiId;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x14000000)),
      ),
      child: Column(
        children: [
          if (methods.qrImage != null) ...[
            RemoteImage(
              url: methods.qrImage,
              height: 180,
              width: 180,
              fit: BoxFit.contain,
              fallbackIcon: Icons.qr_code_2,
            ),
            const SizedBox(height: 12),
          ],
          if (upi != null && upi.isNotEmpty) ...[
            const Text(
              'Pay to this UPI ID',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SelectableText(
                  upi,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                IconButton(
                  tooltip: 'Copy',
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: upi));
                    if (!mounted) return;
                    showSnack(context, 'UPI ID copied');
                  },
                  icon: const Icon(Icons.copy, size: 18),
                ),
              ],
            ),
            if (methods.upiName != null)
              Text(
                methods.upiName!,
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            const SizedBox(height: 12),
            if (!kIsWeb)
              OutlinedButton.icon(
                onPressed: _openUpiApp,
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Open GPay / UPI app'),
              ),
          ] else
            const Text(
              'No UPI ID configured. Please contact the branch.',
              style: TextStyle(color: Colors.black54),
            ),
        ],
      ),
    );
  }

  Widget _bankDetails(m.PaymentMethods methods) {
    if (methods.banks.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x14000000)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (methods.banks.length > 1) ...[
            DropdownButtonFormField<m.BankAccount>(
              initialValue: _bank,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Bank account'),
              items: [
                for (final b in methods.banks)
                  DropdownMenuItem(value: b, child: Text(b.bankName)),
              ],
              onChanged: (v) => setState(() => _bank = v),
            ),
            const SizedBox(height: 12),
          ],
          if (_bank != null) ...[
            DetailRow('Bank', _bank!.bankName),
            if (_bank!.beneficiaryName != null)
              DetailRow('Account name', _bank!.beneficiaryName!),
            if (_bank!.accountNo != null)
              DetailRow('Account number', _bank!.accountNo!, bold: true),
            if (_bank!.ifsc != null) DetailRow('IFSC', _bank!.ifsc!),
            if (_bank!.branch != null) DetailRow('Branch', _bank!.branch!),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () async {
                  final text =
                      '${_bank!.bankName}\n'
                      '${_bank!.beneficiaryName ?? ''}\n'
                      'A/C ${_bank!.accountNo ?? ''}\n'
                      'IFSC ${_bank!.ifsc ?? ''}';
                  await Clipboard.setData(ClipboardData(text: text));
                  if (!mounted) return;
                  showSnack(context, 'Bank details copied');
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy details'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _screenshotPicker() {
    if (_screenshot != null) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.4)),
        ),
        child: Row(
          children: [
            const Icon(Icons.check_circle, color: AppColors.success),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Screenshot attached',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    _screenshot!.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => setState(() => _screenshot = null),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => _pickScreenshot(ImageSource.gallery),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.image_outlined, size: 18),
            label: const Text('Screenshot'),
          ),
        ),
        if (!kIsWeb) ...[
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _pickScreenshot(ImageSource.camera),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.camera_alt_outlined, size: 18),
              label: const Text('Camera'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _note(String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 17, color: AppColors.warning),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 12, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
