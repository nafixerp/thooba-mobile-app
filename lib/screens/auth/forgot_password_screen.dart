import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api_client.dart';
import '../../services/api_service.dart';
import '../../widgets/common.dart';
import 'otp_screen.dart';

/// OTP-verified password reset for customers who forgot theirs.
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, this.prefillPhone});

  final String? prefillPhone;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _busy = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _phone.text = widget.prefillPhone ?? '';
  }

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    if (!_formKey.currentState!.validate()) return;

    final phone = _phone.text.trim();
    setState(() => _busy = true);

    String? code;
    try {
      final res = await Api.auth.requestOtp(phone: phone, purpose: 'RESET');

      if (!mounted) return;
      setState(() => _busy = false);

      code = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => OtpScreen(
            phone: phone,
            purpose: OtpPurpose.reset,
            resendAfter: res.resendAfter,
            debugCode: res.debugCode,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.message, error: true);
      return;
    }

    if (code == null || !mounted) return;

    setState(() => _busy = true);

    try {
      await Api.auth.resetPassword(
        phone: phone,
        otp: code,
        password: _password.text,
      );

      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, 'Password reset. Please login with the new one.');
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: BusyOverlay(
        busy: _busy,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              const Text(
                'Forgot your password?',
                style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              const Text(
                'Enter your registered mobile number and a new password. '
                'We will confirm it with an OTP.',
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 24),

              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(15),
                ],
                decoration: const InputDecoration(
                  labelText: 'Registered mobile number',
                  prefixIcon: Icon(Icons.phone_outlined),
                  prefixText: '+91  ',
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return 'Enter your mobile number';
                  if (s.length < 10) return 'Enter all 10 digits';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _password,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: 'New password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure ? Icons.visibility_off : Icons.visibility,
                    ),
                  ),
                ),
                validator: (v) =>
                    (v ?? '').length < 6 ? 'Use at least 6 characters' : null,
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _confirm,
                obscureText: _obscure,
                decoration: const InputDecoration(
                  labelText: 'Confirm new password',
                  prefixIcon: Icon(Icons.lock_reset_outlined),
                ),
                validator: (v) =>
                    v != _password.text ? 'Passwords do not match' : null,
              ),

              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _busy ? null : _reset,
                icon: const Icon(Icons.sms_outlined),
                label: const Text('Send OTP & Reset'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
