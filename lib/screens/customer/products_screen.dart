import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../models/models.dart' as m;
import '../../services/api_service.dart';
import '../../widgets/common.dart';

/// The jewellery catalogue — browsable without logging in.
class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key, this.showAppBar = true});

  final bool showAppBar;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<m.Product> _products = const [];
  List<m.Category> _categories = const [];
  int? _categoryId;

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
        Api.public.products(categoryId: _categoryId),
        Api.public.categories(),
      ]);

      if (!mounted) return;
      setState(() {
        _products = results[0] as List<m.Product>;
        _categories = results[1] as List<m.Category>;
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

  Future<void> _selectCategory(int? id) async {
    setState(() {
      _categoryId = id;
      _loading = true;
    });
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(
      children: [
        if (_categories.isNotEmpty) _categoryBar(),
        Expanded(child: _body()),
      ],
    );

    if (!widget.showAppBar) return body;

    return Scaffold(
      appBar: AppBar(title: const Text('Jewellery')),
      body: body,
    );
  }

  Widget _categoryBar() {
    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: const Text('All'),
              selected: _categoryId == null,
              onSelected: (_) => _selectCategory(null),
              selectedColor: AppColors.gold.withValues(alpha: 0.25),
            ),
          ),
          for (final c in _categories)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(c.name),
                selected: _categoryId == c.id,
                onSelected: (_) => _selectCategory(c.id),
                selectedColor: AppColors.gold.withValues(alpha: 0.25),
              ),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);

    if (_products.isEmpty) {
      return EmptyState(
        icon: Icons.diamond_outlined,
        title: _categoryId == null
            ? 'No jewellery listed yet'
            : 'Nothing in this category',
        message: _categoryId == null
            ? 'Products added in the admin panel (Masters → Products) will '
                  'appear here with their photo, weight and price.'
            : 'Try another category.',
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        itemCount: _products.length,
        itemBuilder: (_, i) => ProductCard(
          product: _products[i],
          onTap: () => _showProduct(_products[i]),
        ),
      ),
    );
  }

  void _showProduct(m.Product p) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.4,
        maxChildSize: 0.92,
        expand: false,
        builder: (_, controller) => Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF6F3EC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: ListView(
            controller: controller,
            padding: const EdgeInsets.all(20),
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
              const SizedBox(height: 18),
              RemoteImage(
                url: p.image,
                height: 220,
                width: double.infinity,
                radius: 16,
                fallbackIcon: Icons.diamond_outlined,
              ),
              const SizedBox(height: 18),
              Text(
                p.name,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (p.category != null) ...[
                const SizedBox(height: 4),
                Text(
                  p.category!,
                  style: const TextStyle(color: Colors.black54, fontSize: 13),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    if (p.weight > 0) DetailRow('Weight', Fmt.gram(p.weight)),
                    if (p.price > 0)
                      DetailRow('Price', Fmt.money(p.price), bold: true),
                  ],
                ),
              ),
              if (p.description != null) ...[
                const SizedBox(height: 16),
                Text(
                  p.description!,
                  style: const TextStyle(height: 1.5, color: Colors.black87),
                ),
              ],
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.gold.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.storefront_outlined,
                      size: 18,
                      color: AppColors.goldDark,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Visit the showroom to buy, or save towards it with a '
                        'gold scheme.',
                        style: TextStyle(fontSize: 12, height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// One catalogue tile: photo, name, weight and price.
class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, this.onTap});

  final m.Product product;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: RemoteImage(
                url: product.image,
                width: double.infinity,
                radius: 0,
                fallbackIcon: Icons.diamond_outlined,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    product.weight > 0
                        ? Fmt.gram(product.weight)
                        : (product.category ?? ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: Colors.black45),
                  ),
                  if (product.price > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      Fmt.moneyShort(product.price),
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: AppColors.goldDark,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
