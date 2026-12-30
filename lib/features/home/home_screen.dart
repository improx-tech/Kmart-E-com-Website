import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/theme/app_colors.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/catalog_provider.dart';
import '../../providers/store_delivery_provider.dart';
import '../../widgets/kmart_logo.dart';
import '../../widgets/kmart_network_image.dart';
import '../../widgets/skeleton_loader.dart';
import '../../widgets/need_help_faq_sheet.dart';
import '../categories/categories_screen.dart';
import '../location/location_selector_sheet.dart';
import '../products/product_card.dart';
import '../search/search_screen.dart';
import '../auth/login_screen.dart';
import '../../providers/notification_provider.dart';
import '../navigation/main_navigation_shell.dart';
import '../notifications/notifications_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final PageController _bannerController;
  Timer? _bannerTimer;
  int _currentBannerIndex = 0;
  static const int _virtualPageMultiplier = 1000;
  late int _initialPage;

  static final List<Map<String, dynamic>> _bannerItems = [
    {
      'title': 'Fresh Essentials',
      'image': 'assets/images/banner_fresh_essentials.jpg',
      'keywords': ['grocer', 'essential', 'dairy'],
    },
    {
      'title': 'Pure Kitchen Staples',
      'image': 'assets/images/banner_kitchen_staples.jpg',
      'keywords': ['grocer', 'staple', 'rice', 'atta', 'spice'],
    },
    {
      'title': 'Tasty Snacks & Traditional Sweets',
      'image': 'assets/images/banner_tasty_snacks.jpg',
      'keywords': ['snack', 'sweet', 'beverage', 'tea'],
    },
    {
      'title': 'Home & Personal Care',
      'image': 'assets/images/banner_home_care.jpg',
      'keywords': ['personal', 'home', 'household', 'clean'],
    },
  ];

  @override
  void initState() {
    super.initState();
    final count = _bannerItems.length;
    _initialPage = count > 1 ? (count * _virtualPageMultiplier) ~/ 2 : 0;
    if (count > 1 && _initialPage % count != 0) {
      _initialPage -= (_initialPage % count);
    }
    _currentBannerIndex = 0;
    _bannerController = PageController(initialPage: _initialPage);
    _startBannerTimer();
  }

  void _startBannerTimer() {
    _bannerTimer?.cancel();
    if (_bannerItems.length <= 1) return;
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (!mounted) return;
      if (_bannerController.hasClients) {
        _bannerController.nextPage(
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeInOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _bannerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final catalogProvider = context.watch<CatalogProvider>();
    final storeProvider = context.watch<StoreDeliveryProvider>();
    final authProvider = context.watch<AuthProvider>();

    // Hide Fruits and Vegetables categories from Home Page category section
    final homeCategories = catalogProvider.categories.where((cat) {
      final nameLower = cat.name.toLowerCase();
      final slugLower = cat.slug.toLowerCase();
      final isFruits = nameLower.contains('fruit') || slugLower.contains('fruit');
      final isVeg = nameLower.contains('veg') || slugLower.contains('veg');
      return !isFruits && !isVeg;
    }).toList();
    final currentAddress = storeProvider.selectedAddress;

    // Distinct product selection for All Products section:
    // Exclude items already shown in Top Deals and Popular Products when enough distinct products exist.
    final topDealIds = catalogProvider.topDealProducts.map((p) => p.id).toSet();
    final popularIds = catalogProvider.popularProducts.map((p) => p.id).toSet();
    final featuredIds = {...topDealIds, ...popularIds};
    final List<ProductModel> displayAllProducts;
    if (catalogProvider.selectedCategorySlug == 'all' &&
        catalogProvider.sortOption == ProductSortOption.relevance &&
        catalogProvider.filteredProducts.length > featuredIds.length) {
      final distinct = catalogProvider.filteredProducts.where((p) => !featuredIds.contains(p.id)).toList();
      displayAllProducts = distinct.isNotEmpty ? distinct : catalogProvider.filteredProducts;
    } else {
      displayAllProducts = catalogProvider.filteredProducts;
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        toolbarHeight: 70,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const KMartLogo(fontSize: 26, showTagline: false),
            const SizedBox(height: 2),
            if (authProvider.isLoggedIn)
              InkWell(
                onTap: () {
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => const LocationSelectorSheet(),
                  );
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_on,
                      size: 14,
                      color: AppColors.primaryRed,
                    ),
                    const SizedBox(width: 4),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: MediaQuery.of(context).size.width * 0.52,
                      ),
                      child: Text(
                        currentAddress != null
                            ? '${currentAddress.label} - ${currentAddress.line1}, ${currentAddress.city}'
                            : 'Select Delivery Location',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              )
            else
              GestureDetector(
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.location_on,
                      size: 14,
                      color: AppColors.primaryRed,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Login to select address',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        actions: [
          Consumer<NotificationProvider>(
            builder: (context, notifProvider, _) {
              final unread = notifProvider.unreadCount;
              return Stack(
                alignment: Alignment.center,
                children: [
                  IconButton(
                    icon: Icon(
                      unread > 0
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      color: unread > 0 ? AppColors.primaryRed : AppColors.navyDark,
                    ),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const NotificationsScreen(),
                        ),
                      );
                    },
                  ),
                  if (authProvider.isLoggedIn && unread > 0)
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: const BoxDecoration(
                          color: AppColors.primaryRed,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                        child: Text(
                          '$unread',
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
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: GestureDetector(
              onTap: () {
                MainNavigationShell.switchTab(context, 4);
              },
              child: CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.navyLight,
                child: Text(
                  (authProvider.currentCustomer?.name?.isNotEmpty == true)
                      ? authProvider.currentCustomer!.name!.substring(0, 1).toUpperCase()
                      : 'K',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navyDark,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          await catalogProvider.loadCatalog(forceRefresh: true);
          await storeProvider.loadInitialData();
        },
        color: AppColors.primaryRed,
        child: NotificationListener<ScrollNotification>(
          onNotification: (ScrollNotification scrollInfo) {
            if (scrollInfo.metrics.axis == Axis.vertical &&
                !catalogProvider.isLoading &&
                !catalogProvider.isCategoryLoading &&
                !catalogProvider.isFetchingMore &&
                catalogProvider.hasMoreForCategorySlug(catalogProvider.selectedCategorySlug) &&
                catalogProvider.searchQuery.isEmpty &&
                scrollInfo.metrics.extentAfter < 600) {
              catalogProvider.loadMoreProducts(
                storeId: storeProvider.activeStore?.id,
                categorySlug: catalogProvider.selectedCategorySlug,
              );
            }
            return false;
          },
          child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // Sticky Search Bar Header (QR removed, pinned while scrolling)
            SliverPersistentHeader(
              pinned: true,
              delegate: _StickySearchBarDelegate(
                child: Container(
                  color: AppColors.background,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const SearchScreen()),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.cardBorder),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.search_rounded,
                            color: AppColors.textSecondary,
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Search for products, brands and more...',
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
                ),
              ),
            ),

            // Scrollable Content
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 8),

                    // Automatic Scrolling Daily Essentials Banner Carousel
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final width = constraints.maxWidth;
                          final height = width > 600
                              ? (width / 3.72).clamp(165.0, 225.0)
                              : (width / 2.55).clamp(132.0, 172.0);

                          return Column(
                            children: [
                              SizedBox(
                                height: height,
                                width: double.infinity,
                                child: NotificationListener<ScrollNotification>(
                                  onNotification: (notification) {
                                    if (notification is ScrollStartNotification) {
                                      _bannerTimer?.cancel();
                                    } else if (notification is ScrollEndNotification) {
                                      _startBannerTimer();
                                    }
                                    return false;
                                  },
                                  child: PageView.builder(
                                    controller: _bannerController,
                                    itemCount: _bannerItems.length > 1
                                        ? _bannerItems.length * _virtualPageMultiplier
                                        : _bannerItems.length,
                                    onPageChanged: (index) {
                                      setState(() {
                                        _currentBannerIndex = index % _bannerItems.length;
                                      });
                                    },
                                    itemBuilder: (context, index) {
                                      final item = _bannerItems[index % _bannerItems.length];
                                      final imagePath = item['image'] as String;
                                      final keywords = (item['keywords'] as List<dynamic>?)
                                              ?.map((e) => e.toString().toLowerCase())
                                              .toList() ??
                                          <String>[];

                                      return GestureDetector(
                                        onTap: () {
                                          String? matchedSlug;
                                          for (final cat in homeCategories) {
                                            final slugLower = cat.slug.toLowerCase();
                                            final nameLower = cat.name.toLowerCase();
                                            if (keywords.any((k) => slugLower.contains(k) || nameLower.contains(k))) {
                                              matchedSlug = cat.slug;
                                              break;
                                            }
                                          }
                                          if (matchedSlug != null) {
                                            catalogProvider.selectCategory(matchedSlug);
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => CategoriesScreen(initialCategorySlug: matchedSlug),
                                              ),
                                            );
                                          } else {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) => const CategoriesScreen(),
                                              ),
                                            );
                                          }
                                        },
                                        child: Container(
                                          margin: const EdgeInsets.symmetric(horizontal: 2),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFF6F2EC),
                                            borderRadius: BorderRadius.circular(16),
                                            border: Border.all(color: AppColors.cardBorder),
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppColors.navyDark.withValues(alpha: 0.08),
                                                blurRadius: 8,
                                                offset: const Offset(0, 3),
                                              ),
                                            ],
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: Image.asset(
                                            imagePath,
                                            width: double.infinity,
                                            height: double.infinity,
                                            fit: BoxFit.cover,
                                            alignment: width > 600
                                                ? Alignment.center
                                                : const Alignment(-0.04, 0.0),
                                            errorBuilder: (context, error, stackTrace) => Container(
                                              color: AppColors.navyDark,
                                              child: const Center(
                                                child: Icon(Icons.broken_image_rounded, color: Colors.white54),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              // Banner indicator dots
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: List.generate(_bannerItems.length, (dotIndex) {
                                  final isSelected = _currentBannerIndex == dotIndex;
                                  return AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    margin: const EdgeInsets.symmetric(horizontal: 3),
                                    width: isSelected ? 22 : 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: isSelected ? AppColors.primaryRed : AppColors.cardBorder,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  );
                                }),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Shop by Category Header
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Shop by Category',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navyDark,
                            ),
                          ),
                          TextButton(
                            onPressed: () async {
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const CategoriesScreen(),
                                ),
                              );
                              if (context.mounted) {
                                context.read<CatalogProvider>().selectCategory('all');
                              }
                            },
                            child: const Row(
                              children: [
                                Text(
                                  'View All',
                                  style: TextStyle(
                                    color: AppColors.primaryRed,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                  color: AppColors.primaryRed,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),

                    // Categories — Horizontal Scrolling UI (Req 1)
                    SizedBox(
                      height: 110,
                      child: catalogProvider.isLoading
                          ? ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              itemCount: 6,
                              separatorBuilder: (_, __) => const SizedBox(width: 14),
                              itemBuilder: (_, __) => const SizedBox(
                                width: 72,
                                child: Column(
                                  children: [
                                    SkeletonLoader(
                                      width: 58,
                                      height: 58,
                                      borderRadius: 29,
                                    ),
                                    SizedBox(height: 8),
                                    SkeletonLoader(
                                      width: 54,
                                      height: 12,
                                      borderRadius: 4,
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              itemCount: homeCategories.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 14),
                              itemBuilder: (context, index) {
                                final cat = homeCategories[index];
                                return GestureDetector(
                                  onTap: () async {
                                    catalogProvider.selectCategory(cat.slug);
                                    await Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => CategoriesScreen(
                                          initialCategorySlug: cat.slug,
                                        ),
                                      ),
                                    );
                                    if (context.mounted) {
                                      context.read<CatalogProvider>().selectCategory('all');
                                    }
                                  },
                                  child: SizedBox(
                                    width: 74,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          height: 58,
                                          width: 58,
                                          decoration: BoxDecoration(
                                            color: cat.iconUrl.isNotEmpty
                                                ? Colors.white
                                                : _categoryBgColor(cat.slug),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: cat.iconUrl.isNotEmpty
                                                  ? AppColors.cardBorder
                                                  : _categoryIconColor(cat.slug).withValues(alpha: 0.22),
                                            ),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.03),
                                                blurRadius: 4,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: cat.iconUrl.isNotEmpty
                                              ? ClipOval(
                                                  child: KMartNetworkImage(
                                                    imageUrl: cat.iconUrl,
                                                    fit: BoxFit.cover,
                                                  ),
                                                )
                                              : Icon(
                                                  _categoryIcon(cat.slug),
                                                  color: _categoryIconColor(cat.slug),
                                                  size: 28,
                                                ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          cat.name,
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                            height: 1.15,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    const SizedBox(height: 18),

                    // Top Deals Section (Discounted products from live catalog)
                    if (!catalogProvider.isLoading && catalogProvider.topDealProducts.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          children: [
                            const Text(
                              'Top Deals',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navyDark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.primaryRedLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'BEST SAVINGS',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primaryRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Builder(
                        builder: (context) {
                          final dealItems = catalogProvider.topDealProducts;

                          return SizedBox(
                            height: 326,
                            child: ListView.separated(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              scrollDirection: Axis.horizontal,
                              itemCount: dealItems.length,
                              separatorBuilder: (_, __) => const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                return ProductCard(product: dealItems[index]);
                              },
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 20),
                    ],

                    // Popular Products Section (Req 4: View All removed)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text(
                        'Popular Products',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.navyDark,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Popular Products Horizontal Carousel
                    if (catalogProvider.isLoading)
                      SizedBox(
                        height: 326,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: 4,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (_, __) => const SkeletonLoader(
                            width: 165,
                            height: 326,
                            borderRadius: 16,
                          ),
                        ),
                      )
                    else
                      SizedBox(
                        height: 326,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          scrollDirection: Axis.horizontal,
                          itemCount: catalogProvider.popularProducts.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            return ProductCard(
                              product: catalogProvider.popularProducts[index],
                            );
                          },
                        ),
                      ),
                    const SizedBox(height: 24),

                    // All Products Section Header with Compact Sort Dropdown
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  catalogProvider.selectedCategorySlug == 'all'
                                      ? 'All Products'
                                      : catalogProvider.categories
                                          .firstWhere(
                                            (c) => c.slug == catalogProvider.selectedCategorySlug,
                                            orElse: () => catalogProvider.categories.first,
                                          )
                                          .name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.navyDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Showing ${displayAllProducts.length} items',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildSortDropdown(catalogProvider),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Horizontal Category Chips
                    SizedBox(
                      height: 38,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: homeCategories.length + 1,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final isAll = index == 0;
                          final slug = isAll ? 'all' : homeCategories[index - 1].slug;
                          final name = isAll ? 'All Items' : homeCategories[index - 1].name;
                          final isSelected = catalogProvider.selectedCategorySlug == slug;

                          return ChoiceChip(
                            label: Text(name),
                            selected: isSelected,
                            selectedColor: AppColors.primaryRed,
                            backgroundColor: Colors.white,
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : AppColors.textPrimary,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                              fontSize: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                              side: BorderSide(
                                color: isSelected ? AppColors.primaryRed : AppColors.cardBorder,
                              ),
                            ),
                            onSelected: (_) => catalogProvider.selectCategory(slug),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),

            // Lazy Responsive Product Grid (SliverGrid avoids memory/CPU pressure on large catalogs)
            if (displayAllProducts.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    padding: const EdgeInsets.all(32),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.search_off_rounded,
                          size: 48,
                          color: AppColors.textMuted,
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'No products found in this category',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ElevatedButton(
                          onPressed: () => catalogProvider.selectCategory('all'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryRed,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text('View All Items'),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverLayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.crossAxisExtent - 32;
                  final int columns = width > 900 ? 4 : (width > 550 ? 3 : 2);
                  final cardWidth = (width - ((columns - 1) * 12)) / columns;
                  final childAspectRatio = cardWidth / 324;

                  return SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        childAspectRatio: childAspectRatio,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 14,
                      ),
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          return ProductCard(product: displayAllProducts[index]);
                        },
                        childCount: displayAllProducts.length,
                      ),
                    ),
                  );
                },
              ),

            // Footer: Load More + Trust Badges
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (catalogProvider.isFetchingMore || catalogProvider.isCategoryLoading) ...[
                      const SizedBox(height: 16),
                      const Center(
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primaryRed,
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Loading more products...',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (catalogProvider.hasMoreForCategorySlug(catalogProvider.selectedCategorySlug) &&
                        catalogProvider.searchQuery.isEmpty) ...[
                      const SizedBox(height: 14),
                      Center(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            catalogProvider.loadMoreProducts(
                              storeId: storeProvider.activeStore?.id,
                              categorySlug: catalogProvider.selectedCategorySlug,
                            );
                          },
                          icon: const Icon(Icons.expand_more_rounded, size: 18),
                          label: const Text('Load More Products'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primaryRed,
                            side: const BorderSide(color: AppColors.primaryRed),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),

                    // Trust Badges Grid
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildTrustBadge(
                                Icons.local_shipping_outlined,
                                'Fast Delivery',
                                'Baramati hub',
                              ),
                            ),
                            Expanded(
                              child: _buildTrustBadge(
                                Icons.verified_outlined,
                                'Quality Items',
                                'Trusted brands',
                              ),
                            ),
                            Expanded(
                              child: _buildTrustBadge(
                                Icons.savings_outlined,
                                'Best Prices',
                                'Daily deals',
                              ),
                            ),
                            Expanded(
                              child: GestureDetector(
                                onTap: () => NeedHelpFaqSheet.show(context),
                                child: _buildTrustBadge(
                                  Icons.headset_mic_outlined,
                                  'Need Help?',
                                  'WhatsApp/Call',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        ),
      ),
    );
  }

  String _sortOptionShortLabel(ProductSortOption option) {
    switch (option) {
      case ProductSortOption.relevance:
        return 'Popular';
      case ProductSortOption.priceLowToHigh:
        return 'Low → High';
      case ProductSortOption.priceHighToLow:
        return 'High → Low';
      case ProductSortOption.discount:
        return 'Discount';
    }
  }

  Widget _buildSortDropdown(CatalogProvider catalogProvider) {
    const options = [
      (ProductSortOption.relevance, 'Popular'),
      (ProductSortOption.priceLowToHigh, 'Price: Low → High'),
      (ProductSortOption.priceHighToLow, 'Price: High → Low'),
      (ProductSortOption.discount, 'Best Discount'),
    ];

    return PopupMenuButton<ProductSortOption>(
      initialValue: catalogProvider.sortOption,
      onSelected: (option) => catalogProvider.setSortOption(option),
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      itemBuilder: (context) => options.map((entry) {
        final isSelected = catalogProvider.sortOption == entry.$1;
        return PopupMenuItem<ProductSortOption>(
          value: entry.$1,
          child: Row(
            children: [
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.circle_outlined,
                size: 16,
                color: isSelected ? AppColors.primaryRed : AppColors.textMuted,
              ),
              const SizedBox(width: 8),
              Text(
                entry.$2,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? AppColors.navyDark : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        );
      }).toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.swap_vert_rounded, size: 15, color: AppColors.navyDark),
            const SizedBox(width: 4),
            Text(
              _sortOptionShortLabel(catalogProvider.sortOption),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.navyDark,
              ),
            ),
            const SizedBox(width: 2),
            const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }

  Widget _buildTrustBadge(IconData icon, String title, String subtitle) {
    return Column(
      children: [
        Icon(icon, color: AppColors.primaryRed, size: 22),
        const SizedBox(height: 4),
        Text(
          title,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        Text(
          subtitle,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }

  IconData _categoryIcon(String slug) {
    if (slug.contains('snack') || slug.contains('beverage')) {
      return Icons.cookie_rounded;
    }
    if (slug.contains('personal')) {
      return Icons.spa_rounded;
    }
    if (slug.contains('household')) {
      return Icons.cleaning_services_rounded;
    }
    if (slug.contains('dairy') || slug.contains('egg')) {
      return Icons.egg_alt_rounded;
    }
    if (slug.contains('fruit') || slug.contains('veg')) {
      return Icons.eco_rounded;
    }
    return Icons.shopping_basket_rounded;
  }

  Color _categoryIconColor(String slug) {
    if (slug.contains('snack') || slug.contains('beverage')) {
      return const Color(0xFFE65100);
    }
    if (slug.contains('personal')) {
      return const Color(0xFFC2185B);
    }
    if (slug.contains('household')) {
      return const Color(0xFF1565C0);
    }
    if (slug.contains('dairy') || slug.contains('egg')) {
      return AppColors.navyDark;
    }
    if (slug.contains('fruit') || slug.contains('veg')) {
      return const Color(0xFF2E7D32);
    }
    return AppColors.primaryRed;
  }

  Color _categoryBgColor(String slug) {
    if (slug.contains('snack') || slug.contains('beverage')) {
      return const Color(0xFFFFF3E0);
    }
    if (slug.contains('personal')) {
      return const Color(0xFFFCE4EC);
    }
    if (slug.contains('household')) {
      return const Color(0xFFE3F2FD);
    }
    if (slug.contains('dairy') || slug.contains('egg')) {
      return const Color(0xFFE8EAF6);
    }
    if (slug.contains('fruit') || slug.contains('veg')) {
      return const Color(0xFFE8F5E9);
    }
    return AppColors.primaryRedLight;
  }
}

class _StickySearchBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  const _StickySearchBarDelegate({required this.child});

  @override
  double get minExtent => 62.0;
  @override
  double get maxExtent => 62.0;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox(
      height: 62.0,
      child: child,
    );
  }

  @override
  bool shouldRebuild(covariant _StickySearchBarDelegate oldDelegate) => false;
}
