import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme.dart';
import '../models/models.dart' as m;
import '../services/api_service.dart';
import '../state/session.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'auth/login_screen.dart';
import 'auth/register_screen.dart';
import 'customer/products_screen.dart';
import 'settings/server_settings_screen.dart';

/// The first screen anyone sees: the shop's posters, rates, schemes and
/// jewellery, with a single Login button at the bottom.
///
/// There is deliberately no separate Agent Login button — agents use the same
/// button and are recognised from their agent code on the login screen.
class LandingScreen extends StatefulWidget {
  const LandingScreen({super.key});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen> {
  m.HomeData? _home;
  List<m.Product> _products = const [];
  String? _aboutTitle;
  String? _aboutText;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final home = await Api.public.home();

      // Catalogue and About text are nice-to-haves here: a failure in either
      // must not blank the whole landing screen.
      List<m.Product> products = const [];
      try {
        products = await Api.public.products();
      } catch (_) {
        products = const [];
      }

      String? aboutTitle;
      String? aboutText;
      try {
        final about = await Api.public.content('ABOUT');
        if (about.isNotEmpty) {
          aboutTitle = about.first['title']?.toString();
          aboutText = about.first['description']?.toString();
        }
      } catch (_) {
        // leave the section out
      }

      if (!mounted) return;
      setState(() {
        _home = home;
        _products = products;
        _aboutTitle = aboutTitle;
        _aboutText = aboutText;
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

  Future<void> _openSettings() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ServerSettingsScreen()),
    );
    if (!mounted) return;
    // The server address may have changed — reload against the new one.
    await context.read<Session>().loadConfig();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final config = session.config;

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: BrandGlowBackground(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _load,
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(child: Reveal(child: _header(config))),

                      SliverToBoxAdapter(
                        child: _loading
                            ? const SizedBox(
                                height: 190,
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: AppColors.gold,
                                  ),
                                ),
                              )
                            : Reveal(
                                delay: const Duration(milliseconds: 80),
                                child: PosterCarousel(
                                  posters: _posters(),
                                  onJoin: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => const RegisterScreen(),
                                    ),
                                  ),
                                ),
                              ),
                      ),

                      if (!_loading && (_home?.rates.isNotEmpty ?? false))
                        SliverToBoxAdapter(
                          child: Reveal(
                            delay: const Duration(milliseconds: 140),
                            child: _rateStrip(_home!.rates),
                          ),
                        ),

                      if (_error != null)
                        SliverToBoxAdapter(child: _serverWarning(_error!)),

                      if (!_loading && (_home?.schemes.isNotEmpty ?? false))
                        SliverToBoxAdapter(
                          child: Reveal(
                            delay: const Duration(milliseconds: 190),
                            child: _schemePreview(_home!.schemes),
                          ),
                        ),

                      if (!_loading && _products.isNotEmpty)
                        SliverToBoxAdapter(
                          child: Reveal(
                            delay: const Duration(milliseconds: 240),
                            child: _jewelleryPreview(),
                          ),
                        ),

                      if (!_loading && (_aboutText?.isNotEmpty ?? false))
                        SliverToBoxAdapter(child: _aboutSection()),

                      const SliverToBoxAdapter(child: SizedBox(height: 20)),
                    ],
                  ),
                ),
              ),

              // Pinned so the single Login button is always reachable.
              Reveal(
                delay: const Duration(milliseconds: 220),
                offset: const Offset(0, .18),
                child: _loginPanel(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Poster> _posters() {
    final home = _home;
    return home == null ? const [] : Poster.fromHome(home);
  }

  Widget _header(m.AppConfig config) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Row(
        children: [
          // The bundled mark keeps the app recognisable even before the
          // server config has loaded.
          // Debug builds only: long-pressing it opens Server Settings for
          // testing. Release builds have no server settings at all.
          GestureDetector(
            onLongPress: kDebugMode ? _openSettings : null,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: Image.asset(
                'assets/images/thooba_mark.png',
                height: 48,
                width: 48,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  config.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  config.tagline ?? 'Gold savings made simple',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white60, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _rateStrip(List<m.MetalRate> rates) {
    final shown = rates.where((r) => r.rate > 0).toList();
    if (shown.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        children: [
          const Icon(Icons.trending_up, color: AppColors.gold, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              spacing: 18,
              runSpacing: 4,
              children: [
                for (final r in shown)
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '${r.metal}  ',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                        TextSpan(
                          text: Fmt.moneyShort(r.rate),
                          style: const TextStyle(
                            color: AppColors.goldLight,
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _serverWarning(String message) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.danger.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.danger.withValues(alpha: 0.4)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.wifi_off, color: Colors.white70, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Cannot reach the server',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _openSettings,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.goldLight,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                  ),
                  child: const Text('Change server address'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(
    String title, {
    VoidCallback? onSeeAll,
    double left = 20,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(left, 20, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.goldLight,
                minimumSize: const Size(0, 32),
              ),
              child: const Text('See all'),
            ),
        ],
      ),
    );
  }

  Widget _schemePreview(List<m.Scheme> schemes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Our schemes'),
        SizedBox(
          height: 108,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: schemes.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final s = schemes[i];

              return Container(
                width: 190,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.12),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${Fmt.moneyShort(s.amount)} × ${s.totalInstallments}',
                      style: const TextStyle(
                        color: AppColors.goldLight,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      s.paymentInterval.toLowerCase(),
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Jewellery strip. Only rendered when the shop has products listed.
  Widget _jewelleryPreview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Our jewellery',
          onSeeAll: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ProductsScreen()),
          ),
        ),
        SizedBox(
          height: 186,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: _products.length > 10 ? 10 : _products.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final p = _products[i];

              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProductsScreen()),
                ),
                child: SizedBox(
                  width: 132,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RemoteImage(
                        url: p.image,
                        height: 126,
                        width: 132,
                        radius: 14,
                        fallbackIcon: Icons.diamond_outlined,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        p.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (p.price > 0)
                        Text(
                          Fmt.moneyShort(p.price),
                          style: const TextStyle(
                            color: AppColors.goldLight,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// About / content text managed from the admin panel.
  Widget _aboutSection() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle(_aboutTitle ?? 'About us', left: 0),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Text(
              _aboutText!,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.5,
                height: 1.55,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Compact panel: one Login button, plus a register link.
  Widget _loginPanel() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      decoration: const BoxDecoration(
        color: Color(0xFFF6F3EC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoginScreen()),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.login, size: 20),
            label: const Text('Login'),
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'New customer?',
                style: TextStyle(color: Colors.black54, fontSize: 13),
              ),
              TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                ),
                child: const Text(
                  'Register',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One slide of the poster carousel: a banner, or an offer with its image.
class Poster {
  const Poster({required this.image, this.title, this.subtitle});

  final String image;
  final String? title;
  final String? subtitle;

  /// Flattens the /home payload into a single list of slides.
  static List<Poster> fromHome(m.HomeData home) => [
    for (final b in home.banners) Poster(image: b.image, title: b.title),
    for (final o in home.offers)
      if (o.image != null)
        Poster(
          image: o.image!,
          title: o.title,
          subtitle: o.discount > 0
              ? '${o.discount.toStringAsFixed(0)}% OFF'
              : o.code,
        ),
  ];
}

/// Auto-advancing poster carousel. Falls back to a branded card when the
/// office has not uploaded any banners yet, so the screen is never empty.
class PosterCarousel extends StatefulWidget {
  const PosterCarousel({super.key, required this.posters, this.onJoin});

  final List<Poster> posters;

  /// Action for the "Join a scheme" button on the fallback card. Without it
  /// the card shows no button.
  final VoidCallback? onJoin;

  @override
  State<PosterCarousel> createState() => _PosterCarouselState();
}

class _PosterCarouselState extends State<PosterCarousel> {
  final _controller = PageController(viewportFraction: 0.88);
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _startAutoScroll();
  }

  @override
  void didUpdateWidget(covariant PosterCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.posters.length != widget.posters.length) {
      _page = 0;
      _startAutoScroll();
    }
  }

  void _startAutoScroll() {
    _timer?.cancel();
    if (widget.posters.length < 2) return;

    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_controller.hasClients) return;
      _page = (_page + 1) % widget.posters.length;
      _controller.animateToPage(
        _page,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.posters.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: _SchemePromoCard(onJoin: widget.onJoin),
      );
    }

    return Column(
      children: [
        SizedBox(
          height: 180,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.posters.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) {
              final p = widget.posters[i];

              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    RemoteImage(
                      url: p.image,
                      radius: 20,
                      fallbackIcon: Icons.local_offer_outlined,
                    ),
                    if (p.title != null)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.75),
                              ],
                            ),
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(20),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                p.title!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                ),
                              ),
                              if (p.subtitle != null)
                                Text(
                                  p.subtitle!,
                                  style: const TextStyle(
                                    color: AppColors.goldLight,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
        if (widget.posters.length > 1) ...[
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.posters.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  width: i == _page ? 20 : 6,
                  decoration: BoxDecoration(
                    color: i == _page ? AppColors.gold : Colors.white24,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// The branded card shown until the office uploads its own banners: maroon
/// with gold accents, so the text stays readable, and a stack of gold coins.
class _SchemePromoCard extends StatelessWidget {
  const _SchemePromoCard({this.onJoin});

  final VoidCallback? onJoin;

  @override
  Widget build(BuildContext context) {
    return Container(
      // At least 180 tall, but grows with the text and button (larger font
      // sizes overflowed a fixed height).
      constraints: const BoxConstraints(minHeight: 180),
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          colors: [Color(0xFF4A0904), AppColors.brandRed, Color(0xFF3A0703)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Soft gold glow behind the coins.
          Positioned(
            right: -50,
            top: -40,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.gold.withValues(alpha: 0.35),
                    AppColors.gold.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
          const Positioned(right: 18, top: 0, bottom: 0, child: _CoinStack()),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 130, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.gold.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppColors.gold.withValues(alpha: 0.4),
                    ),
                  ),
                  child: const Text(
                    'GOLD SAVINGS SCHEME',
                    style: TextStyle(
                      color: AppColors.goldLight,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: 'Save monthly.\n'),
                      TextSpan(
                        text: 'Own gold.',
                        style: TextStyle(color: AppColors.gold),
                      ),
                    ],
                  ),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Small monthly installments, real gold.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: 12,
                  ),
                ),
                if (onJoin != null) ...[
                  const SizedBox(height: 12),
                  Material(
                    color: AppColors.gold,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      onTap: onJoin,
                      customBorder: const StadiumBorder(),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Join a scheme',
                              style: TextStyle(
                                color: AppColors.ink,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 15,
                              color: AppColors.ink,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Three overlapping gold coins, drawn rather than loaded so the card never
/// waits on the network.
class _CoinStack extends StatelessWidget {
  const _CoinStack();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 110,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(top: 22, right: 0, child: _Coin(size: 58, label: '24K')),
          Positioned(bottom: 26, right: 44, child: _Coin(size: 50, label: '₹')),
          Positioned(
            bottom: 44,
            right: 6,
            child: _Coin(size: 72, label: '22K'),
          ),
        ],
      ),
    );
  }
}

class _Coin extends StatelessWidget {
  const _Coin({required this.size, required this.label});

  final double size;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [AppColors.goldLight, AppColors.gold, AppColors.goldDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Container(
        margin: EdgeInsets.all(size * 0.09),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.goldDark.withValues(alpha: 0.6),
            width: 1.2,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: AppColors.goldDark,
            fontSize: size * 0.26,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
