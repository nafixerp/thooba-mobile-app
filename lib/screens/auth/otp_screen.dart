import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../services/api_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';

enum OtpPurpose { login, register, reset }

/// OTP entry. For LOGIN it finishes the sign-in itself; for REGISTER and RESET
/// it hands the verified code back to the caller through Navigator.pop.
class OtpScreen extends StatefulWidget {
  const OtpScreen({
    super.key,
    required this.phone,
    required this.purpose,
    this.branchId,
    this.resendAfter = 60,
    this.debugCode,
  });

  final String phone;
  final OtpPurpose purpose;
  final int? branchId;
  final int resendAfter;

  /// Present only while the backend runs with OTP_EXPOSE on, so testers can
  /// sign in without a real SIM. Never populated in production.
  final String? debugCode;

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final _otp = TextEditingController();
  final _focus = FocusNode();

  Timer? _timer;
  int _secondsLeft = 0;
  bool _busy = false;

  String get _purposeName => switch (widget.purpose) {
    OtpPurpose.login => 'LOGIN',
    OtpPurpose.register => 'REGISTER',
    OtpPurpose.reset => 'RESET',
  };

  @override
  void initState() {
    super.initState();
    _startCountdown(widget.resendAfter);

    // Prefill in debug so testing does not need an SMS provider.
    if (widget.debugCode != null) _otp.text = widget.debugCode!;

    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _otp.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _secondsLeft = seconds);

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _secondsLeft--);
      if (_secondsLeft <= 0) t.cancel();
    });
  }

  Future<void> _resend() async {
    setState(() => _busy = true);

    try {
      final res = await Api.auth.requestOtp(
        phone: widget.phone,
        purpose: _purposeName,
      );

      if (!mounted) return;
      setState(() {
        _busy = false;
        if (res.debugCode != null) _otp.text = res.debugCode!;
      });

      _startCountdown(res.resendAfter);
      showSnack(context, 'A new OTP has been sent');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.message, error: true);
    }
  }

  Future<void> _submit() async {
    final code = _otp.text.trim();

    if (code.length < 4) {
      showSnack(context, 'Enter the OTP you received', error: true);
      return;
    }

    // Register and reset only need the code carried back to the caller;
    // the server verifies it as part of that final request.
    if (widget.purpose != OtpPurpose.login) {
      Navigator.pop(context, code);
      return;
    }

    setState(() => _busy = true);

    try {
      final res = await Api.auth.verifyOtp(
        phone: widget.phone,
        otp: code,
        branchId: widget.branchId,
      );

      if (!mounted) return;
      await context.read<Session>().signInCustomer(res.token, res.customer);

      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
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

  @override
  Widget build(BuildContext context) {
    final masked = widget.phone.length >= 10
        ? '${widget.phone.substring(0, 2)}xxxxx${widget.phone.substring(widget.phone.length - 3)}'
        : widget.phone;

    return Scaffold(
      appBar: AppBar(title: const Text('Verify OTP')),
      body: BusyOverlay(
        busy: _busy,
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 12),
            Center(
              child: Container(
                height: 72,
                width: 72,
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.sms_outlined,
                  size: 34,
                  color: AppColors.goldDark,
                ),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Enter the OTP',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            Text(
              'Sent to +91 $masked',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 28),

            TextField(
              controller: _otp,
              focusNode: _focus,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 8,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: 12,
              ),
              decoration: const InputDecoration(
                counterText: '',
                hintText: '------',
                hintStyle: TextStyle(letterSpacing: 12, color: Colors.black26),
              ),
              onSubmitted: (_) => _submit(),
            ),

            if (widget.debugCode != null) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Test mode: the server returned ${widget.debugCode}. '
                  'Turn OTP_EXPOSE off in .env before going live.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, height: 1.4),
                ),
              ),
            ],

            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(
                widget.purpose == OtpPurpose.login
                    ? 'Verify & Login'
                    : 'Verify',
              ),
            ),
            const SizedBox(height: 12),

            Center(
              child: _secondsLeft > 0
                  ? Text(
                      'Resend OTP in ${_secondsLeft}s',
                      style: const TextStyle(color: Colors.black45),
                    )
                  : TextButton.icon(
                      onPressed: _busy ? null : _resend,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Resend OTP'),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
