class ReviewModel {
  final String id;
  final String vendorId;
  final String orderId;
  final String userId;
  final String userName;
  final double rating;
  final String comment;
  final List<String> tags;
  final DateTime createdAt;

  const ReviewModel({
    required this.id,
    required this.vendorId,
    required this.orderId,
    required this.userId,
    required this.userName,
    required this.rating,
    required this.comment,
    this.tags = const [],
    required this.createdAt,
  });

  factory ReviewModel.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final tags = rawTags is List
        ? rawTags.map((e) => e.toString()).toList()
        : <String>[];

    return ReviewModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      vendorId: (json['vendorId'] ?? json['vendor_id'] ?? '').toString(),
      orderId: (json['orderId'] ?? json['order_id'] ?? '').toString(),
      userId: (json['userId'] ?? json['user_id'] ?? '').toString(),
      userName: (json['userName'] ?? json['user_name'] ?? 'Customer').toString(),
      rating: (json['rating'] as num?)?.toDouble() ?? 5.0,
      comment: (json['comment'] ?? '').toString(),
      tags: tags,
      createdAt: _parseDate(json['createdAt'] ?? json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'vendorId': vendorId,
      'orderId': orderId,
      'userId': userId,
      'userName': userName,
      'rating': rating,
      'comment': comment,
      'tags': tags,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  ReviewModel copyWith({
    String? id,
    String? vendorId,
    String? orderId,
    String? userId,
    String? userName,
    double? rating,
    String? comment,
    List<String>? tags,
    DateTime? createdAt,
  }) {
    return ReviewModel(
      id: id ?? this.id,
      vendorId: vendorId ?? this.vendorId,
      orderId: orderId ?? this.orderId,
      userId: userId ?? this.userId,
      userName: userName ?? this.userName,
      rating: rating ?? this.rating,
      comment: comment ?? this.comment,
      tags: tags ?? this.tags,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static DateTime _parseDate(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return DateTime.now();
  }
}
