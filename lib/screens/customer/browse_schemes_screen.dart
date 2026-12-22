import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';

/// The scheme catalogue, and the "create my scheme" flow: pick a scheme,
/// choose the installment amount, confirm.
class BrowseSchemesScreen extends StatefulWidget {
  const BrowseSchemesScreen({super.key});

  @override
  State<BrowseSchemesScreen> createState() => _BrowseSchemesScreenState();
}

class _BrowseSchemesScreenState extends State<BrowseSchemesScreen> {
  List<m.Scheme> _schemes = const [];
  bool _loading = true;
  bool _joining = false;
  String? _error;
  bool _joinedAny = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final rows = await Api.public.schemes();
      if (!mounted) return;
      setState(() {
        _schemes = rows;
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

  Future<void> _join(m.Scheme scheme) async {
    final amount = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _JoinSheet(scheme: scheme),
    );

    if (amount == null || !mounted) return;

    setState(() => _joining = true);

    try {
      final accountNo = await Api.customer.joinScheme(
        schemeId: scheme.id,
        installmentAmount: amount,
      );

      if (!mounted) return;
      setState(() {
        _joining = false;
        _joinedAny = true;
      });

      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(
            Icons.check_circle,
            color: AppColors.success,
            size: 48,
          ),
          title: const Text('Scheme created'),
          content: Text(
            'Your account number is $accountNo.\n\n'
            'You can now pay installments from the Payments tab.',
            textAlign: TextAlign.center,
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
      setState(() => _joining = false);
      showSnack(context, e.message, error: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _joining = false);
      showSnack(context, e.toString(), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, _joinedAny);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Join a Scheme')),
        body: BusyOverlay(busy: _joining, child: _body()),
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());

    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    if (_schemes.isEmpty) {
      return const EmptyState(
        icon: Icons.inbox_outlined,
        title: 'No schemes available',
        message: 'Please check back later or contact the branch.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _schemes.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, i) =>
            _SchemeCard(scheme: _schemes[i], onJoin: () => _join(_schemes[i])),
      ),
    );
  }
}

class _SchemeCard extends StatelessWidget {
  const _SchemeCard({required this.scheme, required this.onJoin});

  final m.Scheme scheme;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (scheme.image != null)
            RemoteImage(
              url: scheme.image,
              height: 130,
              width: double.infinity,
              radius: 16,
            ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        scheme.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.gold.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        scheme.code,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.goldDark,
                        ),
                      ),
                    ),
                  ],
                ),
                if (scheme.description != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    scheme.description!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 14),

                Row(
                  children: [
                    _fact(
                      'Installment',
                      scheme.flexibleAmount && scheme.minAmount > 0
                          ? 'from ${Fmt.moneyShort(scheme.minAmount)}'
                          : Fmt.moneyShort(scheme.amount),
                    ),
                    _fact(
                      'Duration',
                      '${scheme.totalInstallments} × '
                          '${scheme.paymentInterval.toLowerCase()}',
                    ),
                    if (scheme.maturityValue > 0)
                      _fact('Maturity', Fmt.moneyShort(scheme.maturityValue)),
                  ],
                ),

                if (scheme.bonusType != null &&
                    scheme.bonusType != 'NONE' &&
                    scheme.bonusValue > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.card_giftcard,
                          size: 15,
                          color: AppColors.success,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _bonusLabel(scheme),
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.success,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onJoin,
                  child: const Text('Join this scheme'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _bonusLabel(m.Scheme s) {
    switch (s.bonusType) {
      case 'INSTALLMENT':
        return 'We pay the last ${s.bonusValue.toStringAsFixed(0)} installment(s)';
      case 'PERCENT':
        return '${s.bonusValue.toStringAsFixed(0)}% bonus on maturity';
      case 'AMOUNT':
        return '${Fmt.moneyShort(s.bonusValue)} bonus on maturity';
      default:
        return 'Bonus on maturity';
    }
  }

  Widget _fact(String label, String value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Colors.black45),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet for choosing the installment amount before joining.
class _JoinSheet extends StatefulWidget {
  const _JoinSheet({required this.scheme});

  final m.Scheme scheme;

  @override
  State<_JoinSheet> createState() => _JoinSheetState();
}

class _JoinSheetState extends State<_JoinSheet> {
  late final TextEditingController _amount;
  String? _error;

  @override
  void initState() {
    super.initState();
    final s = widget.scheme;
    final initial = s.amount > 0 ? s.amount : s.minAmount;
    _amount = TextEditingController(text: initial.toStringAsFixed(0));
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _confirm() {
    final s = widget.scheme;
    final value = double.tryParse(_amount.text.trim()) ?? 0;

    if (value <= 0) {
      setState(() => _error = 'Enter an amount');
      return;
    }

    if (s.flexibleAmount) {
      if (s.minAmount > 0 && value < s.minAmount) {
        setState(
          () => _error =
              'Minimum for this scheme is ${Fmt.moneyShort(s.minAmount)}',
        );
        return;
      }
      if (s.maxAmount > 0 && value > s.maxAmount) {
        setState(
          () => _error =
              'Maximum for this scheme is ${Fmt.moneyShort(s.maxAmount)}',
        );
        return;
      }
    }

    Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.scheme;
    final value = double.tryParse(_amount.text.trim()) ?? 0;
    final total = value * s.totalInstallments;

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
            Center(
              child: Container(
                height: 4,
                width: 44,
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              s.name,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              s.flexibleAmount
                  ? 'Choose how much you want to save each '
                        '${_intervalWord(s.paymentInterval)}'
                  : 'This scheme has a fixed installment',
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
            const SizedBox(height: 20),

            TextField(
              controller: _amount,
              enabled: s.flexibleAmount,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() => _error = null),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              decoration: InputDecoration(
                labelText: 'Installment amount',
                prefixText: '₹ ',
                errorText: _error,
                helperText: s.flexibleAmount && s.minAmount > 0
                    ? 'Between ${Fmt.moneyShort(s.minAmount)} and '
                          '${Fmt.moneyShort(s.maxAmount)}'
                    : null,
              ),
            ),
            const SizedBox(height: 16),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  DetailRow('Installments', '${s.totalInstallments}'),
                  DetailRow('Frequency', s.paymentInterval),
                  DetailRow(
                    'You will pay in total',
                    Fmt.money(total),
                    bold: true,
                  ),
                  if (s.gstPercent > 0)
                    DetailRow(
                      'GST',
                      '${s.gstPercent.toStringAsFixed(0)}% extra per payment',
                    ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            FilledButton(
              onPressed: _confirm,
              child: const Text('Confirm & Join'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  String _intervalWord(String interval) {
    switch (interval.toUpperCase()) {
      case 'DAILY':
        return 'day';
      case 'WEEKLY':
        return 'week';
      case 'QUARTERLY':
        return 'quarter';
      case 'YEARLY':
        return 'year';
      default:
        return 'month';
    }
  }
}
