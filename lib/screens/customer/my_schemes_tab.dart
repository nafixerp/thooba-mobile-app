import 'package:flutter/material.dart';

import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';
import 'browse_schemes_screen.dart';
import 'home_tab.dart' show SchemeProgressCard;
import 'payment_screen.dart';
import 'scheme_detail_screen.dart';

/// Every scheme this customer has joined, active and closed.
class MySchemesTab extends StatefulWidget {
  const MySchemesTab({super.key, this.refreshTick = 0});

  /// Bumped by the shell each time this tab is opened, so it shows fresh data
  /// (a payment made from Home or a scheme page would not show up otherwise).
  final int refreshTick;

  @override
  State<MySchemesTab> createState() => _MySchemesTabState();
}

class _MySchemesTabState extends State<MySchemesTab> {
  List<m.MyScheme> _schemes = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant MySchemesTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshTick != oldWidget.refreshTick) _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);

    try {
      final rows = await Api.customer.mySchemes();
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

  Future<void> _join() async {
    final joined = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const BrowseSchemesScreen()),
    );
    if (joined == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final active = _schemes.where((s) => s.isActive).toList();
    final closed = _schemes.where((s) => !s.isActive).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Schemes'),
        actions: [
          IconButton(
            onPressed: _join,
            tooltip: 'Join a new scheme',
            icon: const Icon(Icons.add),
          ),
        ],
      ),
      floatingActionButton: _schemes.isEmpty
          ? null
          : FloatingActionButton.extended(
              // Several tabs stay alive at once; a shared hero tag breaks page transitions.
              heroTag: null,
              onPressed: _join,
              backgroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Join Scheme'),
            ),
      body: _body(active, closed),
    );
  }

  Widget _body(List<m.MyScheme> active, List<m.MyScheme> closed) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return ErrorState(message: _error!, onRetry: _load);
    }

    if (_schemes.isEmpty) {
      return EmptyState(
        icon: Icons.savings_outlined,
        title: 'No schemes yet',
        message:
            'Join a gold savings scheme to start building your holding. '
            'You can pay monthly from the app.',
        actionLabel: 'Browse schemes',
        onAction: _join,
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
        children: [
          if (active.isNotEmpty) ...[
            const SectionHeader('Active'),
            for (final s in active)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SchemeProgressCard(
                  scheme: s,
                  onTap: () => _openDetail(s),
                  onPay: () => _pay(s),
                ),
              ),
          ],
          if (closed.isNotEmpty) ...[
            const SizedBox(height: 8),
            const SectionHeader('Closed & matured'),
            for (final s in closed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: SchemeProgressCard(
                  scheme: s,
                  onTap: () => _openDetail(s),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<void> _openDetail(m.MyScheme s) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => SchemeDetailScreen(schemeId: s.id)),
    );
    if (changed == true) _load();
  }

  Future<void> _pay(m.MyScheme s) async {
    final paid = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PaymentScreen(scheme: s)),
    );
    if (paid == true) _load();
  }
}
