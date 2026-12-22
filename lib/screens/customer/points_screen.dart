import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';

/// Reward points balance, history, redeem, and the referral code to share.
class PointsScreen extends StatefulWidget {
  const PointsScreen({super.key});

  @override
  State<PointsScreen> createState() => _PointsScreenState();
}

class _PointsScreenState extends State<PointsScreen> {
  m.WalletSummary? _wallet;
  List<m.PointTxn> _txns = const [];

  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final results = await Future.wait([
        Api.customer.wallet(),
        Api.customer.points(),
      ]);

      if (!mounted) return;
      setState(() {
        _wallet = results[0] as m.WalletSummary;
        _txns = results[1] as List<m.PointTxn>;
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

  Future<void> _redeem() async {
    final balance = _wallet?.pointsBalance ?? 0;

    if (balance <= 0) {
      showSnack(context, 'You have no points to redeem yet', error: true);
      return;
    }

    final controller = TextEditingController(text: balance.toStringAsFixed(0));

    final points = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Redeem points'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'You have ${balance.toStringAsFixed(0)} points.',
              style: const TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Points to redeem'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final v = double.tryParse(controller.text.trim()) ?? 0;
              Navigator.pop(ctx, v);
            },
            child: const Text('Redeem'),
          ),
        ],
      ),
    );

    if (points == null || points <= 0 || !mounted) return;

    setState(() => _busy = true);

    try {
      await Api.customer.redeemPoints(points);
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, 'Redeem request submitted');
      _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showSnack(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = context.watch<Session>().customer;

    return Scaffold(
      appBar: AppBar(title: const Text('Reward Points')),
      body: BusyOverlay(busy: _busy, child: _body(customer)),
    );
  }

  Widget _body(m.Customer? customer) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    final w = _wallet!;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.goldDark, AppColors.gold],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                const Text(
                  'Available points',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 4),
                Text(
                  w.pointsBalance.toStringAsFixed(0),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _headline('Earned', w.pointsTotal),
                    _headline('Redeemed', w.pointsRedeemed),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          FilledButton.icon(
            onPressed: w.pointsBalance > 0 ? _redeem : null,
            icon: const Icon(Icons.redeem),
            label: const Text('Redeem points'),
          ),

          if (customer?.referralCode != null) ...[
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Refer a friend',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Share your code. You earn points when they join.',
                      style: TextStyle(fontSize: 12.5, color: Colors.black54),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.gold.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppColors.gold.withValues(alpha: 0.4),
                              ),
                            ),
                            child: SelectableText(
                              customer!.referralCode!,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        IconButton.filledTonal(
                          onPressed: () async {
                            await Clipboard.setData(
                              ClipboardData(text: customer.referralCode!),
                            );
                            if (!mounted) return;
                            showSnack(context, 'Referral code copied');
                          },
                          icon: const Icon(Icons.copy),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 20),
          const SectionHeader('History'),

          if (_txns.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  'No point activity yet',
                  style: TextStyle(color: Colors.black45),
                ),
              ),
            ),

          for (final t in _txns)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      (t.type == 'EARN' ? AppColors.success : AppColors.warning)
                          .withValues(alpha: 0.15),
                  child: Icon(
                    t.type == 'EARN' ? Icons.add : Icons.redeem,
                    size: 18,
                    color: t.type == 'EARN'
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                ),
                title: Text(
                  t.note ?? t.source ?? t.type,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(Fmt.date(t.date)),
                trailing: Text(
                  '${t.type == 'EARN' ? '+' : '-'}${t.points.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: t.type == 'EARN'
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _headline(String label, double value) {
    return Column(
      children: [
        Text(
          value.toStringAsFixed(0),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    );
  }
}
