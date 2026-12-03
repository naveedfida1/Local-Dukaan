class ProductModel {
  final String id;
  final String vendorId;
  final String vendorName;
  final String categoryId;
  final String categoryName;
  final String name;
  final String urduName;
  final String description;
  final double price;
  final double? discountPrice;
  final String unit;
  final String imageUrl;
  final int stockCount;
  final bool isAvailable;
  final bool isFeatured;
  final bool isFreshToday;

  const ProductModel({
    required this.id,
    required this.vendorId,
    this.vendorName = '',
    required this.categoryId,
    this.categoryName = '',
    required this.name,
    this.urduName = '',
    this.description = '',
    required this.price,
    this.discountPrice,
    required this.unit,
    this.imageUrl = '',
    this.stockCount = 25,
    this.isAvailable = true,
    this.isFeatured = false,
    this.isFreshToday = true,
  });

  double get effectivePrice =>
      (discountPrice != null && discountPrice! > 0 && discountPrice! < price)
          ? discountPrice!
          : price;

  bool get hasDiscount =>
      discountPrice != null && discountPrice! > 0 && discountPrice! < price;

  int get discountPercentage {
    if (!hasDiscount || price <= 0) return 0;
    return (((price - discountPrice!) / price) * 100).round();
  }

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      vendorId: (json['vendorId'] ?? json['vendor_id'] ?? '').toString(),
      vendorName: (json['vendorName'] ?? json['vendor_name'] ?? '').toString(),
      categoryId: (json['categoryId'] ?? json['category_id'] ?? '').toString(),
      categoryName: (json['categoryName'] ?? json['category_name'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      urduName: (json['urduName'] ?? json['urdu_name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      discountPrice: (json['discountPrice'] as num?)?.toDouble() ??
          (json['discount_price'] as num?)?.toDouble(),
      unit: (json['unit'] ?? '1 kg').toString(),
      imageUrl: (json['imageUrl'] ?? json['image_url'] ?? '').toString(),
      stockCount: (json['stockCount'] as num?)?.toInt() ??
          (json['stock_count'] as num?)?.toInt() ??
          25,
      isAvailable: json['isAvailable'] as bool? ??
          json['is_available'] as bool? ??
          true,
      isFeatured: json['isFeatured'] as bool? ??
          json['is_featured'] as bool? ??
          false,
      isFreshToday: json['isFreshToday'] as bool? ??
          json['is_fresh_today'] as bool? ??
          true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'vendorId': vendorId,
      'vendorName': vendorName,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'name': name,
      'urduName': urduName,
      'description': description,
      'price': price,
      'discountPrice': discountPrice,
      'unit': unit,
      'imageUrl': imageUrl,
      'stockCount': stockCount,
      'isAvailable': isAvailable,
      'isFeatured': isFeatured,
      'isFreshToday': isFreshToday,
    };
  }

  ProductModel copyWith({
    String? id,
    String? vendorId,
    String? vendorName,
    String? categoryId,
    String? categoryName,
    String? name,
    String? urduName,
    String? description,
    double? price,
    double? discountPrice,
    bool clearDiscount = false,
    String? unit,
    String? imageUrl,
    int? stockCount,
    bool? isAvailable,
    bool? isFeatured,
    bool? isFreshToday,
  }) {
    return ProductModel(
      id: id ?? this.id,
      vendorId: vendorId ?? this.vendorId,
      vendorName: vendorName ?? this.vendorName,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      name: name ?? this.name,
      urduName: urduName ?? this.urduName,
      description: description ?? this.description,
      price: price ?? this.price,
      discountPrice:
          clearDiscount ? null : (discountPrice ?? this.discountPrice),
      unit: unit ?? this.unit,
      imageUrl: imageUrl ?? this.imageUrl,
      stockCount: stockCount ?? this.stockCount,
      isAvailable: isAvailable ?? this.isAvailable,
      isFeatured: isFeatured ?? this.isFeatured,
      isFreshToday: isFreshToday ?? this.isFreshToday,
    );
  }
}
