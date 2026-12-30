import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../theme/app_colors.dart';
import '../../features/location/location_selector_sheet.dart';
import '../../models/address_model.dart';
import '../../models/product_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/store_delivery_provider.dart';

class StoreCartGuard {
  /// Ensures a customer has confirmed a delivery address before adding the first item to Cart.
  /// Returns `true` only when safe to add [product] for the currently active store.
  static Future<bool> addProductSafely(
    BuildContext context,
    ProductModel product, {
    int quantity = 1,
  }) async {
    final storeProvider = context.read<StoreDeliveryProvider>();
    final cartProvider = context.read<CartProvider>();
    final catalogProvider = context.read<CatalogProvider>();

    if (!storeProvider.hasConfirmedLocation) {
      final previousStoreId = storeProvider.activeStore?.id ?? catalogProvider.activeStoreId;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Please select your delivery address first so we show items from your store.'),
            backgroundColor: AppColors.navyDark,
            duration: Duration(seconds: 3),
          ),
        );

      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => const LocationSelectorSheet(),
      );

      if (!context.mounted) return false;
      final confirmed = storeProvider.hasConfirmedLocation;
      if (!confirmed) return false;

      final newStoreId = storeProvider.activeStore?.id ?? catalogProvider.activeStoreId;
      if (newStoreId != previousStoreId) {
        // Store changed after selecting location: catalog reloads for the new store
        return false;
      }
    }

    final activeStoreId = storeProvider.activeStore?.id ?? catalogProvider.activeStoreId;
    if (product.stockQuantity <= catalogProvider.hideLimit) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This product is currently unavailable at your selected store.'),
          backgroundColor: AppColors.primaryRed,
        ),
      );
      return false;
    }

    final added = cartProvider.addToCart(
      product,
      quantity: quantity,
      storeId: activeStoreId,
    );
    return added;
  }

  /// Checks whether switching to [targetAddress] changes the store while Cart is non-empty.
  /// Returns `true` if allowed or user chose to clear cart and switch; `false` if kept locked.
  static Future<bool> confirmStoreSwitchIfNeeded(
    BuildContext context,
    AddressModel targetAddress, {
    bool selectImmediately = true,
  }) async {
    final storeProvider = context.read<StoreDeliveryProvider>();
    final cartProvider = context.read<CartProvider>();

    final lockedStoreId = cartProvider.lockedStoreId ?? storeProvider.activeStore?.id;
    final targetStore = storeProvider.previewStoreForAddress(targetAddress);

    if (cartProvider.items.isNotEmpty &&
        lockedStoreId != null &&
        targetStore != null &&
        targetStore.id != lockedStoreId) {
      final currentStoreName = storeProvider.stores
              .where((s) => s.id == lockedStoreId)
              .map((s) => s.name)
              .firstOrNull ??
          storeProvider.activeStore?.name ??
          'current store';

      final shouldClearAndSwitch = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.store_mall_directory_rounded, color: AppColors.primaryRed),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Complete Order or Clear Cart',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Text(
            'Your cart currently has items from $currentStoreName. '
            'You cannot switch to a ${targetStore.name} address until your order is completed or your cart is cleared.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text('Keep $currentStoreName Cart'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryRed,
                foregroundColor: Colors.white,
              ),
              child: const Text('Clear Cart & Switch'),
            ),
          ],
        ),
      );

      if (shouldClearAndSwitch != true || !context.mounted) {
        return false;
      }
      cartProvider.clearCart();
    }

    if (selectImmediately && context.mounted) {
      storeProvider.selectAddress(targetAddress);
    }
    return true;
  }
}
