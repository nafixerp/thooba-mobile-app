import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';
import '../customer/scheme_detail_screen.dart' show PaymentTile;

/// The agent's full collection history, filterable by approval status.
class AgentCollectionsScreen extends StatefulWidget {
  const AgentCollectionsScreen({super.key});

  @override
  State<AgentCollectionsScreen> createState() => _AgentCollectionsScreenState();
}

class _AgentCollectionsScreenState extends State<AgentCollectionsScreen> {
  List<m.Payment> _rows = const [];
  bool _loading = true;
  String? _error;
  String _filter = 'ALL';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final rows = await Api.agent.collections();
      if (!mounted) return;
      setState(() {
        _rows = rows;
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
      ? _rows
      : _rows.where((p) => p.status.toUpperCase() == _filter).toList();

  double get _total => _visible.fold<double>(0, (sum, p) => sum + p.total);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Collections')),
      body: _body(),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    if (_rows.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No collections yet',
        message: 'Payments you collect in the field will be listed here.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _filter == 'ALL' ? 'Total collected' : 'Total $_filter',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Fmt.money(_total),
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${_visible.length} receipt(s)',
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ],
            ),
          ),

          SizedBox(
            height: 50,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              children: [
                for (final f in const [
                  'ALL',
                  'PENDING',
                  'APPROVED',
                  'REJECTED',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(
                        f == 'ALL'
                            ? 'All'
                            : f[0] + f.substring(1).toLowerCase(),
                      ),
                      selected: _filter == f,
                      onSelected: (_) => setState(() => _filter = f),
                      selectedColor: AppColors.gold.withValues(alpha: 0.25),
                    ),
                  ),
              ],
            ),
          ),

          Expanded(
            child: _visible.isEmpty
                ? EmptyState(
                    icon: Icons.filter_alt_off_outlined,
                    title: 'Nothing here',
                    message: 'No ${_filter.toLowerCase()} collections.',
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                    itemCount: _visible.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (_, i) =>
                        PaymentTile(payment: _visible[i], showCustomer: true),
                  ),
          ),
        ],
      ),
    );
  }
}
