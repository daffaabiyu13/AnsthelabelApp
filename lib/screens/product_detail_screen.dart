import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/cart_item.dart';
import '../models/product_detail.dart';
import '../providers/cart_provider.dart';
import '../services/api_client.dart';
import '../services/product_service.dart';
import '../services/try_on_service.dart';
import '../theme/app_colors.dart';
import '../utils/currency.dart';
import '../widgets/brand_buttons.dart';
import '../widgets/color_swatch.dart';
import '../widgets/loading_placeholders.dart';
import '../widgets/quantity_selector.dart';
import '../widgets/size_chip.dart';
import 'cart_screen.dart';
import 'try_on_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final int productId;
  const ProductDetailScreen({super.key, required this.productId});

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late final ProductService _service;
  final _pageController = PageController();

  ProductDetail? _product;
  bool _loading = true;
  String? _error;
  int _currentPhoto = 0;
  int _quantity = 1;
  ProductColor? _selectedColor;
  ProductSize? _selectedSize;
  bool _canTryOn = false;

  @override
  void initState() {
    super.initState();
    _service = ProductService(context.read<ApiClient>());
    _load();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final product = await _service.detail(widget.productId);
      if (!mounted) return;
      setState(() {
        _product = product;
        _loading = false;
        // Only a single option is chosen for the customer; with more than
        // one, the customer has to pick before adding to the cart.
        _selectedColor =
            product.colors.length == 1 ? product.colors.first : null;
        _selectedSize = product.sizes.length == 1 ? product.sizes.first : null;
      });
      _checkTryOn(product);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e is ApiException ? e.message : e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _checkTryOn(ProductDetail product) async {
    final available = await const TryOnService().isAvailable(product);
    if (mounted) setState(() => _canTryOn = available);
  }

  Future<void> _openTryOn(ProductDetail product) async {
    final color = await Navigator.push<ProductColor>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TryOnScreen(product: product, initialColor: _selectedColor),
      ),
    );
    if (color != null && mounted) setState(() => _selectedColor = color);
  }

  /// Adds the current selection to the cart. With [checkoutNext] the cart
  /// opens right away so the customer can go straight to checkout.
  void _addToCart({bool checkoutNext = false}) {
    if (_product == null) return;
    if (_selectedColor == null || _selectedSize == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih warna & ukuran terlebih dahulu.')),
      );
      return;
    }
    context.read<CartProvider>().add(
          CartItem.fromProduct(
            product: _product!,
            size: _selectedSize!,
            color: _selectedColor!,
            quantity: _quantity,
          ),
        );
    if (checkoutNext) {
      _openCart();
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${_product!.name} ditambahkan ke keranjang.'),
        action: SnackBarAction(
          label: 'LIHAT',
          textColor: Colors.white,
          onPressed: _openCart,
        ),
      ),
    );
  }

  void _openCart() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CartScreen()),
    );
  }

  void _showPhoto(int i) {
    _pageController.animateToPage(
      i,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = context.select<CartProvider, int>((c) => c.itemCount);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Produk'),
        actions: [
          IconButton(
            tooltip: 'Keranjang',
            onPressed: _openCart,
            icon: Badge(
              isLabelVisible: count > 0,
              backgroundColor: AppColors.accent,
              label: Text('$count'),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _loading
          ? const BrandLoader(label: 'Memuat produk...')
          : _error != null
              ? ErrorState(message: _error!, onRetry: _load)
              : _buildContent(),
      bottomNavigationBar: _product == null ? null : _buildBottomBar(),
    );
  }

  Widget _buildContent() {
    final product = _product!;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        _buildGallery(product),
        _buildThumbnails(product),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          style: const TextStyle(
                            fontSize: 21,
                            height: 1.2,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (product.category.name != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            product.category.name!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _buildPrice(product),
                ],
              ),
              const SizedBox(height: 12),
              _StockBadge(stock: product.stock),
              const SizedBox(height: 18),
              _Panel(
                children: [
                  if (product.colors.isNotEmpty) ...[
                    _sectionLabel('Warna',
                        trailing: _selectedColor?.name ?? ''),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: product.colors
                          .map(
                            (c) => ColorSwatchButton(
                              color: c,
                              selected: _selectedColor?.id == c.id,
                              onTap: () => setState(() => _selectedColor = c),
                            ),
                          )
                          .toList(),
                    ),
                    if (_canTryOn) ...[
                      const SizedBox(height: 14),
                      OutlineBrandButton(
                        label: 'Coba Warna',
                        icon: Icons.face_retouching_natural,
                        expand: true,
                        height: 46,
                        onPressed: () => _openTryOn(product),
                      ),
                    ],
                    const SizedBox(height: 18),
                  ],
                  if (product.sizes.isNotEmpty) ...[
                    _sectionLabel('Ukuran'),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: product.sizes
                          .map(
                            (s) => SizeChip(
                              size: s,
                              selected: _selectedSize?.id == s.id,
                              onTap: () => setState(() => _selectedSize = s),
                            ),
                          )
                          .toList(),
                    ),
                    if ((_selectedSize?.description ?? '').isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          _selectedSize!.description!,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                  ],
                  _sectionLabel('Jumlah'),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      QuantitySelector(
                        value: _quantity,
                        min: 1,
                        max: product.stock <= 0 ? 1 : product.stock,
                        onChanged: (v) => setState(() => _quantity = v),
                      ),
                      const Spacer(),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'Subtotal',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                          ),
                          Text(
                            formatIdr(product.displayPrice * _quantity),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              if ((product.description ?? '').isNotEmpty ||
                  (product.material.name ?? '').isNotEmpty) ...[
                const SizedBox(height: 14),
                _Panel(
                  children: [
                    if ((product.description ?? '').isNotEmpty) ...[
                      _sectionLabel('Deskripsi'),
                      const SizedBox(height: 8),
                      Text(
                        product.description!,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                          height: 1.6,
                        ),
                      ),
                    ],
                    if ((product.material.name ?? '').isNotEmpty) ...[
                      if ((product.description ?? '').isNotEmpty)
                        const SizedBox(height: 14),
                      _detailRow('Bahan', product.material.name!),
                      if ((product.material.description ?? '').isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            product.material.description!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                              height: 1.6,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _sectionLabel(String label, {String trailing = ''}) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            trailing,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textMuted,
                letterSpacing: 1,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrice(ProductDetail product) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          formatIdr(product.displayPrice),
          style: const TextStyle(
            fontSize: 20,
            color: AppColors.primary,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (product.hasDiscount) ...[
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                formatIdr(product.price),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                  decoration: TextDecoration.lineThrough,
                  decorationColor: AppColors.textMuted,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '-${product.discountPercent ?? 0}%',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildGallery(ProductDetail product) {
    final photos = product.photos;
    return Container(
      height: 380,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: AppColors.photoBg,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      clipBehavior: Clip.antiAlias,
      child: photos.isEmpty
          ? const Center(
              child: Icon(Icons.image_outlined,
                  size: 48, color: AppColors.textMuted),
            )
          : Stack(
              children: [
                PageView.builder(
                  controller: _pageController,
                  itemCount: photos.length,
                  onPageChanged: (i) => setState(() => _currentPhoto = i),
                  itemBuilder: (_, i) => CachedNetworkImage(
                    imageUrl: photos[i].url,
                    fit: BoxFit.cover,
                    placeholder: (_, __) =>
                        Container(color: AppColors.photoBg),
                    errorWidget: (_, __, ___) => const Center(
                      child: Icon(Icons.broken_image_outlined,
                          color: AppColors.textMuted),
                    ),
                  ),
                ),
                if (photos.length > 1)
                  Positioned(
                    left: 14,
                    top: 0,
                    bottom: 0,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        photos.length,
                        (i) => AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          width: 8,
                          height: _currentPhoto == i ? 20 : 8,
                          decoration: BoxDecoration(
                            color: _currentPhoto == i
                                ? AppColors.primary
                                : Colors.white.withValues(alpha: 0.8),
                            borderRadius:
                                BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }

  Widget _buildThumbnails(ProductDetail product) {
    final photos = product.photos;
    if (photos.length < 2) return const SizedBox.shrink();
    return SizedBox(
      height: 92,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
        itemCount: photos.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, i) {
          final active = _currentPhoto == i;
          return GestureDetector(
            onTap: () => _showPhoto(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 72,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(
                  color: active ? AppColors.primary : AppColors.border,
                  width: active ? 2 : 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.md - 3),
                child: CachedNetworkImage(
                  imageUrl: photos[i].url,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: AppColors.photoBg),
                  errorWidget: (_, __, ___) =>
                      Container(color: AppColors.photoBg),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBottomBar() {
    final soldOut = _product!.stock <= 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.lg),
        ),
        boxShadow: AppColors.softShadow,
      ),
      child: SafeArea(
        top: false,
        child: soldOut
            ? const PrimaryButton(label: 'Sold Out', onPressed: null)
            : Row(
                children: [
                  Expanded(
                    child: OutlineBrandButton(
                      label: 'Keranjang',
                      icon: Icons.add_shopping_cart,
                      expand: true,
                      onPressed: _addToCart,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Beli Sekarang',
                      onPressed: () => _addToCart(checkoutNext: true),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final List<Widget> children;
  const _Panel({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _StockBadge extends StatelessWidget {
  final int stock;
  const _StockBadge({required this.stock});

  @override
  Widget build(BuildContext context) {
    final available = stock > 0;
    final color = available ? Colors.green.shade700 : AppColors.discount;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            available
                ? Icons.check_circle_outline
                : Icons.remove_circle_outline,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            available ? 'Stok tersedia ($stock)' : 'Stok habis',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
