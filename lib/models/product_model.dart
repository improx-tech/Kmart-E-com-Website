import '../core/config/env_config.dart';

class ProductModel {
  final String id;
  final String? sku;
  final String? barcode;
  final String name;
  final String? brand;
  final String? categoryId;
  final String categoryName;
  final String categorySlug;
  final String? description;
  final double mrp;
  final double sellingPrice;
  final int discountPercent;
  final double taxPercent;
  final String weightUnit;
  final String imageUrl;
  final bool active;
  final int stockQuantity;
  final bool inStock;
  final double rating;
  final int reviewCount;
  final List<String> highlights;

  ProductModel({
    required this.id,
    this.sku,
    this.barcode,
    required this.name,
    this.brand,
    this.categoryId,
    required this.categoryName,
    required this.categorySlug,
    this.description,
    required this.mrp,
    required this.sellingPrice,
    required this.discountPercent,
    this.taxPercent = 0,
    required this.weightUnit,
    required this.imageUrl,
    this.active = true,
    this.stockQuantity = 50,
    required this.inStock,
    this.rating = 4.7,
    this.reviewCount = 124,
    this.highlights = const [
      '100% Genuine Branded Pack',
      'Quality Guaranteed',
      'Best Market Price',
    ],
  });

  bool get hasImage {
    final clean = imageUrl.trim();
    return clean.isNotEmpty && clean.toLowerCase() != 'null';
  }

  /// Actual discount percentage derived from MRP & sellingPrice when explicit discountPercent is 0.
  int get effectiveDiscountPercent {
    if (discountPercent > 0) return discountPercent;
    if (mrp > sellingPrice && mrp > 0) {
      return (((mrp - sellingPrice) / mrp) * 100).round();
    }
    return 0;
  }

  /// Exact fractional discount ratio for accurate sorting by discount.
  double get effectiveDiscountRatio {
    if (mrp > sellingPrice && mrp > 0) {
      return (mrp - sellingPrice) / mrp;
    }
    return discountPercent / 100.0;
  }

  static String resolveImage(String productName, String? rawUrl) {
    final trimmed = rawUrl?.trim() ?? '';
    if (trimmed.isNotEmpty && trimmed.toLowerCase() != 'null') {
      return trimmed;
    }
    return '';
  }

  static String categoryNameToSlug(String name) {
    return name
        .toLowerCase()
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'\s+'), '-')
        .replaceAll(RegExp(r'[^a-z0-9-]'), '')
        .replaceAll(RegExp(r'-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
  }

  static final RegExp _snacksRegex = RegExp(
    r'\b(coca|cola|pepsi|sprite|fanta|thums|frooti|maaza|slice|rasna|tang|drink|drinks|juice|juices|soda|tea|chai|coffee|biscuit|biscuits|cookie|cookies|cracker|crackers|rusk|khari|toffee|choco|chocolate|dairy milk|milkybar|milkbar|galaxy|mars|bournville|nutties|gems|5star|5 star|candy|jelly|wafer|wafers|chips|nacho|nachos|nacoz|nachoz|chiwda|chivda|bhujia|sev|namkeen|murukku|farsan|bhakarwadi|popcorn|noodle|noodles|maggi|pasta|penne|sauce|ketchup|soan papdi|ladu|laddu|mithai|kaju katari|sweets|sweet|khakhra|papad|snack|snacks|bournvita|horlicks|complan|oreo|parle|haldiram|cheda|chedas|chheda|chhedas)\b',
    caseSensitive: false,
  );
  static final RegExp _dairyRegex = RegExp(
    r'\b(milk|cheese|butter|curd|dahi|paneer|ghee|egg|eggs|lassi|buttermilk|shrikhand|amrakhand|basundi|khoya|mawa|chitale|govardhan|taaza)\b',
    caseSensitive: false,
  );
  static final RegExp _dairyExcludeRegex = RegExp(
    r'\b(milk\s+masala|peanut\s+butter|cocoa\s+butter)\b',
    caseSensitive: false,
  );
  static final RegExp _personalCareRegex = RegExp(
    r'\b(soap|soaps|gel bar|handwash|hand wash|sanitizer|shampoo|conditioner|hair oil|indulekha|toothpaste|tooth paste|toothpowder|toothbrush|meswak|sensodyne|colgate|pepsodent|mouthwash|face wash|facewash|moisturizer|lotion|sunblock|sunscreen|talc|talcum|ponds|himalaya|nivea|vaseline|fair|glow|lakme|shaving|razor|deo|deodorant|perfume|sanitary|whisper|stayfree|diaper|pampers|fiama|dove|pears|santoor|dettol|lifebuoy|medimix|hamam|cinthol|tresemme|pantene|clinic|sunsilk|loreal|garnier|cold cream|face cream|skin cream|lip balm|kajal|serum|body wash|scrub|baby oil|baby lotion|baby shampoo|boroline|boroplus|vicco)\b',
    caseSensitive: false,
  );
  static final RegExp _householdRegex = RegExp(
    r'\b(lizol|harpic|domex|colin|phenyl|cleaner|agarbatti|agarbati|dhoop|pooja|kapoor|kapur|camphor|diya|detergent|matik|matic|surf|ariel|tide|wheel|rin|henko|fab|vim|pril|dishwash|dish wash|scrubber|scotch|broom|mop|refill|foil|napkin|tissue|garbage|mosquito|good knight|all out|hit|mortein|odonil|odopic|freshener|comfort|ujala|bleach|matches|matchbox|battery|cell|bulb|pen|pencil|lock)\b',
    caseSensitive: false,
  );
  static final RegExp _fruitsVegRegex = RegExp(
    r'\b(apple|banana|mango|orange|grape|grapes|guava|papaya|watermelon|pomegranate|lemon|lime|berries|berry|dates|anjeer|fig|figs|raisin|raisins|bedana|cherry|cheri|kiwi|pineapple|potato|tomato|onion|garlic|ginger|carrot|cabbage|cauliflower|capsicum|broccoli|spinach|palak|methi|coriander|kothimbir|cucumber|peas|matar|vegetable|vegetables|fruit|fruits)\b',
    caseSensitive: false,
  );

  static String inferCategoryName(String productName) {
    final normalized = productName.replaceAll(RegExp(r'[^a-zA-Z0-9\s]'), ' ');
    if (_snacksRegex.hasMatch(normalized)) return 'Snacks & Beverages';
    if (_dairyRegex.hasMatch(normalized) && !_dairyExcludeRegex.hasMatch(normalized)) {
      return 'Dairy & Eggs';
    }
    if (_personalCareRegex.hasMatch(normalized)) return 'Personal Care';
    if (_householdRegex.hasMatch(normalized)) return 'Household';
    if (_fruitsVegRegex.hasMatch(normalized)) return 'Fruits & Vegetables';
    return 'Groceries';
  }

  factory ProductModel.fromJson(Map<String, dynamic> json, {String? storeId}) {
    final double rawMrp = (json['mrp'] as num?)?.toDouble() ?? 0.0;
    final double rawPrice = (json['selling_price'] as num?)?.toDouble() ?? rawMrp;
    final int discount = (rawMrp > rawPrice && rawMrp > 0)
        ? (((rawMrp - rawPrice) / rawMrp) * 100).round()
        : 0;

    String catName = 'Groceries';
    if (json['categories'] != null && json['categories'] is Map) {
      catName = json['categories']['name'] ?? 'Groceries';
    } else {
      catName = inferCategoryName((json['name'] ?? '').toString());
    }

    final targetStoreId = storeId ?? EnvConfig.defaultStoreId;
    int stock = 0;
    if (json['stock_quantity'] != null) {
      stock = (json['stock_quantity'] as num?)?.toInt() ?? 0;
    } else if (json['inventory'] != null) {
      if (json['inventory'] is List) {
        final invList = json['inventory'] as List;
        for (final inv in invList) {
          if (inv is Map && inv['store_id'] == targetStoreId) {
            stock = (inv['stock_quantity'] as num?)?.toInt() ?? 0;
            break;
          }
        }
      } else if (json['inventory'] is Map) {
        final invMap = json['inventory'] as Map;
        if (invMap['store_id'] == null || invMap['store_id'] == targetStoreId) {
          stock = (invMap['stock_quantity'] as num?)?.toInt() ?? 0;
        }
      }
    }

    final rawName = (json['name'] ?? 'Grocery Product').toString();
    // Clean up leading dots/symbols like .AMUL CHEESE or ..DHANA DAL
    final prodName = rawName.replaceAll(RegExp(r'^[\.\s\-_]+'), '').trim();
    final img = resolveImage(prodName, json['image_url']?.toString());

    // Infer brand from name if null
    String inferredBrand = (json['brand'] ?? '').toString().trim();
    if (inferredBrand.isEmpty || inferredBrand == 'null') {
      final upper = prodName.toUpperCase();
      if (upper.contains('AMUL')) {
        inferredBrand = 'Amul';
      } else if (upper.contains('CADBURY')) {
        inferredBrand = 'Cadbury';
      } else if (upper.contains('LOREAL') || upper.contains("L'OREAL")) {
        inferredBrand = "L'Oreal";
      } else if (upper.contains('BRITANNIA')) {
        inferredBrand = 'Britannia';
      } else if (upper.contains('PARLE')) {
        inferredBrand = 'Parle';
      } else if (upper.contains('LIZOL')) {
        inferredBrand = 'Lizol';
      } else if (upper.contains('LIFEBUOY')) {
        inferredBrand = 'Lifebuoy';
      } else if (upper.contains('ACT II') || upper.contains('ACTII')) {
        inferredBrand = 'Act II';
      } else if (upper.contains('LIJJAT')) {
        inferredBrand = 'Lijjat';
      } else if (upper.contains('COLGATE')) {
        inferredBrand = 'Colgate';
      } else if (upper.contains('SURF')) {
        inferredBrand = 'Surf Excel';
      } else if (upper.contains('DETTOL')) {
        inferredBrand = 'Dettol';
      } else if (upper.contains('SAFFOLA')) {
        inferredBrand = 'Saffola';
      } else if (upper.contains('FORTUNE')) {
        inferredBrand = 'Fortune';
      } else {
        inferredBrand = 'K MART';
      }
    }

    return ProductModel(
      id: (json['id'] ?? json['product_id'] ?? '').toString().trim(),
      sku: json['sku'],
      barcode: json['barcode'],
      name: prodName.isNotEmpty ? prodName : rawName,
      brand: inferredBrand,
      categoryId: json['category_id'],
      categoryName: json['category_name']?.toString() ?? catName,
      categorySlug: categoryNameToSlug(json['category_name']?.toString() ?? catName),
      description: json['description'] ??
          '$prodName — fresh daily essential available for guaranteed on-time doorstep delivery from K MART.',
      mrp: rawMrp > 0 ? rawMrp : rawPrice,
      sellingPrice: rawPrice,
      discountPercent: discount,
      taxPercent: (json['tax_percent'] as num?)?.toDouble() ?? 0.0,
      weightUnit: json['weight_unit'] ?? '1 unit',
      imageUrl: img,
      active: json['active'] ?? true,
      stockQuantity: stock,
      inStock: stock >= 5,
      rating: 4.7,
      reviewCount: 124,
    );
  }

  ProductModel copyWith({
    double? sellingPrice,
    double? mrp,
    int? discountPercent,
    int? stockQuantity,
    bool? active,
  }) {
    final nextMrp = mrp ?? this.mrp;
    final nextPrice = sellingPrice ?? this.sellingPrice;
    final nextDiscount = discountPercent ??
        ((nextMrp > nextPrice && nextMrp > 0)
            ? (((nextMrp - nextPrice) / nextMrp) * 100).round()
            : 0);

    return ProductModel(
      id: id,
      sku: sku,
      barcode: barcode,
      name: name,
      brand: brand,
      categoryId: categoryId,
      categoryName: categoryName,
      categorySlug: categorySlug,
      description: description,
      mrp: nextMrp,
      sellingPrice: nextPrice,
      discountPercent: nextDiscount,
      taxPercent: taxPercent,
      weightUnit: weightUnit,
      imageUrl: imageUrl,
      active: active ?? this.active,
      stockQuantity: stockQuantity ?? this.stockQuantity,
      inStock: (stockQuantity ?? this.stockQuantity) >= 5,
      rating: rating,
      reviewCount: reviewCount,
      highlights: highlights,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'sku': sku,
      'barcode': barcode,
      'name': name,
      'brand': brand,
      'category_id': categoryId,
      'category_name': categoryName,
      'category_slug': categorySlug,
      'description': description,
      'mrp': mrp,
      'selling_price': sellingPrice,
      'discount_percent': discountPercent,
      'tax_percent': taxPercent,
      'weight_unit': weightUnit,
      'image_url': imageUrl,
      'active': active,
      'stock_quantity': stockQuantity,
      'in_stock': inStock,
      'rating': rating,
      'review_count': reviewCount,
    };
  }
}