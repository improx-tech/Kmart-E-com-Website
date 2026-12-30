import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/cart_item_model.dart';
import '../models/product_model.dart';

import '../services/cart_service.dart';
import '../services/delivery_service.dart';

class CartProvider with ChangeNotifier {
  static const String _localCartKey = 'kmart_local_cart_items_v1';
  final CartService _cartService = CartService();

  List<CartItemModel> _items = [];
  String? _dbCartId;
  String? _activeCustomerId;
  String? _lockedStoreId;
  bool _isLoading = false;
  int _completedDeliveriesCount = 0;

  String? get lockedStoreId => _items.isEmpty ? null : _lockedStoreId;

  void setLockedStoreId(String? storeId) {
    _lockedStoreId = (storeId != null && storeId.trim().isNotEmpty) ? storeId.trim() : null;
  }

  String _storageKeyFor(String? customerId) {
    if (customerId != null && customerId.trim().isNotEmpty) {
      return 'kmart_cart_cust_${customerId.trim()}';
    }
    return _localCartKey;
  }

  CartProvider() {
    _loadLocalCart();
  }

  Future<void> _loadLocalCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cachedUser = prefs.getString('kmart_cached_customer');
      if (cachedUser != null && cachedUser.trim().isNotEmpty) {
        try {
          final decodedCust = jsonDecode(cachedUser);
          if (decodedCust is Map && decodedCust['id'] != null) {
            final custId = decodedCust['id'].toString().trim();
            if (custId.isNotEmpty) {
              _activeCustomerId = custId;
            }
          }
        } catch (_) {}
      }

      final key = _storageKeyFor(_activeCustomerId);
      final savedJson = prefs.getString(key);
      if (savedJson != null && savedJson.trim().isNotEmpty) {
        final List decoded = jsonDecode(savedJson);
        final loaded = decoded
            .map((item) => CartItemModel.fromJson(Map<String, dynamic>.from(item)))
            .where((item) => item.product.id.trim().isNotEmpty)
            .toList();
        if (loaded.isNotEmpty && _items.isEmpty) {
          _items = loaded;
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('[CartProvider] _loadLocalCart error: $e');
    }
  }

  Future<void> _saveLocalCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = _items.map((it) => it.toJson()).toList();
      await prefs.setString(_storageKeyFor(_activeCustomerId), jsonEncode(list));
    } catch (e) {
      debugPrint('[CartProvider] _saveLocalCart error: $e');
    }
  }

  List<CartItemModel> get items => _items;
  int get itemCount => _items.fold(0, (sum, it) => sum + it.quantity);
  bool get isEmpty => _items.isEmpty;
  bool get isLoading => _isLoading;

  /// Handling Fee and Platform Fee (both default to 0.0)
  double get handlingFee => DeliveryPricingService.handlingFee;
  double get platformFee => DeliveryPricingService.platformFee;

  /// Number of completed deliveries for promotion tracking
  int get completedDeliveriesCount => _completedDeliveriesCount;

  void setCompletedDeliveriesCount(int count) {
    _completedDeliveriesCount = count;
    notifyListeners();
  }

  /// Whether customer qualifies for the first 3 free deliveries
  bool isEligibleForFreeDelivery([int? count]) {
    final effective = count ?? _completedDeliveriesCount;
    return effective < 3;
  }

  /// Subtotal (sum of selling prices)
  double get itemTotal => _items.fold(0.0, (sum, it) => sum + it.lineTotal);

  /// MRP Total
  double get mrpTotal => _items.fold(0.0, (sum, it) => sum + it.lineMrpTotal);

  /// Total product discount saved
  double get totalSavings => (mrpTotal - itemTotal) > 0 ? (mrpTotal - itemTotal) : 0.0;

  /// Calculate Delivery Fee using centralized DeliveryPricingService
  double calculateDeliveryFee({
    bool isPickup = false,
    int? pastDeliveries,
    int freeDeliveryOrderCount = 3,
  }) {
    if (isEmpty) return 0.0;
    return DeliveryPricingService.calculateDeliveryFee(
      subtotal: itemTotal,
      isPickup: isPickup,
      pastEligibleDeliveries: pastDeliveries ?? _completedDeliveriesCount,
      freeDeliveryOrderCount: freeDeliveryOrderCount,
    );
  }

  /// Grand total: Subtotal + Delivery + Handling + Platform (Coupons removed)
  double calculateGrandTotal({
    bool isPickup = false,
    int? pastDeliveries,
    int freeDeliveryOrderCount = 3,
  }) {
    if (isEmpty) return 0.0;
    final delFee = calculateDeliveryFee(
      isPickup: isPickup,
      pastDeliveries: pastDeliveries,
      freeDeliveryOrderCount: freeDeliveryOrderCount,
    );
    return DeliveryPricingService.calculatePayableTotal(
      subtotal: itemTotal,
      deliveryFee: delFee,
      productDiscounts: 0.0,
      handling: handlingFee,
      platform: platformFee,
    );
  }

  int getQuantity(String productId) {
    final cleanId = productId.trim();
    if (cleanId.isEmpty) return 0;
    final index = _items.indexWhere((i) => i.product.id.trim() == cleanId);
    return index >= 0 ? _items[index].quantity : 0;
  }

  Future<void> initForCustomer(String customerId) async {
    if (customerId.isEmpty) return;

    // Only carry over items added while strictly browsing as a guest
    final List<CartItemModel> guestItems = _activeCustomerId == null
        ? List<CartItemModel>.from(_items)
        : <CartItemModel>[];

    _activeCustomerId = customerId;
    _dbCartId = null;
    _items = [];
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      // Restore this specific customer's locally cached items first
      final savedCustJson = prefs.getString(_storageKeyFor(customerId));
      if (savedCustJson != null && savedCustJson.trim().isNotEmpty) {
        final List decoded = jsonDecode(savedCustJson);
        _items = decoded
            .map((item) => CartItemModel.fromJson(Map<String, dynamic>.from(item)))
            .where((item) => item.product.id.trim().isNotEmpty)
            .toList();
      }

      // Merge any pre-login guest items once and clear guest storage so they never leak to another user
      if (guestItems.isNotEmpty) {
        for (final guestItem in guestItems) {
          final idx = _items.indexWhere(
            (it) => it.product.id.trim() == guestItem.product.id.trim(),
          );
          if (idx < 0) {
            _items.add(guestItem);
          }
        }
        await prefs.remove(_localCartKey);
      }

      _dbCartId = await _cartService.getOrCreateCartId(customerId);
      if (_dbCartId != null) {
        final dbItems = await _cartService.loadCartItems(_dbCartId!);
        if (dbItems.isNotEmpty) {
          for (final dbItem in dbItems) {
            final idx = _items.indexWhere(
              (it) => it.product.id.trim() == dbItem.product.id.trim(),
            );
            if (idx < 0) {
              _items.add(dbItem);
            }
          }
        }
        // Sync customer's items back to their own DB cart
        for (final item in _items) {
          _syncDb(item.product.id, item.quantity);
        }
        await _saveLocalCart();
      }
    } catch (e) {
      debugPrint('[CartProvider] initForCustomer error: $e');
    }

    _isLoading = false;
    notifyListeners();
  }

  static const int maxQuantityPerProduct = 25;

  /// Returns true if added/incremented, false if item is already at the 25-unit limit.
  bool addToCart(ProductModel product, {int quantity = 1, String? storeId}) {
    final cleanId = product.id.trim();
    if (storeId != null && storeId.trim().isNotEmpty) {
      _lockedStoreId ??= storeId.trim();
    }
    final index = _items.indexWhere((i) => i.product.id.trim() == cleanId);
    if (index >= 0) {
      if (_items[index].quantity >= maxQuantityPerProduct) {
        return false;
      }
      final nextQty = (_items[index].quantity + quantity).clamp(1, maxQuantityPerProduct);
      _items[index].quantity = nextQty;
    } else {
      final safeQty = quantity.clamp(1, maxQuantityPerProduct);
      _items.add(CartItemModel(product: product, quantity: safeQty));
    }
    _syncDb(cleanId, getQuantity(cleanId));
    _saveLocalCart();
    notifyListeners();
    return true;
  }

  /// Returns true if updated/removed, false if already at the 25-unit limit.
  bool updateQuantity(String productId, int newQuantity) {
    final cleanId = productId.trim();
    final index = _items.indexWhere((i) => i.product.id.trim() == cleanId);
    if (index >= 0) {
      if (newQuantity <= 0) {
        _items.removeAt(index);
        if (_items.isEmpty) _lockedStoreId = null;
        _syncDb(cleanId, 0);
        _saveLocalCart();
        notifyListeners();
        return true;
      }
      if (newQuantity > maxQuantityPerProduct && _items[index].quantity >= maxQuantityPerProduct) {
        return false;
      }
      final clampedQty = newQuantity.clamp(1, maxQuantityPerProduct);
      _items[index].quantity = clampedQty;
      _syncDb(cleanId, clampedQty);
      _saveLocalCart();
      notifyListeners();
      return true;
    }
    return false;
  }

  void removeFromCart(String productId) {
    final cleanId = productId.trim();
    _items.removeWhere((i) => i.product.id.trim() == cleanId);
    if (_items.isEmpty) _lockedStoreId = null;
    _syncDb(cleanId, 0);
    _saveLocalCart();
    notifyListeners();
  }

  void clearCart() {
    _items.clear();
    _lockedStoreId = null;
    _saveLocalCart();
    if (_dbCartId != null) {
      _cartService.clearCart(_dbCartId!);
    }
    notifyListeners();
  }

  Future<void> clearCartOnLogout() async {
    final wasAuthenticatedSession = _activeCustomerId != null && _activeCustomerId!.isNotEmpty;
    _dbCartId = null;
    _activeCustomerId = null;
    _lockedStoreId = null;
    _completedDeliveriesCount = 0;

    if (wasAuthenticatedSession) {
      // Clear authenticated account's private cart from active state & guest cache so it never leaks to another user
      _items.clear();
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_localCartKey);
      } catch (_) {}
    } else {
      // Retain pure guest cart items when not switching out of an authenticated user session
      await _saveLocalCart();
    }
    notifyListeners();
  }

  Future<List<String>> syncLivePrices(Map<String, double> livePrices) async {
    if (livePrices.isEmpty || _items.isEmpty) return [];
    final List<String> changes = [];

    for (int i = 0; i < _items.length; i++) {
      final item = _items[i];
      final cleanId = item.product.id.trim();
      final livePrice = livePrices[cleanId];
      if (livePrice != null && (livePrice - item.product.sellingPrice).abs() > 0.01) {
        final oldPrice = item.product.sellingPrice;
        final updatedProduct = item.product.copyWith(sellingPrice: livePrice);
        _items[i] = CartItemModel(
          product: updatedProduct,
          quantity: item.quantity,
        );
        changes.add(
          '${item.product.name}: ₹${oldPrice.toStringAsFixed(oldPrice % 1 == 0 ? 0 : 2)} → ₹${livePrice.toStringAsFixed(livePrice % 1 == 0 ? 0 : 2)}',
        );
      }
    }

    if (changes.isNotEmpty) {
      await _saveLocalCart();
      notifyListeners();
    }
    return changes;
  }

  /// Validates every cart item strictly against the active store's live inventory & hideLimit.
  /// Removes items not stocked above [hideLimit] in the active store and clamps quantities to stock.
  Future<List<String>> syncStoreInventory(
    Map<String, int> storeStock, {
    int hideLimit = 4,
  }) async {
    if (_items.isEmpty) return [];
    final List<String> notices = [];
    final List<CartItemModel> updated = [];

    for (final item in _items) {
      final cleanId = item.product.id.trim();
      final available = storeStock[cleanId] ?? 0;

      if (available <= hideLimit) {
        notices.add('${item.product.name} (out of stock at selected store)');
        _syncDb(cleanId, 0);
      } else if (item.quantity > available) {
        final clamped = available.clamp(1, maxQuantityPerProduct);
        updated.add(
          CartItemModel(
            product: item.product.copyWith(stockQuantity: available),
            quantity: clamped,
          ),
        );
        notices.add('${item.product.name} (adjusted to $clamped available)');
        _syncDb(cleanId, clamped);
      } else {
        updated.add(
          CartItemModel(
            product: item.product.copyWith(stockQuantity: available),
            quantity: item.quantity,
          ),
        );
      }
    }

    if (notices.isNotEmpty || updated.length != _items.length) {
      _items = updated;
      await _saveLocalCart();
      notifyListeners();
    } else {
      _items = updated;
    }
    return notices;
  }

  void _syncDb(String productId, int qty) async {
    if (_dbCartId != null && productId.trim().isNotEmpty) {
      try {
        await _cartService.syncCartItem(_dbCartId!, productId.trim(), qty);
      } catch (e) {
        debugPrint('[CartProvider] _syncDb error: $e');
      }
    }
  }
}