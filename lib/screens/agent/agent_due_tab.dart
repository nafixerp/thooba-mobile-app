import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';
import 'agent_collect_screen.dart';

/// The agent's follow-up list: installments due soon or already overdue.
class AgentDueTab extends StatefulWidget {
  const AgentDueTab({super.key});

  @override
  State<AgentDueTab> createState() => _AgentDueTabState();
}

class _AgentDueTabState extends State<AgentDueTab> {
  List<m.Installment> _rows = const [];
  bool _loading = true;
  String? _error;
  int _days = 7;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final rows = await Api.agent.dueList(days: _days);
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

  Future<void> _collect(m.Installment inst) async {
    if (inst.customerId == null) return;

    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AgentCollectScreen(
          customerId: inst.customerId,
          customerName: inst.customerName,
          customerSchemeId: inst.customerSchemeId,
          amount: inst.balance > 0 ? inst.balance : inst.amount,
        ),
      ),
    );

    if (done == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final overdue = _rows.where((r) => r.overdue).toList();
    final upcoming = _rows.where((r) => !r.overdue).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Due List'),
        actions: [
          PopupMenuButton<int>(
            initialValue: _days,
            tooltip: 'Range',
            onSelected: (v) {
              setState(() {
                _days = v;
                _loading = true;
              });
              _load();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 3, child: Text('Next 3 days')),
              PopupMenuItem(value: 7, child: Text('Next 7 days')),
              PopupMenuItem(value: 15, child: Text('Next 15 days')),
              PopupMenuItem(value: 30, child: Text('Next 30 days')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Text('$_days days', style: const TextStyle(fontSize: 13)),
                  const Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
        ],
      ),
      body: _body(overdue, upcoming),
    );
  }

  Widget _body(List<m.Installment> overdue, List<m.Installment> upcoming) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    if (_rows.isEmpty) {
      return EmptyState(
        icon: Icons.check_circle_outline,
        title: 'All caught up',
        message: 'Nothing is due in the next $_days days.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          if (overdue.isNotEmpty) ...[
            SectionHeader('Overdue (${overdue.length})'),
            for (final r in overdue)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _dueTile(r),
              ),
            const SizedBox(height: 12),
          ],
          if (upcoming.isNotEmpty) ...[
            SectionHeader('Coming up (${upcoming.length})'),
            for (final r in upcoming)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _dueTile(r),
              ),
          ],
        ],
      ),
    );
  }

  Widget _dueTile(m.Installment inst) {
    final color = inst.overdue ? AppColors.danger : AppColors.warning;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    inst.overdue ? Icons.warning_amber : Icons.event,
                    size: 18,
                    color: color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        inst.customerName ?? '-',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${inst.accountNo ?? ''}  •  installment ${inst.no}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Colors.black54,
                        ),
                      ),
                      Text(
                        'Due ${Fmt.date(inst.dueDate)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: color,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  Fmt.money(inst.balance > 0 ? inst.balance : inst.amount),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                if (inst.customerPhone != null)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () =>
                          launchUrl(Uri.parse('tel:${inst.customerPhone}')),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(38),
                        side: const BorderSide(color: Color(0x33000000)),
                      ),
                      icon: const Icon(Icons.call, size: 16),
                      label: const Text('Call'),
                    ),
                  ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _collect(inst),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(38),
                    ),
                    icon: const Icon(Icons.payments_outlined, size: 16),
                    label: const Text('Collect'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
