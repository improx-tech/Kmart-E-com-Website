import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/store_guard.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/kmart_button.dart';
import '../../widgets/kmart_network_image.dart';
import '../auth/login_screen.dart';
import '../checkout/checkout_flow_screen.dart';
import '../location/location_selector_sheet.dart';
import '../navigation/main_navigation_shell.dart';
import '../products/product_details_screen.dart';
import '../../providers/orders_provider.dart';
import '../../providers/store_delivery_provider.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final ScrollController _scrollController = ScrollController();
  List<ProductModel> _cachedSuggestions = [];
  int _lastCatalogCountForSuggestions = -1;
  String _lastStoreIdForSuggestions = '';

  List<ProductModel> _getStableSuggestions(
    CatalogProvider catalogProvider,
    CartProvider cartProvider,
  ) {
    final all = catalogProvider.allProducts;
    final storeId = catalogProvider.activeStoreId;
    final hideLimit = catalogProvider.hideLimit;
    if (_cachedSuggestions.isEmpty ||
        _lastCatalogCountForSuggestions != all.length ||
        _lastStoreIdForSuggestions != storeId) {
      _lastCatalogCountForSuggestions = all.length;
      _lastStoreIdForSuggestions = storeId;
      final cartIds = cartProvider.items.map((e) => e.product.id.trim()).toSet();
      final cartCatSlugs = cartProvider.items.map((e) => e.product.categorySlug).toSet();
      final candidates = all
          .where((p) => p.stockQuantity > hideLimit && p.hasImage && !cartIds.contains(p.id.trim()))
          .toList();
      candidates.sort((a, b) {
        final aSameCat = cartCatSlugs.contains(a.categorySlug) ? 1 : 0;
        final bSameCat = cartCatSlugs.contains(b.categorySlug) ? 1 : 0;
        if (aSameCat != bSameCat) return bSameCat.compareTo(aSameCat);
        return b.effectiveDiscountPercent.compareTo(a.effectiveDiscountPercent);
      });
      _cachedSuggestions = candidates.take(10).toList();
    }
    return _cachedSuggestions;
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final authCust = context.read<AuthProvider>().currentCustomer;
        if (authCust != null) {
          final ordersProvider = context.read<OrdersProvider>();
          if (ordersProvider.orders.isEmpty) {
            ordersProvider.loadOrders(authCust.id).then((_) {
              if (mounted) {
                context.read<CartProvider>().setCompletedDeliveriesCount(
                  ordersProvider.completedDeliveriesCount,
                );
              }
            });
          } else {
            context.read<CartProvider>().setCompletedDeliveriesCount(
              ordersProvider.completedDeliveriesCount,
            );
          }
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = context.watch<CartProvider>();
    final ordersProvider = context.watch<OrdersProvider>();
    final pastDeliveries = ordersProvider.completedDeliveriesCount;

    if (cartProvider.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Cart')),
        body: EmptyStateView(
          title: 'Your cart is empty',
          message: 'Explore our wide range of groceries and essentials!',
          buttonText: 'Start Shopping',
          onButtonPressed: () {
            if (Navigator.of(context).canPop()) {
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
            MainNavigationShell.switchTab(context, 0);
          },
        ),
      );
    }

    final delFee = cartProvider.calculateDeliveryFee(pastDeliveries: pastDeliveries);
    final totalAmount = cartProvider.calculateGrandTotal(pastDeliveries: pastDeliveries);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'My Cart',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: AppColors.navyDark,
              ),
            ),
            Text(
              '${cartProvider.itemCount} items in your cart',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(
              Icons.delete_outline_rounded,
              size: 18,
              color: AppColors.primaryRed,
            ),
            label: const Text(
              'Clear Cart',
              style: TextStyle(
                color: AppColors.primaryRed,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
            onPressed: () {
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: const Text('Clear Cart?'),
                  content: const Text(
                    'Are you sure you want to remove all items from your cart?',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        cartProvider.clearCart();
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryRed,
                      ),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        key: const PageStorageKey('cart_scroll'),
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Cart Items List
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cartProvider.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final cartItem = cartProvider.items[index];
                final product = cartItem.product;

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Image
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 68,
                          height: 68,
                          color: AppColors.background,
                          child: KMartNetworkImage(
                            imageUrl: product.imageUrl,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),

                      // Details
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              product.weightUnit,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              CurrencyFormatter.format(
                                product.sellingPrice,
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navyDark,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Stepper + Trash
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: AppColors.textMuted,
                            ),
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              cartProvider.removeFromCart(product.id);
                            },
                          ),
                          const SizedBox(height: 8),
                          Container(
                            height: 32,
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            child: Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove, size: 14),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  onPressed: () {
                                    cartProvider.updateQuantity(
                                      product.id,
                                      cartItem.quantity - 1,
                                    );
                                  },
                                ),
                                Text(
                                  '${cartItem.quantity}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add, size: 14),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 28,
                                    minHeight: 28,
                                  ),
                                  onPressed: () {
                                    final updated = cartProvider.updateQuantity(
                                      product.id,
                                      cartItem.quantity + 1,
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
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 16),

            // Bill Details Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Bill Details',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navyDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildBillRow(
                    'Item Total (${cartProvider.itemCount} items)',
                    CurrencyFormatter.format(cartProvider.itemTotal),
                  ),
                  const SizedBox(height: 8),
                  _buildBillRow(
                    'Delivery Fee',
                    delFee == 0 ? 'FREE' : CurrencyFormatter.format(delFee),
                    valueColor: delFee == 0 ? AppColors.successGreen : null,
                  ),
                  const SizedBox(height: 8),
                  _buildBillRow(
                    'Handling Fee',
                    CurrencyFormatter.format(cartProvider.handlingFee),
                  ),
                  const SizedBox(height: 8),
                  _buildBillRow(
                    'Platform Fee',
                    CurrencyFormatter.format(cartProvider.platformFee),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 10),
                    child: Divider(),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total Amount',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: AppColors.navyDark,
                        ),
                      ),
                      Text(
                        CurrencyFormatter.format(totalAmount),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primaryRed,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Minimum Order Banner
            if (cartProvider.itemTotal < 500)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warningLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.warningOrange.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline_rounded, color: AppColors.warningOrange),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Minimum order value is ₹500. Add items worth ${CurrencyFormatter.format(500 - cartProvider.itemTotal)} more to proceed.',
                        style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
              ),

            // Delivery Location Banner
            Consumer<StoreDeliveryProvider>(
              builder: (context, storeProvider, _) {
                final addr = storeProvider.selectedAddress;
                final addressText = addr != null
                    ? '${addr.line1}, ${addr.city}'
                    : 'Baramati, Maharashtra';

                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.navyLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: AppColors.navyDark,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Delivery Location',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              addressText,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.navyDark,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => const LocationSelectorSheet(),
                          );
                        },
                        child: const Text(
                          'Change',
                          style: TextStyle(
                            color: AppColors.primaryRed,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            // Customers Also Bought Cross-Sell Strip (stable list, never reloads/shifts on +Add)
            Consumer<CatalogProvider>(
              builder: (context, catalogProvider, _) {
                final suggestions = _getStableSuggestions(catalogProvider, cartProvider);
                if (suggestions.isEmpty) return const SizedBox.shrink();

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 18),
                    const Row(
                      children: [
                        Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.primaryRed),
                        SizedBox(width: 6),
                        Text(
                          'Customers Also Bought',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: AppColors.navyDark,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 194,
                      child: ListView.separated(
                        key: const PageStorageKey('cart_cross_sell'),
                        scrollDirection: Axis.horizontal,
                        itemCount: suggestions.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (context, index) => _buildCrossSellCard(
                          context,
                          suggestions[index],
                          cartProvider,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'TOTAL',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textMuted,
                    ),
                  ),
                  Text(
                    CurrencyFormatter.format(totalAmount),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.primaryRed,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 16),
              Expanded(
                child: KMartButton(
                  label: 'Proceed to Checkout',
                  suffixIcon: Icons.arrow_forward_rounded,
                  onPressed: cartProvider.itemTotal < 500
                      ? null
                      : () {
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCrossSellCard(
    BuildContext context,
    ProductModel product,
    CartProvider cartProvider,
  ) {
    return Container(
      width: 140,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ProductDetailsScreen(product: product),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  height: 76,
                  width: double.infinity,
                  color: AppColors.background,
                  child: KMartNetworkImage(
                    imageUrl: product.imageUrl,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  height: 1.2,
                ),
              ),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    CurrencyFormatter.format(product.sellingPrice),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: AppColors.navyDark,
                    ),
                  ),
                  Builder(
                    builder: (context) {
                      final inCartQty = cartProvider.getQuantity(product.id);
                      if (inCartQty > 0) {
                        return Container(
                          height: 28,
                          decoration: BoxDecoration(
                            color: AppColors.primaryRed,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: () => cartProvider.updateQuantity(
                                  product.id,
                                  inCartQty - 1,
                                ),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                  child: Icon(Icons.remove, size: 13, color: Colors.white),
                                ),
                              ),
                              Text(
                                '$inCartQty',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              InkWell(
                                onTap: () {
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
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                  child: Icon(Icons.add, size: 13, color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return SizedBox(
                        height: 28,
                        child: OutlinedButton(
                          onPressed: () async {
                            final added = await StoreCartGuard.addProductSafely(context, product);
                            if (!added && context.mounted && cartProvider.getQuantity(product.id) >= CartProvider.maxQuantityPerProduct) {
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
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryRed,
                            side: const BorderSide(color: AppColors.primaryRed),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            '+ Add',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBillRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: valueColor ?? AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}
