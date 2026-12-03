class VendorModel {
  final String id;
  final String name;
  final String categoryId;
  final String categoryName;
  final String description;
  final String address;
  final String area;
  final String phone;
  final String bannerUrl;
  final String logoUrl;
  final double rating;
  final int reviewCount;
  final double latitude;
  final double longitude;
  final double distanceKm;
  final int deliveryTimeMinutes;
  final double deliveryFee;
  final double minimumOrder;
  final bool isOpen;
  final bool isFeatured;
  final bool isVerified;
  final String openHours;
  final List<String> tags;

  const VendorModel({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.categoryName,
    required this.description,
    required this.address,
    required this.area,
    required this.phone,
    this.bannerUrl = '',
    this.logoUrl = '',
    this.rating = 4.5,
    this.reviewCount = 0,
    required this.latitude,
    required this.longitude,
    this.distanceKm = 0.8,
    this.deliveryTimeMinutes = 25,
    this.deliveryFee = 40.0,
    this.minimumOrder = 250.0,
    this.isOpen = true,
    this.isFeatured = false,
    this.isVerified = true,
    this.openHours = '7:00 AM - 11:00 PM',
    this.tags = const [],
  });

  factory VendorModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final tags = rawTags is List
        ? rawTags.map((e) => e.toString()).toList()
        : <String>[];

    return VendorModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      categoryId: (json['categoryId'] ?? json['category_id'] ?? '').toString(),
      categoryName: (json['categoryName'] ?? json['category_name'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      area: (json['area'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      bannerUrl: (json['bannerUrl'] ?? json['banner_url'] ?? '').toString(),
      logoUrl: (json['logoUrl'] ?? json['logo_url'] ?? '').toString(),
      rating: (json['rating'] as num?)?.toDouble() ?? 4.5,
      reviewCount: (json['reviewCount'] as num?)?.toInt() ??
          (json['review_count'] as num?)?.toInt() ??
          0,
      latitude: (json['latitude'] as num?)?.toDouble() ?? 31.5204,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 74.3587,
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ??
          (json['distance_km'] as num?)?.toDouble() ??
          1.0,
      deliveryTimeMinutes: (json['deliveryTimeMinutes'] as num?)?.toInt() ??
          (json['delivery_time_minutes'] as num?)?.toInt() ??
          25,
      deliveryFee: (json['deliveryFee'] as num?)?.toDouble() ??
          (json['delivery_fee'] as num?)?.toDouble() ??
          50.0,
      minimumOrder: (json['minimumOrder'] as num?)?.toDouble() ??
          (json['minimum_order'] as num?)?.toDouble() ??
          200.0,
      isOpen: json['isOpen'] as bool? ?? json['is_open'] as bool? ?? true,
      isFeatured: json['isFeatured'] as bool? ?? json['is_featured'] as bool? ?? false,
      isVerified: json['isVerified'] as bool? ?? json['is_verified'] as bool? ?? true,
      openHours: (json['openHours'] ?? json['open_hours'] ?? '7:00 AM - 11:00 PM').toString(),
      tags: tags,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'description': description,
      'address': address,
      'area': area,
      'phone': phone,
      'bannerUrl': bannerUrl,
      'logoUrl': logoUrl,
      'rating': rating,
      'reviewCount': reviewCount,
      'latitude': latitude,
      'longitude': longitude,
      'distanceKm': distanceKm,
      'deliveryTimeMinutes': deliveryTimeMinutes,
      'deliveryFee': deliveryFee,
      'minimumOrder': minimumOrder,
      'isOpen': isOpen,
      'isFeatured': isFeatured,
      'isVerified': isVerified,
      'openHours': openHours,
      'tags': tags,
    };
  }

  VendorModel copyWith({
    String? id,
    String? name,
    String? categoryId,
    String? categoryName,
    String? description,
    String? address,
    String? area,
    String? phone,
    String? bannerUrl,
    String? logoUrl,
    double? rating,
    int? reviewCount,
    double? latitude,
    double? longitude,
    double? distanceKm,
    int? deliveryTimeMinutes,
    double? deliveryFee,
    double? minimumOrder,
    bool? isOpen,
    bool? isFeatured,
    bool? isVerified,
    String? openHours,
    List<String>? tags,
  }) {
    return VendorModel(
      id: id ?? this.id,
      name: name ?? this.name,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      description: description ?? this.description,
      address: address ?? this.address,
      area: area ?? this.area,
      phone: phone ?? this.phone,
      bannerUrl: bannerUrl ?? this.bannerUrl,
      logoUrl: logoUrl ?? this.logoUrl,
      rating: rating ?? this.rating,
      reviewCount: reviewCount ?? this.reviewCount,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      distanceKm: distanceKm ?? this.distanceKm,
      deliveryTimeMinutes: deliveryTimeMinutes ?? this.deliveryTimeMinutes,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      minimumOrder: minimumOrder ?? this.minimumOrder,
      isOpen: isOpen ?? this.isOpen,
      isFeatured: isFeatured ?? this.isFeatured,
      isVerified: isVerified ?? this.isVerified,
      openHours: openHours ?? this.openHours,
      tags: tags ?? this.tags,
    );
  }
}
