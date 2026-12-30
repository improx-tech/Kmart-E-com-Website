import 'dart:async';
import 'package:flutter/foundation.dart';
import '../core/config/env_config.dart';
import '../models/product_model.dart';
import '../models/category_model.dart';
import '../services/product_service.dart';

enum ProductSortOption {
  relevance,
  priceLowToHigh,
  priceHighToLow,
  discount,
}

class CatalogProvider with ChangeNotifier {
  final ProductService _productService = ProductService();

  List<ProductModel> _allProducts = [];
  List<ProductModel> _searchResults = [];
  List<CategoryModel> _categories = [];
  List<CategoryModel> _allCategoryNodes = [];
  String _selectedCategorySlug = 'all';
  String _searchQuery = '';
  ProductSortOption _sortOption = ProductSortOption.relevance;
  final Set<String> _wishlistProductIds = {};
  bool _isLoading = false;
  bool _isCategoryLoading = false;
  String? _errorMessage;
  String _activeStoreId = EnvConfig.defaultStoreId;
  int _hideLimit = ProductService.defaultHideLimit;

  List<ProductModel> get allProducts => _allProducts;
  List<CategoryModel> get categories => _categories;
  String get selectedCategorySlug => _selectedCategorySlug;
  String get searchQuery => _searchQuery;
  ProductSortOption get sortOption => _sortOption;
  Set<String> get wishlistProductIds => _wishlistProductIds;
  bool get isLoading => _isLoading;
  bool get isCategoryLoading => _isCategoryLoading;
  String? get errorMessage => _errorMessage;
  String get activeStoreId => _activeStoreId;
  int get hideLimit => _hideLimit;

  Timer? _searchDebounce;

  CatalogProvider() {
    loadCatalog(storeId: _activeStoreId);
  }

  Future<void> setActiveStore(String storeId, {int? hideLimit}) async {
    final cleanStoreId = storeId.trim();
    if (cleanStoreId.isEmpty) return;
    final nextHideLimit = hideLimit ?? _hideLimit;
    if (cleanStoreId == _activeStoreId && nextHideLimit == _hideLimit && _allProducts.isNotEmpty) {
      return;
    }
    _activeStoreId = cleanStoreId;
    _hideLimit = nextHideLimit;
    _searchDebounce?.cancel();
    _searchQuery = '';
    _searchResults = [];
    _allProducts = [];
    _bucketDbOffsets.clear();
    _bucketHasMore.clear();
    _categoryKeywordOffsets.clear();
    _categoryKeywordHasMore.clear();
    await loadCatalog(storeId: _activeStoreId, forceRefresh: true);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  final Map<String, int> _bucketDbOffsets = {};
  final Map<String, bool> _bucketHasMore = {};
  final Map<String, int> _categoryKeywordOffsets = {};
  final Map<String, bool> _categoryKeywordHasMore = {};
  static const int _dbPageSize = 40;
  static const int _minInitialProducts = 24;
  static const int _minMoreBatchProducts = 16;

  static const Map<String, List<String>> _categorySearchKeywords = {
    'snacks-and-beverages': [
      'choco',
      'biscuit',
      'cookie',
      'chips',
      'chiwda',
      'namkeen',
      'wafer',
      'noodle',
      'maggi',
      'tea',
      'coffee',
      'juice',
      'soda',
      'nacho',
      'candy',
      'ketchup',
      'sauce',
      'bhujia',
      'papad',
      'khakhra',
    ],
    'dairy-and-eggs': [
      'milk',
      'ghee',
      'paneer',
      'curd',
      'dahi',
      'butter',
      'cheese',
      'egg',
      'lassi',
      'shrikhand',
      'chitale',
      'amul',
    ],
    'personal-care': [
      'soap',
      'shampoo',
      'paste',
      'cream',
      'lotion',
      'face',
      'ponds',
      'himalaya',
      'dettol',
      'dove',
      'santoor',
      'fiama',
      'indulekha',
      'shaving',
      'whisper',
      'deo',
    ],
    'household': [
      'detergent',
      'agarbatti',
      'cleaner',
      'lizol',
      'surf',
      'ariel',
      'tide',
      'wheel',
      'vim',
      'harpic',
      'broom',
      'mop',
      'foil',
      'pooja',
      'kapoor',
      'dhoop',
      'hit',
      'odonil',
    ],
    'fruits-and-vegetables': [
      'dates',
      'anjeer',
      'berries',
      'bedana',
      'raisin',
      'apple',
      'mango',
      'banana',
      'onion',
      'potato',
      'tomato',
      'fruit',
      'vegetable',
    ],
  };

  bool get hasMoreProducts => _bucketHasMore['all'] ?? true;
  bool hasMoreForCategoryId(String? categoryId) =>
      _bucketHasMore[(categoryId == null || categoryId.isEmpty) ? 'all' : categoryId] ?? true;
  bool hasMoreForCategorySlug(String slug) {
    if (slug == 'all') return hasMoreProducts;
    final kwHasMore = _categoryKeywordHasMore[slug] ?? _categorySearchKeywords.containsKey(slug);
    return kwHasMore || (_bucketHasMore['cat:$slug'] ?? false) || hasMoreProducts;
  }

  /// Returns all category IDs (the category itself + any child subcategories) matching `slug`.
  List<String> categoryIdsForSlug(String slug) {
    if (slug == 'all' || _allCategoryNodes.isEmpty) return [];
    final rootMatches = _allCategoryNodes.where((c) => c.slug == slug).toList();
    if (rootMatches.isEmpty) return [];
    final Set<String> ids = rootMatches.map((c) => c.id).where((id) => id.isNotEmpty).toSet();
    bool added = true;
    while (added) {
      added = false;
      for (final node in _allCategoryNodes) {
        if (node.parentId != null && ids.contains(node.parentId) && ids.add(node.id)) {
          added = true;
        }
      }
    }
    return ids.toList();
  }

  /// Returns all category slugs (the category itself + any child subcategories) matching `slug`.
  Set<String> categorySlugsForSlug(String slug) {
    if (slug == 'all') return {};
    final ids = categoryIdsForSlug(slug).toSet();
    final slugs = <String>{slug};
    for (final node in _allCategoryNodes) {
      if (ids.contains(node.id)) {
        slugs.add(node.slug);
      }
    }
    return slugs;
  }

  Future<void> loadCatalog({String? storeId, bool forceRefresh = false}) async {
    final targetStoreId = (storeId != null && storeId.trim().isNotEmpty)
        ? storeId.trim()
        : _activeStoreId;
    _activeStoreId = targetStoreId;
    if (forceRefresh) {
      ProductService.clearCache();
    }
    _isLoading = true;
    _errorMessage = null;
    _bucketDbOffsets.clear();
    _bucketHasMore.clear();
    _categoryKeywordOffsets.clear();
    _categoryKeywordHasMore.clear();
    notifyListeners();

    try {
      final categoriesFuture = _productService.fetchAllCategoriesRaw(forceRefresh: forceRefresh);
      final List<ProductModel> collected = [];
      final Set<String> seenIds = {};
      int dbOffset = 0;
      bool hasMore = true;

      for (int attempt = 0; attempt < 5 && collected.length < _minInitialProducts && hasMore; attempt++) {
        final page = await _productService.fetchProductsPage(
          storeId: targetStoreId,
          hideLimit: _hideLimit,
          limit: _dbPageSize,
          offset: dbOffset,
          forceRefresh: forceRefresh,
        );
        dbOffset += page.rawFetchedCount;
        hasMore = page.hasMore;
        for (final p in page.products) {
          if (seenIds.add(p.id)) {
            collected.add(p);
          }
        }
        if (page.rawFetchedCount == 0) {
          hasMore = false;
          break;
        }
      }

      _allCategoryNodes = await categoriesFuture;
      _categories = _allCategoryNodes.where((c) => c.parentId == null).toList();
      _allProducts = collected;
      _bucketDbOffsets['all'] = dbOffset;
      _bucketHasMore['all'] = hasMore;
      _isLoading = false;
    } catch (e) {
      _errorMessage = 'Failed to load products. Please check your connection.';
      _isLoading = false;
    }
    notifyListeners();

    if (_selectedCategorySlug != 'all') {
      _ensureCategoryProductsLoaded(_selectedCategorySlug, storeId: targetStoreId);
    }
  }

  bool _isFetchingMore = false;
  bool get isFetchingMore => _isFetchingMore;

  Future<void> loadMoreProducts({String? storeId, String? categoryId, String? categorySlug}) async {
    final targetStoreId = (storeId != null && storeId.trim().isNotEmpty)
        ? storeId.trim()
        : _activeStoreId;
    final slug = categorySlug ?? _selectedCategorySlug;
    final hasMore = slug != 'all'
        ? hasMoreForCategorySlug(slug)
        : (_bucketHasMore[(categoryId == null || categoryId.isEmpty) ? 'all' : categoryId] ?? true);
    if (_isFetchingMore || _isLoading || !hasMore) return;

    _isFetchingMore = true;
    notifyListeners();

    try {
      final existingIds = _allProducts.map((p) => p.id).toSet();
      int addedCount = 0;

      if (slug != 'all' && (categoryId == null || categoryId.isEmpty)) {
        // 1. Continue paginated keyword search for this category when configured
        final kwTerms = _categorySearchKeywords[slug];
        if (kwTerms != null && kwTerms.isNotEmpty && (_categoryKeywordHasMore[slug] ?? true)) {
          int kwOffset = _categoryKeywordOffsets[slug] ?? 0;
          bool kwHasMore = true;

          for (int attempt = 0; attempt < 3 && addedCount < _minMoreBatchProducts && kwHasMore; attempt++) {
            final page = await _productService.fetchProductsByKeywords(
              keywords: kwTerms,
              storeId: targetStoreId,
              hideLimit: _hideLimit,
              limit: 80,
              offset: kwOffset,
            );
            kwOffset += page.rawFetchedCount;
            kwHasMore = page.hasMore;

            for (final p in page.products) {
              if (_matchesCategorySlug(p, slug) && existingIds.add(p.id)) {
                _allProducts.add(p);
                addedCount++;
              }
            }
            if (page.rawFetchedCount == 0) {
              kwHasMore = false;
              break;
            }
          }
          _categoryKeywordOffsets[slug] = kwOffset;
          _categoryKeywordHasMore[slug] = kwHasMore;
        }

        // 2. Also scan sequential 'all' DB pages so categories like Groceries & long scrolls keep loading
        if (addedCount < _minMoreBatchProducts && (_bucketHasMore['all'] ?? true)) {
          int allOffset = _bucketDbOffsets['all'] ?? 0;
          bool allHasMore = true;

          for (int attempt = 0; attempt < 5 && addedCount < _minMoreBatchProducts && allHasMore; attempt++) {
            final page = await _productService.fetchProductsPage(
              storeId: targetStoreId,
              hideLimit: _hideLimit,
              limit: _dbPageSize,
              offset: allOffset,
            );
            allOffset += page.rawFetchedCount;
            allHasMore = page.hasMore;

            for (final p in page.products) {
              if (existingIds.add(p.id)) {
                _allProducts.add(p);
                if (_matchesCategorySlug(p, slug)) {
                  addedCount++;
                }
              }
            }
            if (page.rawFetchedCount == 0) {
              allHasMore = false;
              break;
            }
          }
          _bucketDbOffsets['all'] = allOffset;
          _bucketHasMore['all'] = allHasMore;
        }
      } else {
        final String? singleCatId = (categoryId != null && categoryId.isNotEmpty) ? categoryId : null;
        final bucketKey = singleCatId ?? 'all';
        int dbOffset = _bucketDbOffsets[bucketKey] ?? 0;
        bool bucketStillHasMore = _bucketHasMore[bucketKey] ?? true;

        for (int attempt = 0; attempt < 6 && addedCount < _minMoreBatchProducts && bucketStillHasMore; attempt++) {
          final page = await _productService.fetchProductsPage(
            storeId: targetStoreId,
            hideLimit: _hideLimit,
            categoryId: singleCatId,
            limit: _dbPageSize,
            offset: dbOffset,
          );

          dbOffset += page.rawFetchedCount;
          bucketStillHasMore = page.hasMore;

          for (final p in page.products) {
            if (existingIds.add(p.id)) {
              _allProducts.add(p);
              addedCount++;
            }
          }

          if (page.rawFetchedCount == 0) {
            bucketStillHasMore = false;
            break;
          }
        }

        _bucketDbOffsets[bucketKey] = dbOffset;
        _bucketHasMore[bucketKey] = bucketStillHasMore;
      }
    } catch (e) {
      debugPrint('[CatalogProvider] loadMoreProducts error: $e');
    }

    _isFetchingMore = false;
    notifyListeners();
  }

  bool _matchesCategorySlug(ProductModel p, String slug) {
    final ids = categoryIdsForSlug(slug);
    final slugs = categorySlugsForSlug(slug);
    return (p.categoryId != null && ids.contains(p.categoryId)) || slugs.contains(p.categorySlug);
  }

  Future<void> _ensureCategoryProductsLoaded(String slug, {String? storeId}) async {
    if (slug == 'all') return;
    final targetStoreId = (storeId != null && storeId.trim().isNotEmpty)
        ? storeId.trim()
        : _activeStoreId;

    final currentMatchesCount = _allProducts
        .where((p) => p.stockQuantity > _hideLimit && p.hasImage && _matchesCategorySlug(p, slug))
        .length;

    if (currentMatchesCount >= 20 || !hasMoreForCategorySlug(slug)) {
      return;
    }

    _isCategoryLoading = true;
    notifyListeners();

    try {
      final existingIds = _allProducts.map((p) => p.id).toSet();
      int matchedCount = currentMatchesCount;

      // 1. Fetch via DB category_id if tagged in Supabase
      final catIds = categoryIdsForSlug(slug);
      final bucketKey = 'cat:$slug';
      if (catIds.isNotEmpty && (_bucketHasMore[bucketKey] ?? true)) {
        int dbOffset = _bucketDbOffsets[bucketKey] ?? 0;
        bool catHasMore = true;

        for (int attempt = 0; attempt < 2 && matchedCount < 24 && catHasMore; attempt++) {
          final page = await _productService.fetchProductsPage(
            storeId: targetStoreId,
            hideLimit: _hideLimit,
            categoryIds: catIds,
            limit: _dbPageSize,
            offset: dbOffset,
          );
          dbOffset += page.rawFetchedCount;
          catHasMore = page.hasMore;
          for (final p in page.products) {
            if (existingIds.add(p.id)) {
              _allProducts.add(p);
            }
          }
          matchedCount = _allProducts
              .where((p) => p.stockQuantity > _hideLimit && p.hasImage && _matchesCategorySlug(p, slug))
              .length;
          if (page.rawFetchedCount == 0) {
            catHasMore = false;
            break;
          }
        }
        _bucketDbOffsets[bucketKey] = dbOffset;
        _bucketHasMore[bucketKey] = catHasMore;
      }

      // 2. Fetch via category keyword search (fast match for un-tagged DB products)
      final kwTerms = _categorySearchKeywords[slug];
      if (matchedCount < 24 && kwTerms != null && kwTerms.isNotEmpty && (_categoryKeywordHasMore[slug] ?? true)) {
        int kwOffset = _categoryKeywordOffsets[slug] ?? 0;
        bool kwHasMore = true;

        for (int attempt = 0; attempt < 2 && matchedCount < 24 && kwHasMore; attempt++) {
          final page = await _productService.fetchProductsByKeywords(
            keywords: kwTerms,
            storeId: targetStoreId,
            hideLimit: _hideLimit,
            limit: 80,
            offset: kwOffset,
          );
          kwOffset += page.rawFetchedCount;
          kwHasMore = page.hasMore;
          for (final p in page.products) {
            if (existingIds.add(p.id)) {
              _allProducts.add(p);
            }
          }
          matchedCount = _allProducts
              .where((p) => p.stockQuantity > _hideLimit && p.hasImage && _matchesCategorySlug(p, slug))
              .length;
          if (page.rawFetchedCount == 0) {
            kwHasMore = false;
            break;
          }
        }
        _categoryKeywordOffsets[slug] = kwOffset;
        _categoryKeywordHasMore[slug] = kwHasMore;
      }

      // 3. Scan sequential 'all' pages if still needing items (e.g. Groceries)
      if (matchedCount < 24 && (_bucketHasMore['all'] ?? true)) {
        int allOffset = _bucketDbOffsets['all'] ?? 0;
        bool allHasMore = true;

        for (int attempt = 0; attempt < 4 && matchedCount < 24 && allHasMore; attempt++) {
          final page = await _productService.fetchProductsPage(
            storeId: targetStoreId,
            hideLimit: _hideLimit,
            limit: _dbPageSize,
            offset: allOffset,
          );
          allOffset += page.rawFetchedCount;
          allHasMore = page.hasMore;
          for (final p in page.products) {
            if (existingIds.add(p.id)) {
              _allProducts.add(p);
            }
          }
          matchedCount = _allProducts
              .where((p) => p.stockQuantity > _hideLimit && p.hasImage && _matchesCategorySlug(p, slug))
              .length;
          if (page.rawFetchedCount == 0) {
            allHasMore = false;
            break;
          }
        }
        _bucketDbOffsets['all'] = allOffset;
        _bucketHasMore['all'] = allHasMore;
      }
    } catch (e) {
      debugPrint('[CatalogProvider] _ensureCategoryProductsLoaded error: $e');
    }

    _isCategoryLoading = false;
    notifyListeners();
  }

  List<ProductModel> get searchResults => _searchResults;

  void selectCategory(String slug) {
    _selectedCategorySlug = slug;
    _searchQuery = '';
    _searchResults.clear();
    notifyListeners();
    if (slug != 'all') {
      _ensureCategoryProductsLoaded(slug);
    }
  }

  void clearSearch() {
    _searchDebounce?.cancel();
    _searchQuery = '';
    _searchResults.clear();
    _isLoading = false;
    notifyListeners();
  }

  Future<void> setSearchQuery(String query) async {
    _searchDebounce?.cancel();
    final clean = query.trim();
    _searchQuery = clean;
    if (clean.isEmpty) {
      _searchResults.clear();
      _isLoading = false;
      notifyListeners();
      return;
    }
    
    // 1. Sub-second instant search on in-memory catalog
    final q = clean.toLowerCase();
    _searchResults = _allProducts.where((p) =>
      p.name.toLowerCase().contains(q) ||
      (p.brand != null && p.brand!.toLowerCase().contains(q)) ||
      p.categoryName.toLowerCase().contains(q) ||
      (p.description != null && p.description!.toLowerCase().contains(q))
    ).toList();
    _isLoading = true;
    notifyListeners();

    // 2. High-concurrency debounced query to Supabase (strictly active store inventory > _hideLimit)
    _searchDebounce = Timer(const Duration(milliseconds: 350), () async {
      try {
        final dbResults = await _productService.searchProducts(
          clean,
          storeId: _activeStoreId,
          hideLimit: _hideLimit,
        );
        if (_searchQuery == clean) {
          final existingIds = _searchResults.map((p) => p.id).toSet();
          for (final item in dbResults) {
            if (!existingIds.contains(item.id)) {
              _searchResults.add(item);
            }
          }
        }
      } catch (e) {
        debugPrint('[CatalogProvider] remote search error: $e');
      } finally {
        if (_searchQuery == clean) {
          _isLoading = false;
          notifyListeners();
        }
      }
    });
  }

  void setSortOption(ProductSortOption option) {
    _sortOption = option;
    notifyListeners();
    if (option == ProductSortOption.discount && discountedProducts.isEmpty && hasMoreProducts) {
      loadMoreProducts();
    }
  }

  void toggleWishlist(String productId) {
    if (_wishlistProductIds.contains(productId)) {
      _wishlistProductIds.remove(productId);
    } else {
      _wishlistProductIds.add(productId);
    }
    notifyListeners();
  }

  bool isWishlisted(String productId) => _wishlistProductIds.contains(productId);

  List<ProductModel> get filteredProducts {
    List<ProductModel> list = _searchQuery.trim().isNotEmpty 
        ? List.from(_searchResults) 
        : List.from(_allProducts);

    // Filter out products without valid DB/Shopify image or at/below hideLimit
    list = list.where((p) => p.stockQuantity > _hideLimit && p.hasImage).toList();

    // 1. Filter by category (includes matching subcategories)
    if (_selectedCategorySlug != 'all') {
      list = list
          .where((p) => _matchesCategorySlug(p, _selectedCategorySlug))
          .toList();
    }

    // 2. Sort
    switch (_sortOption) {
      case ProductSortOption.priceLowToHigh:
        list.sort((a, b) => a.sellingPrice.compareTo(b.sellingPrice));
        break;
      case ProductSortOption.priceHighToLow:
        list.sort((a, b) => b.sellingPrice.compareTo(a.sellingPrice));
        break;
      case ProductSortOption.discount:
        list.sort((a, b) {
          final cmp = b.effectiveDiscountRatio.compareTo(a.effectiveDiscountRatio);
          if (cmp != 0) return cmp;
          final pctCmp = b.effectiveDiscountPercent.compareTo(a.effectiveDiscountPercent);
          if (pctCmp != 0) return pctCmp;
          final aSavings = a.mrp - a.sellingPrice;
          final bSavings = b.mrp - b.sellingPrice;
          return bSavings.compareTo(aSavings);
        });
        break;
      case ProductSortOption.relevance:
        break;
    }

    return list;
  }

  static List<ProductModel> computeTopDeals(List<ProductModel> products, {int limit = 8}) {
    final deals = products
        .where((p) => p.stockQuantity >= 5 && p.hasImage && p.effectiveDiscountPercent > 0)
        .toList()
      ..sort((a, b) {
        final cmp = b.effectiveDiscountRatio.compareTo(a.effectiveDiscountRatio);
        if (cmp != 0) return cmp;
        final pctCmp = b.effectiveDiscountPercent.compareTo(a.effectiveDiscountPercent);
        if (pctCmp != 0) return pctCmp;
        return (b.mrp - b.sellingPrice).compareTo(a.mrp - a.sellingPrice);
      });
    return deals.take(limit).toList();
  }

  static List<ProductModel> computePopularProducts(List<ProductModel> products, {int limit = 8}) {
    final inStockList = products.where((p) => p.stockQuantity >= 5 && p.hasImage).toList();
    if (inStockList.isEmpty) return [];

    final topDealIds = computeTopDeals(inStockList, limit: limit).map((p) => p.id).toSet();
    final nonDealPool = inStockList.where((p) => !topDealIds.contains(p.id)).toList();
    final pool = List<ProductModel>.from(nonDealPool.isNotEmpty ? nonDealPool : inStockList)
      ..sort((a, b) {
        final stockCmp = b.stockQuantity.compareTo(a.stockQuantity);
        if (stockCmp != 0) return stockCmp;
        return a.name.compareTo(b.name);
      });

    // Interleave across categories for diverse Popular Products distinct from Top Deals
    final Map<String, List<ProductModel>> byCategory = {};
    for (final item in pool) {
      byCategory.putIfAbsent(item.categorySlug, () => []).add(item);
    }

    final List<ProductModel> picked = [];
    final queues = byCategory.values.toList();
    bool addedInRound = true;
    while (picked.length < limit && addedInRound) {
      addedInRound = false;
      for (final queue in queues) {
        if (queue.isNotEmpty && picked.length < limit) {
          picked.add(queue.removeAt(0));
          addedInRound = true;
        }
      }
    }
    return picked;
  }

  List<ProductModel> get topDealProducts =>
      computeTopDeals(_allProducts).where((p) => p.stockQuantity > _hideLimit).toList();

  List<ProductModel> get popularProducts =>
      computePopularProducts(_allProducts).where((p) => p.stockQuantity > _hideLimit).toList();

  List<ProductModel> get discountedProducts {
    return _allProducts
        .where((p) => p.stockQuantity > _hideLimit && p.hasImage && p.effectiveDiscountPercent > 0)
        .toList();
  }

  /// Related products shown below a category when that category has fewer than 8 items in DB.
  List<ProductModel> relatedProductsForCategory(String slug, {int limit = 12}) {
    if (slug == 'all') return [];
    final exactMatches = _allProducts
        .where((p) => p.stockQuantity > _hideLimit && p.hasImage && _matchesCategorySlug(p, slug))
        .toList();
    if (exactMatches.length >= 8) return [];

    final exactIds = exactMatches.map((p) => p.id).toSet();
    final keywords = slug
        .split('-')
        .where((w) => w.length > 2 && w != 'and')
        .toList();

    final candidates = _allProducts
        .where((p) => p.stockQuantity > _hideLimit && p.hasImage && !exactIds.contains(p.id))
        .toList();

    candidates.sort((a, b) {
      final aText = '${a.name} ${a.categoryName} ${a.description ?? ''}'.toLowerCase();
      final bText = '${b.name} ${b.categoryName} ${b.description ?? ''}'.toLowerCase();
      final aScore = keywords.where((k) => aText.contains(k)).length;
      final bScore = keywords.where((k) => bText.contains(k)).length;
      if (aScore != bScore) return bScore.compareTo(aScore);
      return b.effectiveDiscountPercent.compareTo(a.effectiveDiscountPercent);
    });

    return candidates.take(limit).toList();
  }
}
