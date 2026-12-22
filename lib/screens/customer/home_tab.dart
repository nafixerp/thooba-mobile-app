import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../state/session.dart';
import '../../widgets/common.dart';
import '../landing_screen.dart' show Poster, PosterCarousel;
import 'browse_schemes_screen.dart';
import 'notifications_screen.dart';
import 'passbook_screen.dart';
import 'payment_screen.dart';
import 'points_screen.dart';
import 'scheme_detail_screen.dart';

/// Customer home: gold holding, live rate, active schemes, quick actions and
/// the same banner/offer posters as the landing screen.
class HomeTab extends StatefulWidget {
  const HomeTab({super.key});

  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  m.HomeData? _home;
  m.WalletSummary? _wallet;
  List<m.MyScheme> _schemes = const [];
  int _unread = 0;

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
      // One round trip each, in parallel.
      final results = await Future.wait([
        Api.public.home(),
        Api.customer.wallet(),
        Api.customer.mySchemes(),
      ]);

      _loadUnread();

      if (!mounted) return;
      setState(() {
        _home = results[0] as m.HomeData;
        _wallet = results[1] as m.WalletSummary;
        _schemes = results[2] as List<m.MyScheme>;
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

  /// Unread count for the bell. Never blocks or breaks the home screen.
  Future<void> _loadUnread() async {
    try {
      final items = await Api.customer.notifications();
      if (!mounted) return;
      setState(() => _unread = items.where((n) => !n.isRead).length);
    } catch (_) {}
  }

  Future<void> _openNotifications() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const NotificationsScreen()),
    );
    if (mounted) setState(() => _unread = 0);
  }

  Future<void> _openPayment({m.MyScheme? scheme}) async {
    final paid = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PaymentScreen(scheme: scheme)),
    );

    if (paid == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final customer = session.customer;

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              // Tall enough for the title + balance + the three stats; at 168
              // the stats row overflowed by 7px.
              expandedHeight: 190,
              backgroundColor: AppColors.ink,
              flexibleSpace: FlexibleSpaceBar(
                background: _walletHeader(customer),
                titlePadding: const EdgeInsets.only(left: 16, bottom: 14),
              ),
              title: Text(
                'Hi, ${customer?.name.split(' ').first ?? ''}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              actions: [
                IconButton(
                  tooltip: 'Notifications',
                  onPressed: _openNotifications,
                  icon: Badge(
                    isLabelVisible: _unread > 0,
                    label: Text(_unread > 9 ? '9+' : '$_unread'),
                    backgroundColor: AppColors.gold,
                    textColor: AppColors.ink,
                    child: const Icon(Icons.notifications_outlined),
                  ),
                ),
              ],
            ),

            if (_error != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: ErrorState(message: _error!, onRetry: _load),
                ),
              ),

            SliverToBoxAdapter(child: _quickActions()),

            if (_home?.rates.isNotEmpty ?? false)
              SliverToBoxAdapter(child: _rateCard(_home!.rates)),

            if (_schemes.isNotEmpty)
              SliverToBoxAdapter(child: _activeSchemes()),

            if (_home?.hasPosters ?? false)
              SliverToBoxAdapter(child: _posters()),

            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ],
        ),
      ),
    );
  }

  Widget _walletHeader(m.Customer? customer) {
    final w = _wallet;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.ink, Color(0xFF2E2716)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(20, 74, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Total gold saved',
            style: TextStyle(color: Colors.white54, fontSize: 12),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                Fmt.gram(w?.totalGram ?? customer?.totalGram ?? 0),
                style: const TextStyle(
                  color: AppColors.goldLight,
                  fontSize: 27,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 10),
              if ((w?.goldValue ?? 0) > 0)
                Text(
                  '≈ ${Fmt.moneyShort(w!.goldValue)}',
                  style: const TextStyle(color: Colors.white60, fontSize: 13),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _headerStat(
                  'Paid',
                  Fmt.moneyShort(w?.walletAmount ?? 0),
                ),
              ),
              Expanded(
                child: _headerStat(
                  'Points',
                  (w?.pointsBalance ?? 0).toStringAsFixed(0),
                ),
              ),
              Expanded(
                child: _headerStat(
                  'Schemes',
                  '${_schemes.where((s) => s.isActive).length}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _headerStat(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          maxLines: 1,
          style: const TextStyle(color: Colors.white38, fontSize: 11),
        ),
      ],
    );
  }

  Widget _quickActions() {
    final actions = <(IconData, String, VoidCallback)>[
      (Icons.payments_outlined, 'Pay Now', () => _openPayment()),
      (
        Icons.add_circle_outline,
        'Join Scheme',
        () async {
          final joined = await Navigator.push<bool>(
            context,
            MaterialPageRoute(builder: (_) => const BrowseSchemesScreen()),
          );
          if (joined == true) _load();
        },
      ),
      (
        Icons.menu_book_outlined,
        'Passbook',
        () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PassbookScreen()),
        ),
      ),
      (
        Icons.stars_outlined,
        'Points',
        () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const PointsScreen()),
        ),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          for (final (icon, label, onTap) in actions)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0x14000000)),
                    ),
                    child: Column(
                      children: [
                        Icon(icon, color: AppColors.goldDark, size: 24),
                        const SizedBox(height: 6),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _rateCard(List<m.MetalRate> rates) {
    final shown = rates.where((r) => r.rate > 0).toList();
    if (shown.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.trending_up, size: 18, color: AppColors.goldDark),
                  SizedBox(width: 8),
                  Text(
                    "Today's rate",
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              for (final r in shown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        r.metal,
                        style: const TextStyle(color: Colors.black54),
                      ),
                      Text(
                        '${Fmt.money(r.rate)} / ${(r.unit ?? 'GRAM').toLowerCase()}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _activeSchemes() {
    final active = _schemes.where((s) => s.isActive).toList();
    if (active.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader('My active schemes'),
          for (final s in active.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SchemeProgressCard(
                scheme: s,
                onTap: () async {
                  final changed = await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => SchemeDetailScreen(schemeId: s.id),
                    ),
                  );
                  if (changed == true) _load();
                },
                onPay: () => _openPayment(scheme: s),
              ),
            ),
        ],
      ),
    );
  }

  Widget _posters() {
    final home = _home!;

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: SectionHeader('Offers for you'),
          ),
          PosterCarousel(posters: Poster.fromHome(home)),
        ],
      ),
    );
  }
}

/// One scheme's progress, with a Pay button.
class SchemeProgressCard extends StatelessWidget {
  const SchemeProgressCard({
    super.key,
    required this.scheme,
    this.onTap,
    this.onPay,
  });

  final m.MyScheme scheme;
  final VoidCallback? onTap;
  final VoidCallback? onPay;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                          scheme.schemeName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          scheme.accountNo,
                          style: const TextStyle(
                            color: Colors.black45,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusChip(scheme.status, dense: true),
                ],
              ),
              const SizedBox(height: 14),

              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: scheme.progressFraction,
                  minHeight: 8,
                  backgroundColor: const Color(0x14000000),
                  valueColor: const AlwaysStoppedAnimation(AppColors.gold),
                ),
              ),
              const SizedBox(height: 8),

              Row(
                children: [
                  Text(
                    '${scheme.paidInstallments} of ${scheme.totalInstallments} paid',
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const Spacer(),
                  Text(
                    Fmt.money(scheme.totalPaid),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),

              if (onPay != null && scheme.isActive) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 40,
                  child: OutlinedButton.icon(
                    onPressed: onPay,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(40),
                    ),
                    icon: const Icon(Icons.payments_outlined, size: 18),
                    label: Text(
                      'Pay ${Fmt.moneyShort(scheme.installmentAmount)}',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
