import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/store_guard.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/store_delivery_provider.dart';
import '../../services/product_service.dart';
import '../../widgets/kmart_button.dart';
import '../../widgets/kmart_logo.dart';
import '../../widgets/kmart_network_image.dart';
import '../../widgets/skeleton_loader.dart';
import '../auth/login_screen.dart';
import '../checkout/checkout_flow_screen.dart';
import '../navigation/main_navigation_shell.dart';
import '../search/search_screen.dart';
import 'product_card.dart';

class ProductDetailsScreen extends StatefulWidget {
  final ProductModel product;

  const ProductDetailsScreen({
    super.key,
    required this.product,
  });

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  List<ProductModel> _relatedProducts = [];
  bool _isLoadingRelated = true;

  @override
  void initState() {
    super.initState();
    _loadRelatedProducts();
  }

  Future<void> _loadRelatedProducts() async {
    try {
      final catalogProvider = context.read<CatalogProvider>();
      final storeId = context.read<StoreDeliveryProvider>().activeStore?.id ??
          catalogProvider.activeStoreId;
      final hideLimit = catalogProvider.hideLimit;
      final productService = ProductService();

      // 1. Prefer stocked products already loaded for the active store matching category first
      List<ProductModel> categoryItems = catalogProvider.allProducts
          .where((p) =>
              p.id != widget.product.id &&
              p.stockQuantity > hideLimit &&
              p.hasImage &&
              p.categorySlug == widget.product.categorySlug)
          .toList();

      // 2. Query active-store inventory for category matches if needed
      if (categoryItems.length < 10) {
        final fetchedCategory = await productService.fetchProducts(
          storeId: storeId,
          hideLimit: hideLimit,
          categoryId: widget.product.categoryId,
          limit: 20,
        );
        final seenIds = categoryItems.map((p) => p.id).toSet()..add(widget.product.id);
        for (final item in fetchedCategory) {
          if (item.stockQuantity > hideLimit && item.hasImage && seenIds.add(item.id)) {
            categoryItems.add(item);
          }
        }
      }

      // 3. Fill remaining slots strictly from active store inventory > hideLimit
      if (categoryItems.length < 12) {
        final extraItems = await productService.fetchProducts(
          storeId: storeId,
          hideLimit: hideLimit,
          limit: 25,
        );
        final seenIds = categoryItems.map((p) => p.id).toSet()..add(widget.product.id);
        for (final item in extraItems) {
          if (item.stockQuantity > hideLimit && item.hasImage && seenIds.add(item.id)) {
            categoryItems.add(item);
          }
        }
      }

      if (mounted) {
        setState(() {
          _relatedProducts = categoryItems.take(20).toList();
          _isLoadingRelated = false;
        });
      }
    } catch (e) {
      debugPrint('[ProductDetailsScreen] Error loading related products: $e');
      if (mounted) {
        setState(() => _isLoadingRelated = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final product = widget.product;
    final cartProvider = context.watch<CartProvider>();
    final catalogProvider = context.watch<CatalogProvider>();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const KMartLogo(fontSize: 20, showTagline: false),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SearchScreen()),
              );
            },
          ),
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_cart_outlined),
                onPressed: () {
                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  MainNavigationShell.switchTab(context, 2);
                },
              ),
              if (cartProvider.itemCount > 0)
                Positioned(
                  top: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.primaryRed,
                      shape: BoxShape.circle,
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      '${cartProvider.itemCount}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Breadcrumbs
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Home  >  ${product.categoryName}  >  ${product.name}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            // Product Hero Image Card
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              height: 280,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: KMartNetworkImage(
                    imageUrl: product.imageUrl,
                    fit: BoxFit.contain,
                    showLoadingIndicator: true,
                    loadingSize: 28,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Product Details Block
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navyDark,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.weightUnit,
                    style: const TextStyle(
                      fontSize: 15,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Feature highlight badges
                  Row(
                    children: [
                      _buildFeaturePill(Icons.eco_outlined, '100% Quality'),
                      const SizedBox(width: 8),
                      _buildFeaturePill(
                        Icons.fitness_center_outlined,
                        'Rich Nutrition',
                      ),
                      const SizedBox(width: 8),
                      _buildFeaturePill(
                        Icons.verified_outlined,
                        'Fresh Pack',
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // Price Section
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        CurrencyFormatter.format(product.sellingPrice),
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primaryRed,
                        ),
                      ),
                      if (product.mrp > product.sellingPrice) ...[
                        const SizedBox(width: 8),
                        Text(
                          CurrencyFormatter.format(product.mrp),
                          style: const TextStyle(
                            fontSize: 16,
                            color: AppColors.textMuted,
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.successLight,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${product.discountPercent}% OFF',
                            style: const TextStyle(
                              color: AppColors.successGreen,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const Text(
                    '(Inclusive of all taxes)',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Quantity / Cart Status Row (synced directly with CartProvider; max 25)
                  Builder(
                    builder: (context) {
                      final inCartQty = cartProvider.getQuantity(product.id);
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Text(
                                inCartQty > 0 ? 'Quantity in Cart' : 'Availability',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              if (inCartQty > 0) ...[
                                Container(
                                  decoration: BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(color: AppColors.cardBorder),
                                  ),
                                  child: Row(
                                    children: [
                                      IconButton(
                                        icon: const Icon(Icons.remove, size: 18),
                                        onPressed: () {
                                          cartProvider.updateQuantity(
                                            product.id,
                                            inCartQty - 1,
                                          );
                                        },
                                      ),
                                      Text(
                                        '$inCartQty',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      IconButton(
                                        icon: const Icon(Icons.add, size: 18),
                                        onPressed: () {
                                          final updated = cartProvider.updateQuantity(
                                            product.id,
                                            inCartQty + 1,
                                          );
                                          if (!updated) {
                                            ScaffoldMessenger.of(context)
                                              ..hideCurrentSnackBar()
                                              ..showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'Maximum ${CartProvider.maxQuantityPerProduct} units allowed per item',
                                                  ),
                                                  duration: Duration(seconds: 2),
                                                  behavior: SnackBarBehavior.floating,
                                                ),
                                              );
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                              ],
                              Text(
                                product.inStock ? 'In stock' : 'Out of stock',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: product.inStock
                                      ? AppColors.successGreen
                                      : AppColors.primaryRed,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Maximum purchase • 25 units per item',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Action Buttons: Add to Cart & Buy Now
                          KMartButton(
                            label: inCartQty > 0
                                ? 'Added ($inCartQty) • View Cart'
                                : 'Add to Cart',
                            prefixIcon: Icons.shopping_cart_outlined,
                            onPressed: () async {
                              if (inCartQty > 0) {
                                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                MainNavigationShell.switchTab(context, 2);
                                return;
                              }
                              final added = await StoreCartGuard.addProductSafely(
                                context,
                                product,
                                quantity: 1,
                              );
                              if (!added || !context.mounted) return;
                              final messenger = ScaffoldMessenger.of(context);
                              final navigator = Navigator.of(context);
                              void goToCart() {
                                messenger.hideCurrentSnackBar();
                                navigator.pushAndRemoveUntil(
                                  MaterialPageRoute(
                                    builder: (_) => const MainNavigationShell(initialIndex: 2),
                                  ),
                                  (route) => false,
                                );
                              }

                              messenger.clearSnackBars();
                              messenger.showSnackBar(
                                SnackBar(
                                  padding: EdgeInsets.zero,
                                  backgroundColor: AppColors.navyDark,
                                  behavior: SnackBarBehavior.floating,
                                  duration: const Duration(seconds: 4),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  content: Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: goToCart,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 12,
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Icons.check_circle_rounded,
                                              color: Colors.white,
                                              size: 20,
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Text(
                                                'Added ${product.name} to cart!',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 6,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppColors.primaryRed,
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: const Text(
                                                'VIEW CART',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          KMartButton(
                            label: 'Buy Now',
                            isOutlined: true,
                            onPressed: () {
                              if (inCartQty == 0) {
                                cartProvider.addToCart(product, quantity: 1);
                              }
                              final authProvider = context.read<AuthProvider>();
                              if (!authProvider.isLoggedIn) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please log in with your mobile number to proceed to checkout'),
                                    backgroundColor: AppColors.primaryRed,
                                  ),
                                );
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const LoginScreen(redirectToCheckout: true),
                                  ),
                                );
                              } else {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const CheckoutFlowScreen(),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 24),

                  // Product Description
                  const Text(
                    'Product Description',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navyDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    product.description ??
                        '${product.name} is carefully sourced and processed to give you premium quality for your family every day. Doorstep delivery guaranteed on time.',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Product Specs Table
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildSpecItem(
                          Icons.verified_outlined,
                          'Quality',
                          '100% Assured',
                        ),
                        _buildSpecItem(
                          Icons.scale_outlined,
                          'Weight',
                          product.weightUnit,
                        ),
                        _buildSpecItem(
                          Icons.category_outlined,
                          'Category',
                          product.categoryName,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Customers Also Bought Cross-Sell Section (Shows up to 20 products)
                  Builder(
                    builder: (context) {
                      final fallbackList = _relatedProducts.isNotEmpty
                          ? _relatedProducts.where((p) => p.stockQuantity >= 5 && p.hasImage).toList()
                          : catalogProvider.allProducts
                              .where((p) => p.id != product.id && p.stockQuantity >= 5 && p.hasImage)
                              .take(12)
                              .toList();

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.primaryRed),
                              SizedBox(width: 6),
                              Text(
                                'Customers Also Bought',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.navyDark,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (_isLoadingRelated && fallbackList.isEmpty)
                            SizedBox(
                              height: 320,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: 5,
                                separatorBuilder: (_, __) => const SizedBox(width: 12),
                                itemBuilder: (_, __) => const SkeletonLoader(
                                  width: 160,
                                  height: 320,
                                  borderRadius: 16,
                                ),
                              ),
                            )
                          else if (fallbackList.isNotEmpty)
                            SizedBox(
                              height: 320,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: fallbackList.length,
                                separatorBuilder: (context, index) =>
                                    const SizedBox(width: 12),
                                itemBuilder: (context, index) =>
                                    ProductCard(product: fallbackList[index]),
                              ),
                            )
                          else
                            const Text(
                              'No additional related items found.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textMuted,
                              ),
                            ),
                          const SizedBox(height: 30),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeaturePill(IconData icon, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          children: [
            Icon(icon, size: 20, color: AppColors.navyDark),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecItem(IconData icon, String label, String value) {
    return Column(
      children: [
        Icon(icon, size: 20, color: AppColors.primaryRed),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textMuted,
          ),
        ),
        Text(
          value,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
