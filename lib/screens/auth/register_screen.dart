import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/api_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import 'otp_screen.dart';

/// Customer self registration.
///
/// When the server has OTP on, the number is proved with an OTP first; otherwise
/// the account is created straight away with a password. Leaving
/// the password blank makes the phone number the password, and the app then
/// forces a change on first entry.
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.prefillPhone});

  final String? prefillPhone;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _referral = TextEditingController();
  final _address = TextEditingController();
  final _pincode = TextEditingController();
  DateTime? _dob;
  String? _gender;
  final _nomineeName = TextEditingController();
  final _nomineePhone = TextEditingController();
  String? _nomineeRelation;

  static const _relations = [
    'Spouse',
    'Father',
    'Mother',
    'Son',
    'Daughter',
    'Brother',
    'Sister',
    'Other',
  ];

  List<Branch> _branches = const [];
  int? _branchId;
  bool _busy = false;
  bool _obscure = true;
  bool _usePhoneAsPassword = true;
  bool _acceptedTerms = false;

  @override
  void initState() {
    super.initState();
    _phone.text = widget.prefillPhone ?? '';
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
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _password.dispose();
    _referral.dispose();
    _address.dispose();
    _pincode.dispose();
    _nomineeName.dispose();
    _nomineePhone.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    if (!_acceptedTerms) {
      showSnack(context, 'Please accept the terms to continue', error: true);
      return;
    }

    final phone = _phone.text.trim();

    // Password is the default; the number is only proven by OTP once the
    // server has an SMS provider switched on.
    if (!context.read<Session>().config.has('otp_login')) {
      return _createAccount(phone);
    }

    setState(() => _busy = true);

    // 1. Ask for an OTP on this number.
    String? code;
    try {
      final res = await Api.auth.requestOtp(phone: phone, purpose: 'REGISTER');

      if (!mounted) return;
      setState(() => _busy = false);

      code = await Navigator.push<String>(
        context,
        MaterialPageRoute(
          builder: (_) => OtpScreen(
            phone: phone,
            branchId: _branchId,
            purpose: OtpPurpose.register,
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

    // 2. Create the account with the verified code.
    return _createAccount(phone, otp: code);
  }

  /// Creates the account and signs in. With [otp] the number was verified;
  /// without it the server's password registration is used.
  Future<void> _createAccount(String phone, {String? otp}) async {
    setState(() => _busy = true);

    try {
      final res = otp != null
          ? await Api.auth.registerWithOtp(
              name: _name.text.trim(),
              phone: phone,
              otp: otp,
              email: _email.text.trim(),
              password: _usePhoneAsPassword ? null : _password.text,
              referredBy: _referral.text.trim(),
              branchId: _branchId,
            )
          : await Api.auth.register(
              name: _name.text.trim(),
              phone: phone,
              password: _usePhoneAsPassword ? phone : _password.text,
              email: _email.text.trim(),
              referredBy: _referral.text.trim(),
              branchId: _branchId,
            );

      if (!mounted) return;
      final session = context.read<Session>();
      await session.signInCustomer(res.token, res.customer);

      // The register call takes only the basics; the address and personal
      // details go through the profile update with the new account's token.
      var detailsSaved = true;
      try {
        final updated = await Api.auth.updateProfile({
          'address': _address.text.trim(),
          'pincode': _pincode.text.trim(),
          if (_dob != null) 'dob': _ymd(_dob!),
          if (_gender != null) 'gender': _gender,
          if (_nomineeName.text.trim().isNotEmpty) ...{
            'nominee_name': _nomineeName.text.trim(),
            'nominee_relation': _nomineeRelation,
            if (_nomineePhone.text.trim().isNotEmpty)
              'nominee_phone': _nomineePhone.text.trim(),
          },
        });
        session.updateCustomer(updated);
      } catch (_) {
        detailsSaved = false;
      }

      if (!mounted) return;
      showSnack(
        context,
        detailsSaved
            ? 'Welcome ${res.customer.name}! You are registered.'
            : 'Welcome ${res.customer.name}! You are registered. Your address '
                  'could not be saved; please add it in Profile.',
      );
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

  static String _ymd(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(now.year - 30, now.month, now.day),
      firstDate: DateTime(1920),
      lastDate: now.subtract(const Duration(days: 1)),
      helpText: 'Date of birth',
    );
    if (picked != null) setState(() => _dob = picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create Account')),
      body: BusyOverlay(
        busy: _busy,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              // Only asked when there is more than one shop to choose from.
              if (_branches.length > 1) ...[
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
                const SizedBox(height: 20),
              ],

              const Text(
                'Join in a minute',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 4),
              Text(
                context.watch<Session>().config.has('otp_login')
                    ? 'We will send a one time password to confirm your number.'
                    : 'Fill in your details to open your account.',
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
              const SizedBox(height: 24),

              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Full name *',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return 'Enter your name';
                  if (s.length < 3) return 'Name is too short';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(15),
                ],
                decoration: const InputDecoration(
                  labelText: 'Mobile number *',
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
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return null;
                  final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s);
                  return ok ? null : 'Enter a valid email';
                },
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _address,
                textCapitalization: TextCapitalization.words,
                keyboardType: TextInputType.streetAddress,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Address *',
                  hintText: 'House name, street, place',
                  prefixIcon: Icon(Icons.home_outlined),
                  alignLabelWithHint: true,
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.isEmpty) return 'Enter your address';
                  if (s.length < 8) return 'Please give the full address';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _pincode,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: 'Pincode *',
                  prefixIcon: Icon(Icons.pin_drop_outlined),
                ),
                validator: (v) => (v ?? '').trim().length == 6
                    ? null
                    : 'Enter the 6-digit pincode',
              ),
              const SizedBox(height: 14),

              InkWell(
                onTap: _pickDob,
                borderRadius: BorderRadius.circular(14),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date of birth (optional)',
                    prefixIcon: Icon(Icons.cake_outlined),
                    helperText: 'We send you a birthday wish',
                  ),
                  child: Text(
                    _dob == null ? 'Tap to choose' : Fmt.date(_ymd(_dob!)),
                    style: TextStyle(
                      color: _dob == null ? Colors.black45 : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              Wrap(
                spacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Text(
                    'Gender (optional)',
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                  for (final g in const [
                    ('MALE', 'Male'),
                    ('FEMALE', 'Female'),
                    ('OTHER', 'Other'),
                  ])
                    ChoiceChip(
                      label: Text(g.$2),
                      selected: _gender == g.$1,
                      onSelected: (on) =>
                          setState(() => _gender = on ? g.$1 : null),
                    ),
                ],
              ),
              const SizedBox(height: 14),

              const Text(
                'Nominee (optional)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              const SizedBox(height: 2),
              const Text(
                'The person who receives your savings if something happens to you.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nomineeName,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Nominee name',
                  prefixIcon: Icon(Icons.family_restroom_outlined),
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _nomineeRelation,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Relation',
                  prefixIcon: Icon(Icons.diversity_3_outlined),
                ),
                items: [
                  for (final r in _relations)
                    DropdownMenuItem(value: r, child: Text(r)),
                ],
                onChanged: (v) => setState(() => _nomineeRelation = v),
                validator: (v) =>
                    _nomineeName.text.trim().isNotEmpty && v == null
                    ? 'Choose how the nominee is related to you'
                    : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nomineePhone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(10),
                ],
                decoration: const InputDecoration(
                  labelText: 'Nominee mobile (optional)',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  return s.isEmpty || s.length == 10
                      ? null
                      : 'Enter all 10 digits';
                },
              ),
              const SizedBox(height: 20),

              TextFormField(
                controller: _referral,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Referral code (optional)',
                  prefixIcon: Icon(Icons.card_giftcard_outlined),
                  helperText: 'Your friend earns points when you join',
                ),
              ),
              const SizedBox(height: 18),

              SwitchListTile.adaptive(
                value: _usePhoneAsPassword,
                onChanged: (v) => setState(() => _usePhoneAsPassword = v),
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Use my mobile number as password',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'You will be asked to change it after your first login',
                  style: TextStyle(fontSize: 12),
                ),
              ),

              if (!_usePhoneAsPassword) ...[
                const SizedBox(height: 6),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: 'Choose a password *',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                  ),
                  validator: (v) {
                    if (_usePhoneAsPassword) return null;
                    if ((v ?? '').length < 6) {
                      return 'Use at least 6 characters';
                    }
                    return null;
                  },
                ),
              ],

              const SizedBox(height: 10),
              CheckboxListTile(
                value: _acceptedTerms,
                onChanged: (v) => setState(() => _acceptedTerms = v ?? false),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'I accept the terms and conditions',
                  style: TextStyle(fontSize: 13),
                ),
              ),

              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _register,
                icon: const Icon(Icons.verified_outlined),
                label: Text(
                  context.watch<Session>().config.has('otp_login')
                      ? 'Send OTP & Register'
                      : 'Register',
                ),
              ),
              const SizedBox(height: 20),

              Center(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Already registered? Login'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
