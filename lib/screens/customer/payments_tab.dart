import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';
import 'payment_screen.dart';
import 'scheme_detail_screen.dart' show PaymentTile;

/// Full payment history with a pending / approved filter.
class PaymentsTab extends StatefulWidget {
  const PaymentsTab({super.key, this.refreshTick = 0});

  /// Bumped by the shell each time this tab is opened, so it shows fresh data
  /// (a payment made from Home or a scheme page would not show up otherwise).
  final int refreshTick;

  @override
  State<PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<PaymentsTab> {
  List<m.Payment> _payments = const [];
  bool _loading = true;
  String? _error;
  String _filter = 'ALL';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant PaymentsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshTick != oldWidget.refreshTick) _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final rows = await Api.customer.payments();
      if (!mounted) return;
      setState(() {
        _payments = rows;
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

  List<m.Payment> get _visible => _filter == 'ALL'
      ? _payments
      : _payments.where((p) => p.status.toUpperCase() == _filter).toList();

  double get _approvedTotal => _payments
      .where((p) => p.isApproved)
      .fold<double>(0, (sum, p) => sum + p.total);

  double get _pendingTotal => _payments
      .where((p) => p.isPending)
      .fold<double>(0, (sum, p) => sum + p.total);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Payments')),
      floatingActionButton: FloatingActionButton.extended(
        // Several tabs stay alive at once; a shared hero tag breaks page transitions.
        heroTag: null,
        onPressed: () async {
          final paid = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => const PaymentScreen()),
          );
          if (paid == true) _load();
        },
        backgroundColor: AppColors.gold,
        foregroundColor: AppColors.ink,
        icon: const Icon(Icons.add),
        label: const Text('Pay'),
      ),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    if (_payments.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No payments yet',
        message:
            'Once you pay an installment it will show up here with its '
            'approval status.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: Column(
        children: [
          _summaryBar(),
          _filterBar(),
          Expanded(
            child: _visible.isEmpty
                ? EmptyState(
                    icon: Icons.filter_alt_off_outlined,
                    title: 'Nothing here',
                    message: 'No ${_filter.toLowerCase()} payments.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                    itemCount: _visible.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => PaymentTile(payment: _visible[i]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _summaryBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Approved',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
                const SizedBox(height: 2),
                Text(
                  Fmt.money(_approvedTotal),
                  style: const TextStyle(
                    color: AppColors.goldLight,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          Container(height: 34, width: 1, color: Colors.white12),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Awaiting approval',
                  style: TextStyle(color: Colors.white54, fontSize: 11),
                ),
                const SizedBox(height: 2),
                Text(
                  Fmt.money(_pendingTotal),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterBar() {
    const filters = ['ALL', 'PENDING', 'APPROVED', 'REJECTED'];

    return SizedBox(
      height: 50,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        children: [
          for (final f in filters)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(
                  f == 'ALL' ? 'All' : f[0] + f.substring(1).toLowerCase(),
                ),
                selected: _filter == f,
                onSelected: (_) => setState(() => _filter = f),
                selectedColor: AppColors.gold.withValues(alpha: 0.25),
              ),
            ),
        ],
      ),
    );
  }
}
