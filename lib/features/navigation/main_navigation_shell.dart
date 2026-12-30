import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/orders_provider.dart';
import '../../providers/store_delivery_provider.dart';
import '../../services/app_update_service.dart';
import '../../services/platform_launcher_service.dart';
import '../../services/product_service.dart';
import '../cart/cart_screen.dart';
import '../categories/categories_screen.dart';
import '../home/home_screen.dart';
import '../orders/orders_screen.dart';
import '../profile/profile_screen.dart';

class MainNavigationShell extends StatefulWidget {
  final int initialIndex;

  const MainNavigationShell({super.key, this.initialIndex = 0});

  static void switchTab(BuildContext context, int index) {
    final state = context.findAncestorStateOfType<_MainNavigationShellState>();
    if (state != null) {
      state.setIndex(index);
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => MainNavigationShell(initialIndex: index)),
        (route) => false,
      );
    }
  }

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  late int _currentIndex;
  final List<int> _tabHistory = [];
  String? _initializedCustomerId;
  String? _syncedStoreId;

  void setIndex(int index) {
    if (mounted && index != _currentIndex) {
      setState(() {
        _tabHistory.add(_currentIndex);
        if (_tabHistory.length > 10) {
          _tabHistory.removeAt(0);
        }
        _currentIndex = index;
      });
    }
  }

  final List<Widget> _screens = const [
    HomeScreen(),
    CategoriesScreen(),
    CartScreen(),
    OrdersScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CatalogProvider>().loadCatalog();
        context.read<StoreDeliveryProvider>().loadInitialData();
        // Check for app update and prompt if a new version is available on Play Store
        AppUpdateService.checkAndPromptUpdate(context);
        // Request notification permission for order delivery updates on Android 13+
        PlatformLauncherService.requestNotificationPermission();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncCustomerData();
  }

  void _syncCustomerData() {
    final authProvider = Provider.of<AuthProvider>(context);
    final customer = authProvider.currentCustomer;
    if (customer != null && customer.id != _initializedCustomerId) {
      _initializedCustomerId = customer.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<CartProvider>().initForCustomer(customer.id);
        context.read<StoreDeliveryProvider>().loadCustomerAddresses(
              customer.id,
              customerName: customer.name,
              customerPhone: customer.phone,
            );
        context.read<OrdersProvider>().loadOrders(customer.id);
        context.read<NotificationProvider>().loadForCustomer(customer.id);
      });
    } else if (customer == null && _initializedCustomerId != null) {
      _initializedCustomerId = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<OrdersProvider>().clearOrders();
        context.read<StoreDeliveryProvider>().clearAddresses();
        context.read<CartProvider>().clearCartOnLogout();
        context.read<NotificationProvider>().clearOnLogout();
      });
    }

    // Reload active-store catalog & validate cart stock whenever activeStore changes
    final storeProvider = Provider.of<StoreDeliveryProvider>(context);
    final activeStore = storeProvider.activeStore;
    if (!storeProvider.isLoading && activeStore != null && activeStore.id != _syncedStoreId) {
      final previousStoreId = _syncedStoreId;
      _syncedStoreId = activeStore.id;
      final hideLimit = storeProvider.stockHideLimit;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await context.read<CatalogProvider>().setActiveStore(
              activeStore.id,
              hideLimit: hideLimit,
            );
        if (!mounted) return;
        final cartProvider = context.read<CartProvider>();
        if (cartProvider.items.isNotEmpty) {
          if (cartProvider.lockedStoreId == null) {
            cartProvider.setLockedStoreId(activeStore.id);
          }
          final stockMap = await ProductService().fetchLiveStoreStock(
            cartProvider.items.map((it) => it.product.id).toList(),
            storeId: activeStore.id,
          );
          if (stockMap.isNotEmpty && mounted) {
            final notices = await cartProvider.syncStoreInventory(
              stockMap,
              hideLimit: hideLimit,
            );
            if (notices.isNotEmpty && previousStoreId != null && mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Cart updated for ${activeStore.name}: ${notices.take(2).join(', ')}',
                  ),
                  backgroundColor: AppColors.navyDark,
                  duration: const Duration(seconds: 4),
                ),
              );
            }
          }
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final cartProvider = context.watch<CartProvider>();
    final cartCount = cartProvider.itemCount;

    return PopScope(
      canPop: _currentIndex == 0 && _tabHistory.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_tabHistory.isNotEmpty) {
          setState(() => _currentIndex = _tabHistory.removeLast());
        } else if (_currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: _screens,
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: const Border(top: BorderSide(color: AppColors.cardBorder, width: 1)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: setIndex,
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: AppColors.primaryRed,
          unselectedItemColor: AppColors.textMuted,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11),
          elevation: 0,
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.grid_view_outlined),
              activeIcon: Icon(Icons.grid_view_rounded),
              label: 'Categories',
            ),
            BottomNavigationBarItem(
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.shopping_cart_outlined),
                  if (cartCount > 0)
                    Positioned(
                      top: -4,
                      right: -8,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: AppColors.primaryRed,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          '$cartCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              activeIcon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.shopping_cart_rounded),
                  if (cartCount > 0)
                    Positioned(
                      top: -4,
                      right: -8,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: AppColors.primaryRed,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 16,
                          minHeight: 16,
                        ),
                        child: Text(
                          '$cartCount',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                ],
              ),
              label: 'Cart',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.receipt_long_outlined),
              activeIcon: Icon(Icons.receipt_long_rounded),
              label: 'Orders',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.person_outline_rounded),
              activeIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
      ),
    );
  }
}
