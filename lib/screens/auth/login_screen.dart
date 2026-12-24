import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/prefs.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import 'forgot_password_screen.dart';
import 'otp_screen.dart';
import 'register_screen.dart';

/// One login screen for everybody.
///
/// There is no separate "Agent Login" button. An agent code like AGT00001
/// goes straight to agent login. Anything else (a mobile number, an account
/// number) is tried as a customer first and, if no customer matches, as an
/// agent, so agents can also sign in with their mobile number.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifier = TextEditingController();
  final _password = TextEditingController();

  bool _obscure = true;
  bool _busy = false;
  bool _otpMode = false;
  String? _identifierError;
  List<Branch> _branches = const [];
  int? _branchId;

  @override
  void initState() {
    super.initState();
    _identifier.text = Prefs.instance.getString(Prefs.kSavedLogin) ?? '';
    _loadBranches();
  }

  Future<void> _loadBranches() async {
    try {
      final rows = await Api.public.branches();
      if (!mounted) return;
      setState(() {
        _branches = rows;
        if (rows.length == 1) _branchId = rows.first.id;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  String get _value => _identifier.text.trim();

  /// Customer passbook numbers may contain letters; agent codes use AGT prefix.
  bool get _isAgent => _value.toUpperCase().startsWith('AGT');
  bool get _isPhoneLogin => RegExp(r'^\d{10,15}$').hasMatch(_value);

  /// OTP is a customer-only option, and only offered while the server can
  /// actually send one. Password login is the default.
  bool get _showOtpToggle =>
      !_isAgent &&
      _isPhoneLogin &&
      context.read<Session>().config.has('otp_login');

  bool get _useOtp => _otpMode && _showOtpToggle;

  Future<void> _submit() async {
    setState(() => _identifierError = null);

    // In OTP mode there is no password field to validate.
    if (_useOtp) return _sendOtp();

    if (!_formKey.currentState!.validate()) return;
    if (_branches.length > 1 && _branchId == null) {
      showSnack(context, 'Select your branch to continue', error: true);
      return;
    }

    setState(() => _busy = true);

    try {
      if (_isAgent) {
        await _loginAgent();
      } else {
        try {
          final res = await Api.auth.login(
            loginId: _value,
            branchId: _branchId,
            password: _password.text,
          );
          await Prefs.instance.setString(Prefs.kSavedLogin, _value);
          if (!mounted) return;
          await context.read<Session>().signInCustomer(
            res.token,
            res.customer,
          );
        } on ApiException catch (customerError) {
          // Not a customer login. The same ID may be an agent's mobile
          // number or agent code, so try that before giving up; if it is
          // not an agent either, show the customer error.
          if (!customerError.isUnauthorized && customerError.statusCode != 404) {
            rethrow;
          }
          try {
            await _loginAgent();
          } on ApiException {
            throw customerError;
          }
        }
      }

      if (!mounted) return;
      // The root widget swaps in the right shell once the session updates.
      Navigator.of(context).popUntil((r) => r.isFirst);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _identifierError = e.fieldError('phone') ?? e.fieldError('username');
      });
      showSnack(context, e.message, error: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.toString(), error: true);
    }
  }

  /// Agents sign in with their agent code or their mobile number.
  Future<void> _loginAgent() async {
    final res = await Api.agent.login(
      username: _value,
      branchId: _branchId,
      password: _password.text,
    );
    await Prefs.instance.setString(Prefs.kSavedLogin, _value);
    if (!mounted) return;
    await context.read<Session>().signInAgent(res.token, res.agent);
  }

  Future<void> _sendOtp() async {
    if (_value.length < 10) {
      setState(() => _identifierError = 'Enter your 10 digit mobile number');
      return;
    }
    if (_branches.length > 1 && _branchId == null) {
      showSnack(context, 'Select your branch to continue', error: true);
      return;
    }

    setState(() {
      _busy = true;
      _identifierError = null;
    });

    try {
      final res = await Api.auth.requestOtp(phone: _value);
      await Prefs.instance.setString(Prefs.kSavedLogin, _value);

      if (!mounted) return;
      setState(() => _busy = false);

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OtpScreen(
            phone: _value,
            branchId: _branchId,
            purpose: OtpPurpose.login,
            resendAfter: res.resendAfter,
            debugCode: res.debugCode,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);

      if (e.statusCode == 404) {
        _offerRegistration();
        return;
      }
      showSnack(context, e.message, error: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.toString(), error: true);
    }
  }

  void _offerRegistration() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Not registered'),
        content: Text(
          '$_value is not registered yet. Would you like to create an '
          'account now?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => RegisterScreen(prefillPhone: _value),
                ),
              );
            },
            child: const Text('Register'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final config = context.watch<Session>().config;
    final agent = _isAgent;

    return Scaffold(
      appBar: AppBar(title: const Text('Login')),
      body: BusyOverlay(
        busy: _busy,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
            children: [
              // --- brand ---
              Center(
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.asset(
                        'assets/images/thooba_mark.png',
                        height: 72,
                        width: 72,
                        fit: BoxFit.cover,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      config.appName,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (config.tagline != null)
                      Text(
                        config.tagline!,
                        style: const TextStyle(
                          color: Colors.black45,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // --- identifier ---
              TextFormField(
                controller: _identifier,
                keyboardType: agent ? TextInputType.text : TextInputType.phone,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {
                  _identifierError = null;
                  // OTP does not apply to agents.
                  if (_isAgent) _otpMode = false;
                }),
                inputFormatters: [LengthLimitingTextInputFormatter(30)],
                decoration: InputDecoration(
                  labelText: 'Account / mobile / agent code',
                  hintText: '9000010000',
                  prefixIcon: Icon(
                    agent ? Icons.badge_outlined : Icons.phone_outlined,
                  ),
                  errorText: _identifierError,
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) {
                    return 'Enter your mobile number or agent code';
                  }
                  return null;
                },
              ),

              // Only asked when there is more than one shop to choose from.
              if (_branches.length > 1) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: _branchId,
                  decoration: const InputDecoration(
                    labelText: 'Branch *',
                    prefixIcon: Icon(Icons.storefront_outlined),
                  ),
                  items: _branches
                      .map(
                        (b) => DropdownMenuItem(
                          value: b.id,
                          child: Text(
                            '${b.name} (${b.code})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (id) => setState(() => _branchId = id),
                  validator: (id) => id == null ? 'Select your branch' : null,
                ),
              ],

              // Agent mode is announced, never offered as a button.
              if (agent) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.ink,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.badge_outlined,
                        size: 16,
                        color: AppColors.goldLight,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Agent login — enter the password issued by the office',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 11.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // --- customer-only OTP toggle ---
              if (_showOtpToggle) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      _modeTab(
                        'Password',
                        !_otpMode,
                        () => setState(() => _otpMode = false),
                      ),
                      _modeTab(
                        'OTP',
                        _otpMode,
                        () => setState(() => _otpMode = true),
                      ),
                    ],
                  ),
                ),
              ],

              // --- password ---
              if (!_useOtp) ...[
                const SizedBox(height: 14),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                  ),
                  validator: (v) =>
                      (v == null || v.isEmpty) ? 'Enter your password' : null,
                ),
                if (!agent)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () {
                        // Resetting needs an OTP; without one the shop
                        // resets it from the admin panel.
                        if (!config.has('otp_login')) {
                          final phone = config.companyPhone;
                          showSnack(
                            context,
                            phone == null
                                ? 'Please contact the shop to reset your password'
                                : 'Please call the shop on $phone to reset your password',
                          );
                          return;
                        }
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ForgotPasswordScreen(prefillPhone: _value),
                          ),
                        );
                      },
                      child: const Text('Forgot password?'),
                    ),
                  ),
              ],

              const SizedBox(height: 18),

              // --- the one and only login button ---
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(_useOtp ? 'Send OTP' : 'Login'),
              ),

              if (!agent) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.tips_and_updates_outlined,
                        size: 17,
                        color: AppColors.goldDark,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'First time? Your password is your mobile number.',
                          style: TextStyle(fontSize: 11.5, height: 1.35),
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'New here?',
                      style: TextStyle(color: Colors.black54, fontSize: 13),
                    ),
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RegisterScreen(prefillPhone: _value),
                        ),
                      ),
                      child: const Text(
                        'Create an account',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _modeTab(String label, bool active, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            boxShadow: active
                ? const [
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: active ? AppColors.ink : Colors.black54,
            ),
          ),
        ),
      ),
    );
  }
}
