import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';
import '../customer/scheme_detail_screen.dart' show PaymentTile;
import 'agent_collect_screen.dart';

/// One customer as the agent sees them: their schemes, their payments, and
/// the actions to collect or enrol them in another scheme.
class AgentCustomerDetailScreen extends StatefulWidget {
  const AgentCustomerDetailScreen({super.key, required this.customerId});

  final int customerId;

  @override
  State<AgentCustomerDetailScreen> createState() =>
      _AgentCustomerDetailScreenState();
}

class _AgentCustomerDetailScreenState extends State<AgentCustomerDetailScreen> {
  m.AgentCustomer? _customer;
  List<m.MyScheme> _schemes = const [];
  List<m.Payment> _payments = const [];

  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final d = await Api.agent.customerDetail(widget.customerId);
      if (!mounted) return;
      setState(() {
        _customer = d.customer;
        _schemes = d.schemes;
        _payments = d.payments;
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

  Future<void> _collect({m.MyScheme? scheme}) async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AgentCollectScreen(
          customerId: widget.customerId,
          customerName: _customer?.name,
          customerSchemeId: scheme?.id,
          amount: scheme?.installmentAmount,
        ),
      ),
    );

    if (done == true) {
      _changed = true;
      _load();
    }
  }

  /// Enrol this customer in another scheme, on the agent's behalf.
  Future<void> _joinScheme() async {
    setState(() => _busy = true);

    List<m.Scheme> catalogue;
    try {
      catalogue = await Api.public.schemes();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, 'Could not load schemes: $e', error: true);
      return;
    }

    if (!mounted) return;
    setState(() => _busy = false);

    if (catalogue.isEmpty) {
      showSnack(context, 'No schemes are available', error: true);
      return;
    }

    final picked = await showModalBottomSheet<(m.Scheme, double)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PickSchemeSheet(schemes: catalogue),
    );

    if (picked == null || !mounted) return;

    setState(() => _busy = true);

    try {
      final accountNo = await Api.agent.joinScheme(
        customerId: widget.customerId,
        schemeId: picked.$1.id,
        installmentAmount: picked.$2,
      );

      if (!mounted) return;
      setState(() {
        _busy = false;
        _changed = true;
      });

      showSnack(context, 'Scheme created — account $accountNo');
      _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_customer?.name ?? 'Customer'),
          actions: [
            if (_customer != null)
              IconButton(
                tooltip: 'Call',
                onPressed: () =>
                    launchUrl(Uri.parse('tel:${_customer!.phone}')),
                icon: const Icon(Icons.call),
              ),
          ],
        ),
        floatingActionButton: _customer == null
            ? null
            : FloatingActionButton.extended(
                // Several tabs stay alive at once; a shared hero tag breaks page transitions.
                heroTag: null,
                onPressed: () => _collect(),
                backgroundColor: AppColors.gold,
                foregroundColor: AppColors.ink,
                icon: const Icon(Icons.payments_outlined),
                label: const Text('Collect'),
              ),
        body: BusyOverlay(busy: _busy, child: _body()),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    final c = _customer!;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _header(c),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _joinScheme,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                  ),
                  icon: const Icon(Icons.add_circle_outline, size: 18),
                  label: const Text('New scheme'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),
          const SectionHeader('Schemes'),

          if (_schemes.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No schemes yet',
                  style: TextStyle(color: Colors.black45),
                ),
              ),
            ),

          for (final s in _schemes)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.schemeName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                s.accountNo,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.black45,
                                ),
                              ),
                            ],
                          ),
                        ),
                        StatusChip(s.status, dense: true),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: s.progressFraction,
                        minHeight: 7,
                        backgroundColor: const Color(0x14000000),
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.gold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Text(
                          '${s.paidInstallments}/${s.totalInstallments} paid  •  '
                          '${Fmt.moneyShort(s.totalPaid)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.black54,
                          ),
                        ),
                        const Spacer(),
                        if (s.isActive)
                          TextButton(
                            onPressed: () => _collect(scheme: s),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: const Size(0, 30),
                            ),
                            child: Text(
                              'Collect ${Fmt.moneyShort(s.installmentAmount)}',
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          const SizedBox(height: 12),
          const SectionHeader('Recent payments'),

          if (_payments.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No payments yet',
                  style: TextStyle(color: Colors.black45),
                ),
              ),
            ),

          for (final p in _payments)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: PaymentTile(payment: p),
            ),
        ],
      ),
    );
  }

  Widget _header(m.AgentCustomer c) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.ink, Color(0xFF2E2716)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.gold.withValues(alpha: 0.2),
                backgroundImage: c.photo != null
                    ? NetworkImage(c.photo!)
                    : null,
                child: c.photo == null
                    ? Text(
                        c.name.isNotEmpty ? c.name[0].toUpperCase() : '?',
                        style: const TextStyle(
                          color: AppColors.goldLight,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${c.regNo}  •  +91 ${c.phone}',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _stat('Total paid', Fmt.moneyShort(c.walletAmount)),
              _stat('Gold', Fmt.gram(c.totalGram)),
              // The detail endpoint sends the schemes, not a count.
              _stat(
                'Schemes',
                '${_schemes.isNotEmpty ? _schemes.where((s) => s.isActive).length : c.activeSchemes}',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              color: AppColors.goldLight,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ],
      ),
    );
  }
}

/// Pick a scheme and installment amount when enrolling a customer.
class _PickSchemeSheet extends StatefulWidget {
  const _PickSchemeSheet({required this.schemes});

  final List<m.Scheme> schemes;

  @override
  State<_PickSchemeSheet> createState() => _PickSchemeSheetState();
}

class _PickSchemeSheetState extends State<_PickSchemeSheet> {
  late m.Scheme _scheme;
  late final TextEditingController _amount;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scheme = widget.schemes.first;
    _amount = TextEditingController(
      text: (_scheme.amount > 0 ? _scheme.amount : _scheme.minAmount)
          .toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _confirm() {
    final value = double.tryParse(_amount.text.trim()) ?? 0;

    if (value <= 0) {
      setState(() => _error = 'Enter an amount');
      return;
    }

    if (_scheme.flexibleAmount) {
      if (_scheme.minAmount > 0 && value < _scheme.minAmount) {
        setState(
          () => _error = 'Minimum is ${Fmt.moneyShort(_scheme.minAmount)}',
        );
        return;
      }
      if (_scheme.maxAmount > 0 && value > _scheme.maxAmount) {
        setState(
          () => _error = 'Maximum is ${Fmt.moneyShort(_scheme.maxAmount)}',
        );
        return;
      }
    }

    Navigator.pop(context, (_scheme, value));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFF6F3EC),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Enrol in a scheme',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 18),

            DropdownButtonFormField<m.Scheme>(
              initialValue: _scheme,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Scheme'),
              items: [
                for (final s in widget.schemes)
                  DropdownMenuItem(
                    value: s,
                    child: Text(s.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (s) => setState(() {
                if (s == null) return;
                _scheme = s;
                _error = null;
                _amount.text = (s.amount > 0 ? s.amount : s.minAmount)
                    .toStringAsFixed(0);
              }),
            ),
            const SizedBox(height: 14),

            TextField(
              controller: _amount,
              enabled: _scheme.flexibleAmount,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() => _error = null),
              decoration: InputDecoration(
                labelText: 'Installment amount',
                prefixText: '₹ ',
                errorText: _error,
                helperText:
                    '${_scheme.totalInstallments} × '
                    '${_scheme.paymentInterval.toLowerCase()}',
              ),
            ),

            const SizedBox(height: 22),
            FilledButton(
              onPressed: _confirm,
              child: const Text('Create scheme'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
