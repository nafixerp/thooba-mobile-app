import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../customer/scheme_detail_screen.dart' show PaymentTile;
import 'agent_collect_screen.dart';
import 'agent_customers_tab.dart' show AgentAddCustomerScreen;

/// The agent's home: today's collection, their book, and recent receipts.
class AgentDashboardTab extends StatefulWidget {
  const AgentDashboardTab({super.key});

  @override
  State<AgentDashboardTab> createState() => _AgentDashboardTabState();
}

class _AgentDashboardTabState extends State<AgentDashboardTab> {
  m.AgentDashboard? _data;
  List<m.Payment> _recent = const [];

  bool _loading = true;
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
        Api.agent.dashboard(),
        Api.agent.collections(),
      ]);

      if (!mounted) return;
      setState(() {
        _data = results[0] as m.AgentDashboard;
        _recent = (results[1] as List<m.Payment>).take(8).toList();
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

  @override
  Widget build(BuildContext context) {
    final agent = context.watch<Session>().agent;

    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ErrorState(message: _error!, onRetry: _load)
          : RefreshIndicator(
              onRefresh: _load,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverAppBar(
                    pinned: true,
                    expandedHeight: 150,
                    backgroundColor: AppColors.ink,
                    title: Text(
                      agent?.name ?? 'Agent',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    flexibleSpace: FlexibleSpaceBar(background: _header()),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverList.list(
                      children: [
                        _statGrid(),
                        const SizedBox(height: 20),
                        _quickActions(),
                        const SizedBox(height: 20),
                        const SectionHeader('Recent collections'),
                        if (_recent.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 28),
                            child: Center(
                              child: Text(
                                'No collections yet',
                                style: TextStyle(color: Colors.black45),
                              ),
                            ),
                          ),
                        for (final p in _recent)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: PaymentTile(payment: p, showCustomer: true),
                          ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _header() {
    final d = _data!;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.ink, Color(0xFF2E2716)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 78, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          const Text(
            "Collected today",
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                Fmt.money(d.collectionToday),
                style: const TextStyle(
                  color: AppColors.goldLight,
                  fontSize: 26,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 12),
              Text(
                'this month ${Fmt.moneyShort(d.collectionMonth)}',
                style: const TextStyle(color: Colors.white60, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${d.agentCode}  •  ${d.commissionPercent.toStringAsFixed(1)}% commission',
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _statGrid() {
    final d = _data!;

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      // 1.55 left the cell shorter than the tile's content.
      childAspectRatio: 1.32,
      children: [
        StatTile(
          label: 'My customers',
          value: '${d.totalCustomers}',
          icon: Icons.groups_outlined,
        ),
        StatTile(
          label: 'Active schemes',
          value: '${d.activeSchemes}',
          icon: Icons.savings_outlined,
        ),
        StatTile(
          label: 'Due today',
          value: '${d.dueToday}',
          icon: Icons.today_outlined,
          color: AppColors.warning,
        ),
        StatTile(
          label: 'Overdue',
          value: '${d.overdue}',
          icon: Icons.warning_amber_outlined,
          color: d.overdue > 0 ? AppColors.danger : AppColors.success,
        ),
        StatTile(
          label: 'Awaiting approval',
          value: Fmt.moneyShort(d.pendingApproval),
          icon: Icons.hourglass_top_outlined,
          color: AppColors.warning,
        ),
        StatTile(
          label: 'Pending commission',
          value: Fmt.moneyShort(d.pendingCommission),
          icon: Icons.percent,
          color: AppColors.success,
        ),
      ],
    );
  }

  Widget _quickActions() {
    return Row(
      children: [
        Expanded(
          child: FilledButton.icon(
            onPressed: () async {
              final done = await Navigator.push<bool>(
                context,
                MaterialPageRoute(builder: (_) => const AgentCollectScreen()),
              );
              if (done == true) _load();
            },
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.payments_outlined, size: 18),
            label: const Text('Collect'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () async {
              final added = await Navigator.push<bool>(
                context,
                MaterialPageRoute(
                  builder: (_) => const AgentAddCustomerScreen(),
                ),
              );
              if (added == true) _load();
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.person_add_alt, size: 18),
            label: const Text('New customer'),
          ),
        ),
      ],
    );
  }
}
