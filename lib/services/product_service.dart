import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/config/env_config.dart';
import '../models/product_model.dart';
import '../models/category_model.dart';
import 'supabase_service.dart';

class ProductPageResult {
  final List<ProductModel> products;
  final int rawFetchedCount;
  final bool hasMore;

  const ProductPageResult({
    required this.products,
    required this.rawFetchedCount,
    required this.hasMore,
  });
}

class ProductService {
  static const int defaultHideLimit = 4;

  SupabaseClient get _supabase => SupabaseService.client;

  // High-concurrency caching layer to protect database under 10k+ concurrent users
  static List<CategoryModel>? _cachedCategories;
  static List<CategoryModel>? _cachedAllCategories;
  static DateTime? _categoriesCacheTime;
  static const Duration _categoriesTtl = Duration(minutes: 15);

  static final Map<String, ProductPageResult> _cachedProductPages = {};
  static final Map<String, DateTime> _productsCacheTime = {};
  static const Duration _productsTtl = Duration(minutes: 5);

  ProductModel? _productFromInventoryRow(dynamic row, String targetStoreId) {
    if (row is! Map) return null;
    final prodRaw = row['products'];
    if (prodRaw is! Map) return null;
    final prodMap = Map<String, dynamic>.from(prodRaw);
    prodMap['stock_quantity'] = row['stock_quantity'];
    return ProductModel.fromJson(prodMap, storeId: targetStoreId);
  }

  /// Fetch active products strictly stocked above [hideLimit] for [storeId] via `inventory` table.
  Future<ProductPageResult> fetchProductsPage({
    String? storeId,
    int hideLimit = defaultHideLimit,
    String? categoryId,
    List<String>? categoryIds,
    int limit = 60,
    int offset = 0,
    bool forceRefresh = false,
  }) async {
    final targetStoreId =
        (storeId != null && storeId.trim().isNotEmpty) ? storeId.trim() : EnvConfig.defaultStoreId;
    final normalizedIds = (categoryIds ?? [])
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList()
      ..sort();
    final catKey = normalizedIds.isNotEmpty
        ? normalizedIds.join(',')
        : ((categoryId != null && categoryId.isNotEmpty) ? categoryId : 'all');
    final cacheKey = '${targetStoreId}_h${hideLimit}_${catKey}_${limit}_$offset';

    if (!forceRefresh && _cachedProductPages.containsKey(cacheKey)) {
      final cachedAt = _productsCacheTime[cacheKey];
      if (cachedAt != null && DateTime.now().difference(cachedAt) < _productsTtl) {
        return _cachedProductPages[cacheKey]!;
      }
    }

    try {
      var query = _supabase
          .from('inventory')
          .select('''
            store_id,
            stock_quantity,
            products!inner (
              *,
              categories ( id, name )
            )
          ''')
          .eq('store_id', targetStoreId)
          .gt('stock_quantity', hideLimit)
          .eq('products.active', true)
          .not('products.image_url', 'is', null)
          .neq('products.image_url', '');

      if (normalizedIds.length > 1) {
        query = query.inFilter('products.category_id', normalizedIds);
      } else if (normalizedIds.length == 1) {
        query = query.eq('products.category_id', normalizedIds.first);
      } else if (categoryId != null && categoryId.isNotEmpty) {
        query = query.eq('products.category_id', categoryId);
      }

      final response = await query
          .order('name', referencedTable: 'products', ascending: true)
          .range(offset, offset + limit - 1)
          .timeout(const Duration(seconds: 10));

      final list = response as List;
      final products = list
          .map((row) => _productFromInventoryRow(row, targetStoreId))
          .whereType<ProductModel>()
          .where((product) => product.stockQuantity > hideLimit && product.hasImage)
          .toList();

      final result = ProductPageResult(
        products: products,
        rawFetchedCount: list.length,
        hasMore: list.length >= limit,
      );

      _cachedProductPages[cacheKey] = result;
      _productsCacheTime[cacheKey] = DateTime.now();
      return result;
    } catch (e) {
      debugPrint('[ProductService] fetchProductsPage error: $e');
      if (_cachedProductPages.containsKey(cacheKey)) {
        return _cachedProductPages[cacheKey]!;
      }
      return const ProductPageResult(products: [], rawFetchedCount: 0, hasMore: false);
    }
  }

  /// Fetch active products for [storeId] with optional pagination, category filtering, and caching
  Future<List<ProductModel>> fetchProducts({
    String? storeId,
    int hideLimit = defaultHideLimit,
    String? categoryId,
    int limit = 60,
    int offset = 0,
    bool forceRefresh = false,
  }) async {
    final page = await fetchProductsPage(
      storeId: storeId,
      hideLimit: hideLimit,
      categoryId: categoryId,
      limit: limit,
      offset: offset,
      forceRefresh: forceRefresh,
    );
    return page.products;
  }

  /// Fetch all categories (including child subcategories) for parent->child product matching
  Future<List<CategoryModel>> fetchAllCategoriesRaw({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedAllCategories != null && _categoriesCacheTime != null) {
      if (DateTime.now().difference(_categoriesCacheTime!) < _categoriesTtl) {
        return _cachedAllCategories!;
      }
    }

    try {
      final response = await _supabase
          .from('categories')
          .select()
          .order('name')
          .timeout(const Duration(seconds: 10));

      final list = response as List;
      final allCategories = list.map((item) => CategoryModel.fromJson(item)).toList();

      if (allCategories.isNotEmpty) {
        _cachedAllCategories = allCategories;
        _cachedCategories = allCategories.where((c) => c.parentId == null).toList();
        _categoriesCacheTime = DateTime.now();
      }

      return allCategories;
    } catch (e) {
      debugPrint('[ProductService] fetchAllCategoriesRaw error: $e');
      if (_cachedAllCategories != null && _cachedAllCategories!.isNotEmpty) {
        return _cachedAllCategories!;
      }
      return [];
    }
  }

  /// Fetch active top-level categories with TTL caching
  Future<List<CategoryModel>> fetchCategories({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedCategories != null && _categoriesCacheTime != null) {
      if (DateTime.now().difference(_categoriesCacheTime!) < _categoriesTtl) {
        return _cachedCategories!;
      }
    }

    final all = await fetchAllCategoriesRaw(forceRefresh: forceRefresh);
    return all.where((c) => c.parentId == null).toList();
  }

  /// Fetch fresh selling prices directly from Supabase `products` for checkout verification
  Future<Map<String, double>> fetchLiveSellingPrices(List<String> productIds) async {
    final cleanIds = productIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (cleanIds.isEmpty) return {};

    try {
      final response = await _supabase
          .from('products')
          .select('id, selling_price, mrp')
          .inFilter('id', cleanIds)
          .timeout(const Duration(seconds: 6));

      final Map<String, double> priceMap = {};
      for (final row in (response as List)) {
        final id = row['id']?.toString().trim() ?? '';
        final num? price = row['selling_price'] as num? ?? row['mrp'] as num?;
        if (id.isNotEmpty && price != null) {
          priceMap[id] = price.toDouble();
        }
      }
      return priceMap;
    } catch (e) {
      debugPrint('[ProductService] fetchLiveSellingPrices warning: $e');
      return {};
    }
  }

  /// Invalidate all memory caches (called upon pull-to-refresh)
  static void clearCache() {
    _cachedCategories = null;
    _cachedAllCategories = null;
    _categoriesCacheTime = null;
    _cachedProductPages.clear();
    _productsCacheTime.clear();
  }

  /// Search products strictly stocked above [hideLimit] for active [storeId] via `inventory` table
  Future<List<ProductModel>> searchProducts(
    String query, {
    String? storeId,
    int hideLimit = defaultHideLimit,
  }) async {
    final clean = query.trim();
    if (clean.isEmpty) return [];
    final targetStoreId =
        (storeId != null && storeId.trim().isNotEmpty) ? storeId.trim() : EnvConfig.defaultStoreId;

    try {
      final response = await _supabase
          .from('inventory')
          .select('''
            store_id,
            stock_quantity,
            products!inner (
              *,
              categories ( id, name )
            )
          ''')
          .eq('store_id', targetStoreId)
          .gt('stock_quantity', hideLimit)
          .eq('products.active', true)
          .not('products.image_url', 'is', null)
          .neq('products.image_url', '')
          .or(
            'name.ilike.%$clean%,description.ilike.%$clean%,brand.ilike.%$clean%',
            referencedTable: 'products',
          )
          .order('name', referencedTable: 'products', ascending: true)
          .limit(100)
          .timeout(const Duration(seconds: 8));

      final list = response as List;
      return list
          .map((row) => _productFromInventoryRow(row, targetStoreId))
          .whereType<ProductModel>()
          .where((product) => product.stockQuantity > hideLimit && product.hasImage)
          .toList();
    } catch (e) {
      debugPrint('[ProductService] searchProducts inventory or query error, attempting name fallback: $e');
      try {
        final fallback = await _supabase
            .from('inventory')
            .select('''
              store_id,
              stock_quantity,
              products!inner (
                *,
                categories ( id, name )
              )
            ''')
            .eq('store_id', targetStoreId)
            .gt('stock_quantity', hideLimit)
            .eq('products.active', true)
            .not('products.image_url', 'is', null)
            .neq('products.image_url', '')
            .ilike('products.name', '%$clean%')
            .order('name', referencedTable: 'products', ascending: true)
            .limit(100)
            .timeout(const Duration(seconds: 8));

        final list = fallback as List;
        return list
            .map((row) => _productFromInventoryRow(row, targetStoreId))
            .whereType<ProductModel>()
            .where((product) => product.stockQuantity > hideLimit && product.hasImage)
            .toList();
      } catch (e2) {
        debugPrint('[ProductService] searchProducts fallback error: $e2');
        return [];
      }
    }
  }

  /// Fetch active products with images stocked above [hideLimit] for [storeId] matching any of [keywords]
  Future<ProductPageResult> fetchProductsByKeywords({
    required List<String> keywords,
    String? storeId,
    int hideLimit = defaultHideLimit,
    int limit = 60,
    int offset = 0,
    bool forceRefresh = false,
  }) async {
    final targetStoreId =
        (storeId != null && storeId.trim().isNotEmpty) ? storeId.trim() : EnvConfig.defaultStoreId;
    final cleanTerms = keywords
        .map((k) => k.trim().toLowerCase())
        .where((k) => k.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    if (cleanTerms.isEmpty) {
      return const ProductPageResult(products: [], rawFetchedCount: 0, hasMore: false);
    }

    final cacheKey = 'kw_${targetStoreId}_h${hideLimit}_${cleanTerms.join(",")}_${limit}_$offset';
    if (!forceRefresh && _cachedProductPages.containsKey(cacheKey)) {
      final cachedAt = _productsCacheTime[cacheKey];
      if (cachedAt != null && DateTime.now().difference(cachedAt) < _productsTtl) {
        return _cachedProductPages[cacheKey]!;
      }
    }

    try {
      final orFilter = cleanTerms.map((k) => 'name.ilike.%$k%').join(',');
      final response = await _supabase
          .from('inventory')
          .select('''
            store_id,
            stock_quantity,
            products!inner (
              *,
              categories ( id, name )
            )
          ''')
          .eq('store_id', targetStoreId)
          .gt('stock_quantity', hideLimit)
          .eq('products.active', true)
          .not('products.image_url', 'is', null)
          .neq('products.image_url', '')
          .or(orFilter, referencedTable: 'products')
          .order('name', referencedTable: 'products', ascending: true)
          .range(offset, offset + limit - 1)
          .timeout(const Duration(seconds: 10));

      final list = response as List;
      final products = list
          .map((row) => _productFromInventoryRow(row, targetStoreId))
          .whereType<ProductModel>()
          .where((product) => product.stockQuantity > hideLimit && product.hasImage)
          .toList();

      final result = ProductPageResult(
        products: products,
        rawFetchedCount: list.length,
        hasMore: list.length >= limit,
      );
      _cachedProductPages[cacheKey] = result;
      _productsCacheTime[cacheKey] = DateTime.now();
      return result;
    } catch (e) {
      debugPrint('[ProductService] fetchProductsByKeywords error: $e');
      if (_cachedProductPages.containsKey(cacheKey)) {
        return _cachedProductPages[cacheKey]!;
      }
      return const ProductPageResult(products: [], rawFetchedCount: 0, hasMore: false);
    }
  }

  /// Query live stock quantities strictly for [storeId] across given product IDs (for Cart & Checkout)
  Future<Map<String, int>> fetchLiveStoreStock(
    List<String> productIds, {
    required String storeId,
  }) async {
    final cleanIds = productIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (cleanIds.isEmpty || storeId.trim().isEmpty) return {};

    try {
      final response = await _supabase
          .from('inventory')
          .select('product_id, stock_quantity')
          .eq('store_id', storeId.trim())
          .inFilter('product_id', cleanIds)
          .timeout(const Duration(seconds: 6));

      final Map<String, int> stockMap = {};
      for (final row in (response as List)) {
        final pid = row['product_id']?.toString().trim() ?? '';
        final qty = (row['stock_quantity'] as num?)?.toInt() ?? 0;
        if (pid.isNotEmpty) {
          stockMap[pid] = qty;
        }
      }
      return stockMap;
    } catch (e) {
      debugPrint('[ProductService] fetchLiveStoreStock warning: $e');
      return {};
    }
  }
}