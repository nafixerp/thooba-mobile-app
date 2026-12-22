import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../services/api_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';

/// Change password for whoever is signed in.
///
/// With [forced] it is shown full-screen and cannot be dismissed: that is the
/// gate for accounts still using the phone number as their password.
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, this.forced = false});

  final bool forced;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _busy = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();

    // On the forced screen the current password is, by definition, their phone
    // number — prefill it so they only have to choose a new one.
    if (widget.forced) {
      final session = context.read<Session>();
      _current.text = session.customer?.phone ?? session.agent?.phone ?? '';
    }
  }

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final session = context.read<Session>();
    setState(() => _busy = true);

    try {
      if (session.role == AuthRole.agent) {
        final agent = await Api.agent.changePassword(
          currentPassword: _current.text,
          password: _password.text,
        );
        session.updateAgent(agent);
      } else {
        final customer = await Api.auth.changePassword(
          currentPassword: _current.text,
          password: _password.text,
        );
        session.updateCustomer(customer);
      }

      if (!mounted) return;
      showSnack(context, 'Password changed successfully');

      // On the forced screen the root widget swaps us out once the session
      // reports must_change_password is false, so there is nothing to pop.
      if (!widget.forced) Navigator.pop(context);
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
    final session = context.watch<Session>();

    return PopScope(
      // A forced change cannot be backed out of; signing out is the only way past.
      canPop: !widget.forced,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.forced ? 'Set Your Password' : 'Change Password'),
          automaticallyImplyLeading: !widget.forced,
          actions: [
            if (widget.forced)
              TextButton(
                onPressed: () => session.signOut(),
                child: const Text(
                  'Logout',
                  style: TextStyle(color: Colors.white70),
                ),
              ),
          ],
        ),
        body: BusyOverlay(
          busy: _busy,
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                if (widget.forced) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.shield_outlined,
                          color: AppColors.goldDark,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hello ${session.displayName}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Your account still uses your mobile number as '
                                'the password. Please set a private one to '
                                'continue.',
                                style: TextStyle(fontSize: 12.5, height: 1.45),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                TextFormField(
                  controller: _current,
                  obscureText: _obscure,
                  decoration: InputDecoration(
                    labelText: widget.forced
                        ? 'Current password (your mobile number)'
                        : 'Current password',
                    prefixIcon: const Icon(Icons.lock_clock_outlined),
                  ),
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Enter your current password'
                      : null,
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
                  validator: (v) {
                    final s = v ?? '';
                    if (s.length < 6) return 'Use at least 6 characters';
                    if (s == _current.text) {
                      return 'Choose something different from the current one';
                    }
                    return null;
                  },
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
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(
                    widget.forced ? 'Save & Continue' : 'Update Password',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
