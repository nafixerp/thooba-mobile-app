import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';
import 'agent_customer_detail_screen.dart';

/// The agent's customer book, with search.
class AgentCustomersTab extends StatefulWidget {
  const AgentCustomersTab({super.key});

  @override
  State<AgentCustomersTab> createState() => _AgentCustomersTabState();
}

class _AgentCustomersTabState extends State<AgentCustomersTab> {
  final _search = TextEditingController();
  Timer? _debounce;

  List<m.AgentCustomer> _customers = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final rows = await Api.agent.customers(search: _search.text.trim());
      if (!mounted) return;
      setState(() {
        _customers = rows;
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

  /// Wait for a pause in typing before hitting the server.
  void _onSearchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _load);
  }

  Future<void> _addCustomer() async {
    final added = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AgentAddCustomerScreen()),
    );
    if (added == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Customers'),
        actions: [
          IconButton(
            onPressed: _addCustomer,
            tooltip: 'Register a customer',
            icon: const Icon(Icons.person_add_alt),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search by name, number or reg no',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _search.clear();
                          _load();
                        },
                        icon: const Icon(Icons.clear),
                      ),
              ),
            ),
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    if (_customers.isEmpty) {
      return EmptyState(
        icon: Icons.groups_outlined,
        title: _search.text.isEmpty ? 'No customers yet' : 'No matches',
        message: _search.text.isEmpty
            ? 'Register your first customer to start collecting.'
            : 'Try a different name or number.',
        actionLabel: _search.text.isEmpty ? 'Register customer' : null,
        onAction: _search.text.isEmpty ? _addCustomer : null,
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: _customers.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final c = _customers[i];

          return Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              leading: CircleAvatar(
                backgroundColor: AppColors.gold.withValues(alpha: 0.18),
                backgroundImage: c.photo != null
                    ? NetworkImage(c.photo!)
                    : null,
                child: c.photo == null
                    ? Text(
                        c.name.isNotEmpty ? c.name[0].toUpperCase() : '?',
                        style: const TextStyle(
                          color: AppColors.goldDark,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                    : null,
              ),
              title: Text(
                c.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${c.regNo}  •  ${c.phone}\n'
                '${c.activeSchemes} scheme(s)  •  ${Fmt.moneyShort(c.walletAmount)} paid',
                style: const TextStyle(fontSize: 12, height: 1.5),
              ),
              isThreeLine: true,
              trailing: const Icon(Icons.chevron_right, color: Colors.black26),
              onTap: () async {
                final changed = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AgentCustomerDetailScreen(customerId: c.id),
                  ),
                );
                if (changed == true) _load();
              },
            ),
          );
        },
      ),
    );
  }
}

/// Register a walk-in customer under this agent.
class AgentAddCustomerScreen extends StatefulWidget {
  const AgentAddCustomerScreen({super.key});

  @override
  State<AgentAddCustomerScreen> createState() => _AgentAddCustomerScreenState();
}

class _AgentAddCustomerScreenState extends State<AgentAddCustomerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _address = TextEditingController();
  final _pincode = TextEditingController();

  /// For the automatic birthday / anniversary wishes.
  DateTime? _dob;
  DateTime? _anniversary;

  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _address.dispose();
    _pincode.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _busy = true);

    try {
      final customer = await Api.agent.addCustomer(
        name: _name.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        address: _address.text.trim(),
        pincode: _pincode.text.trim(),
        dob: _dob,
        anniversaryDate: _anniversary,
      );

      if (!mounted) return;
      setState(() => _busy = false);

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(
            Icons.check_circle,
            color: AppColors.success,
            size: 44,
          ),
          title: const Text('Customer registered'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${customer.name}\n${customer.regNo}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Text(
                'They can log in to the app with mobile number '
                '${customer.phone} — their password is the same number, and '
                'the app will ask them to change it.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12.5, height: 1.45),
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

  Future<void> _pickDate({required bool anniversary}) async {
    final now = DateTime.now();
    final current = anniversary ? _anniversary : _dob;
    final picked = await showDatePicker(
      context: context,
      initialDate:
          current ?? DateTime(now.year - (anniversary ? 10 : 30), now.month),
      firstDate: DateTime(1920),
      lastDate: anniversary ? now : now.subtract(const Duration(days: 1)),
      helpText: anniversary ? 'Wedding anniversary' : 'Date of birth',
    );
    if (picked == null || !mounted) return;
    setState(() => anniversary ? _anniversary = picked : _dob = picked);
  }

  Widget _dateField({
    required String label,
    required IconData icon,
    required DateTime? value,
    required bool anniversary,
  }) {
    return InkWell(
      onTap: () => _pickDate(anniversary: anniversary),
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          suffixIcon: value == null
              ? const Icon(Icons.calendar_today_outlined, size: 18)
              : IconButton(
                  tooltip: 'Clear',
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => setState(
                    () => anniversary ? _anniversary = null : _dob = null,
                  ),
                ),
        ),
        child: Text(
          value == null ? 'Not set' : Fmt.date(value.toIso8601String()),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Register Customer')),
      body: BusyOverlay(
        busy: _busy,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full name *',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) =>
                    (v ?? '').trim().length < 3 ? 'Enter the full name' : null,
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(15),
                ],
                decoration: const InputDecoration(
                  labelText: 'Mobile number *',
                  prefixIcon: Icon(Icons.phone_outlined),
                  prefixText: '+91  ',
                  helperText: 'This becomes their login and default password',
                ),
                validator: (v) {
                  final s = (v ?? '').trim();
                  if (s.length < 10) return 'Enter all 10 digits';
                  return null;
                },
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                  prefixIcon: Icon(Icons.mail_outline),
                ),
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _address,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Address (optional)',
                  alignLabelWithHint: true,
                  prefixIcon: Icon(Icons.home_outlined),
                ),
              ),
              const SizedBox(height: 14),

              TextFormField(
                controller: _pincode,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: const InputDecoration(
                  labelText: 'Pincode (optional)',
                  prefixIcon: Icon(Icons.pin_drop_outlined),
                ),
              ),
              const SizedBox(height: 14),

              _dateField(
                label: 'Date of birth (optional)',
                icon: Icons.cake_outlined,
                value: _dob,
                anniversary: false,
              ),
              const SizedBox(height: 14),
              _dateField(
                label: 'Wedding anniversary (optional)',
                icon: Icons.favorite_border,
                value: _anniversary,
                anniversary: true,
              ),
              const Padding(
                padding: EdgeInsets.only(top: 6, left: 4),
                child: Text(
                  'Used to send them birthday and anniversary wishes.',
                  style: TextStyle(fontSize: 11.5, color: Colors.black54),
                ),
              ),

              const SizedBox(height: 24),
              FilledButton.icon(
                onPressed: _busy ? null : _save,
                icon: const Icon(Icons.check),
                label: const Text('Register Customer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
