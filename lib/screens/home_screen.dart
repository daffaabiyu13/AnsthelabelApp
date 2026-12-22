import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/filter_options.dart';
import '../models/product.dart';
import '../providers/cart_provider.dart';
import '../services/api_client.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../widgets/brand_buttons.dart';
import '../widgets/brand_logo.dart';
import '../widgets/category_icon.dart';
import '../widgets/loading_placeholders.dart';
import '../widgets/product_card.dart';
import '../widgets/section_header.dart';
import 'cart_screen.dart';
import 'collection_screen.dart';
import 'product_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final ProductService _service;

  List<Product>? _best;
  List<Product>? _newArrivals;
  List<FilterCategory> _categories = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = ProductService(context.read<ApiClient>());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    _loadCategories();
    try {
      final results = await Future.wait([
        _service.best(perPage: 8),
        _service
            .list(const ProductQuery(perPage: 6, sortBy: 'terbaru'))
            .then((p) => p.items),
      ]);
      if (!mounted) return;
      setState(() {
        _best = results[0];
        _newArrivals = results[1];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : e.toString();
        _loading = false;
      });
    }
  }

  /// Categories only feed the shortcut row, so a failure is not shown.
  Future<void> _loadCategories() async {
    try {
      final filters = await _service.filters();
      if (!mounted) return;
      setState(() => _categories = filters.categories);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              _Header(onCart: _openCart),
              _SearchRow(
                onSearch: () => _openCollection(autofocusSearch: true),
                onFilter: () => _openCollection(),
              ),
              const SizedBox(height: 20),
              _CategoryRow(
                categories: _categories,
                onSelected: (id) => _openCollection(categoryId: id),
              ),
              const SizedBox(height: 22),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.only(top: 80),
                  child: BrandLoader(label: 'Memuat koleksi terbaru...'),
                )
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 40),
                  child: ErrorState(message: _error!, onRetry: _load),
                )
              else
                ..._buildContent(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildContent() {
    final best = _best ?? const <Product>[];
    final fresh = _newArrivals ?? const <Product>[];

    return [
      _PromoCarousel(
        slides: [
          _PromoSlide(
            title: 'Koleksi\nTerbaru',
            subtitle: 'Potongan baru untuk\ngaya sehari-hari',
            cta: 'Belanja Sekarang',
            imageUrl: fresh.isNotEmpty ? fresh.first.photoUrl : null,
            dark: true,
            onTap: () => _openCollection(),
          ),
          _PromoSlide(
            title: 'Best\nProduct',
            subtitle: 'Pilihan favorit\npelanggan kami',
            cta: 'Lihat Koleksi',
            imageUrl: best.isNotEmpty ? best.first.photoUrl : null,
            dark: false,
            onTap: () => _openCollection(isBest: true),
          ),
        ],
      ),
      const SizedBox(height: 18),
      const _FeatureRow(),
      const SizedBox(height: 28),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SectionHeader(
          title: 'Best Product',
          actionLabel: 'Lihat Semua',
          onAction: () => _openCollection(isBest: true),
        ),
      ),
      const SizedBox(height: 12),
      _buildProductRow(best),
      const SizedBox(height: 28),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SectionHeader(
          title: 'Koleksi Terbaru',
          actionLabel: 'Lihat Semua',
          onAction: () => _openCollection(),
        ),
      ),
      const SizedBox(height: 12),
      _buildProductGrid(fresh),
      const SizedBox(height: 28),
      const _BrandStory(),
    ];
  }

  Widget _buildProductRow(List<Product> items) {
    if (items.isEmpty) return const _EmptyNote('Belum ada produk unggulan.');
    return SizedBox(
      height: 262,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) => SizedBox(
          width: 164,
          child: ProductCard(
            product: items[i],
            onTap: () => _openProduct(items[i]),
          ),
        ),
      ),
    );
  }

  Widget _buildProductGrid(List<Product> items) {
    if (items.isEmpty) {
      return const _EmptyNote('Koleksi terbaru akan hadir segera.');
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 0.63,
      ),
      itemCount: items.length,
      itemBuilder: (_, i) => ProductCard(
        product: items[i],
        onTap: () => _openProduct(items[i]),
      ),
    );
  }

  void _openProduct(Product p) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: p.id)),
    );
  }

  void _openCart() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CartScreen()),
    );
  }

  void _openCollection({
    bool isBest = false,
    bool autofocusSearch = false,
    int? categoryId,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CollectionScreen(
          initialBestOnly: isBest,
          autofocusSearch: autofocusSearch,
          initialCategoryId: categoryId,
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final VoidCallback onCart;
  const _Header({required this.onCart});

  @override
  Widget build(BuildContext context) {
    final count = context.select<CartProvider, int>((c) => c.itemCount);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 16),
      child: Row(
        children: [
          const BrandLogo(fontSize: 19, letterSpacing: 3),
          const Spacer(),
          IconButton(
            onPressed: onCart,
            tooltip: 'Keranjang',
            icon: Badge(
              isLabelVisible: count > 0,
              backgroundColor: AppColors.accent,
              label: Text(count > 99 ? '99+' : '$count'),
              child: const Icon(
                Icons.shopping_bag_outlined,
                color: AppColors.primary,
                size: 26,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  final VoidCallback onSearch;
  final VoidCallback onFilter;

  const _SearchRow({required this.onSearch, required this.onFilter});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          Expanded(
            child: _WhitePill(
              onTap: onSearch,
              child: const Row(
                children: [
                  Icon(Icons.search, color: AppColors.textPrimary, size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Cari scarf, pashmina, outer...',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          _WhitePill(
            onTap: onFilter,
            width: 52,
            child: const Center(
              child: Icon(Icons.tune, color: AppColors.primary, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}

class _WhitePill extends StatelessWidget {
  final Widget child;
  final VoidCallback onTap;
  final double? width;

  const _WhitePill({required this.child, required this.onTap, this.width});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        boxShadow: AppColors.softShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: width == null ? 18 : 0),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  final List<FilterCategory> categories;
  final ValueChanged<int?> onSelected;

  const _CategoryRow({required this.categories, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final tiles = <Widget>[
      _CategoryTile(
        label: 'Semua',
        icon: Icons.grid_view_rounded,
        highlighted: true,
        onTap: () => onSelected(null),
      ),
      for (final c in categories)
        _CategoryTile(
          label: c.name,
          icon: categoryIcon(c.name),
          onTap: () => onSelected(c.id),
        ),
    ];

    return SizedBox(
      height: 96,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: tiles.length,
        separatorBuilder: (_, __) => const SizedBox(width: 14),
        itemBuilder: (_, i) => tiles[i],
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool highlighted;
  final VoidCallback onTap;

  const _CategoryTile({
    required this.label,
    required this.icon,
    required this.onTap,
    this.highlighted = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 70,
      child: Column(
        children: [
          Material(
            color: highlighted ? AppColors.primary : Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.md),
            elevation: 0,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: SizedBox(
                width: 66,
                height: 66,
                child: Icon(
                  icon,
                  size: 28,
                  color: highlighted ? Colors.white : AppColors.primarySoft,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _PromoSlide {
  final String title;
  final String subtitle;
  final String cta;
  final String? imageUrl;
  final bool dark;
  final VoidCallback onTap;

  const _PromoSlide({
    required this.title,
    required this.subtitle,
    required this.cta,
    required this.imageUrl,
    required this.dark,
    required this.onTap,
  });
}

class _PromoCarousel extends StatefulWidget {
  final List<_PromoSlide> slides;
  const _PromoCarousel({required this.slides});

  @override
  State<_PromoCarousel> createState() => _PromoCarouselState();
}

class _PromoCarouselState extends State<_PromoCarousel> {
  final _controller = PageController(viewportFraction: 0.9);
  int _current = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_controller.hasClients) return;
      final next = (_current + 1) % widget.slides.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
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
    return Column(
      children: [
        SizedBox(
          height: 228,
          child: PageView.builder(
            controller: _controller,
            padEnds: false,
            itemCount: widget.slides.length,
            onPageChanged: (i) => setState(() => _current = i),
            itemBuilder: (_, i) => Padding(
              padding: EdgeInsets.only(left: i == 0 ? 20 : 6, right: 6),
              child: _PromoCard(slide: widget.slides[i]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.slides.length, (i) {
            final active = i == _current;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 300),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: 7,
              width: 7,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: active ? AppColors.primary : AppColors.mutedRose,
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _PromoCard extends StatelessWidget {
  final _PromoSlide slide;
  const _PromoCard({required this.slide});

  @override
  Widget build(BuildContext context) {
    final dark = slide.dark;
    final fg = dark ? Colors.white : AppColors.primary;

    return Material(
      color: dark ? AppColors.primary : AppColors.blush,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: slide.onTap,
        child: Stack(
          children: [
            if (slide.imageUrl != null)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: 150,
                child: ShaderMask(
                  shaderCallback: (rect) => const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment(-0.2, 0),
                    colors: [Colors.transparent, Colors.black],
                  ).createShader(rect),
                  blendMode: BlendMode.dstIn,
                  child: CachedNetworkImage(
                    imageUrl: slide.imageUrl!,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            Padding(
              // Text keeps clear of the photo on the right; the button may
              // run over the photo's faded edge so it fits on 360 dp phones.
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LayoutBuilder(
                    builder: (context, box) => Padding(
                      padding:
                          EdgeInsets.only(right: box.maxWidth < 240 ? 90 : 128),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            slide.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: fg,
                              fontSize: 26,
                              height: 1.08,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            slide.subtitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: fg.withValues(alpha: 0.8),
                              fontSize: 12,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(),
                  dark
                      ? HighlightButton(
                          label: slide.cta,
                          onPressed: slide.onTap,
                        )
                      : _ArrowButton(onTap: slide.onTap),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ArrowButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.arrow_forward, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow();

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.spa_outlined, 'Bahan\nPilihan'),
      (Icons.layers_outlined, 'Potongan\nModern'),
      (Icons.local_shipping_outlined, 'Lacak\nPesanan'),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  boxShadow: AppColors.softShadow,
                ),
                child: Column(
                  children: [
                    Icon(items[i].$1, color: AppColors.primary, size: 24),
                    const SizedBox(height: 8),
                    Text(
                      items[i].$2,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyNote extends StatelessWidget {
  final String text;
  const _EmptyNote(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
      ),
    );
  }
}

class _BrandStory extends StatelessWidget {
  const _BrandStory();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
      decoration: BoxDecoration(
        color: AppColors.blush,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: const Column(
        children: [
          BrandLogo(color: AppColors.primary, fontSize: 18),
          SizedBox(height: 12),
          Text(
            'Elegance, Refined.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 22,
              color: AppColors.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'AnstheLabel adalah rumah dari koleksi feminin dengan potongan modern, palet lembut, dan kualitas tenun yang tahan lama.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.6,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
