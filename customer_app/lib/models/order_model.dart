import 'cart_item_model.dart';

enum OrderStatus {
  confirmed,
  preparing,
  outForDelivery,
  delivered,
  cancelled,
}

enum PaymentMethodType {
  cod,
  jazzcash,
  easypaisa,
}

extension OrderStatusX on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.confirmed:
        return 'Confirmed';
      case OrderStatus.preparing:
        return 'Preparing';
      case OrderStatus.outForDelivery:
        return 'Out for Delivery';
      case OrderStatus.delivered:
        return 'Delivered';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  int get stepIndex {
    switch (this) {
      case OrderStatus.confirmed:
        return 0;
      case OrderStatus.preparing:
        return 1;
      case OrderStatus.outForDelivery:
        return 2;
      case OrderStatus.delivered:
        return 3;
      case OrderStatus.cancelled:
        return -1;
    }
  }

  bool get isActive =>
      this != OrderStatus.delivered && this != OrderStatus.cancelled;

  static OrderStatus fromString(String value) {
    final normalized = value.toLowerCase().replaceAll('_', '').replaceAll(' ', '');
    switch (normalized) {
      case 'confirmed':
      case 'accepted':
      case 'pending':
        return OrderStatus.confirmed;
      case 'preparing':
      case 'packing':
        return OrderStatus.preparing;
      case 'outfordelivery':
      case 'ontheway':
      case 'dispatched':
        return OrderStatus.outForDelivery;
      case 'delivered':
      case 'completed':
        return OrderStatus.delivered;
      case 'cancelled':
      case 'rejected':
        return OrderStatus.cancelled;
      default:
        return OrderStatus.confirmed;
    }
  }
}

extension PaymentMethodTypeX on PaymentMethodType {
  String get title {
    switch (this) {
      case PaymentMethodType.cod:
        return 'Cash on Delivery';
      case PaymentMethodType.jazzcash:
        return 'JazzCash';
      case PaymentMethodType.easypaisa:
        return 'EasyPaisa';
    }
  }

  String get subtitle {
    switch (this) {
      case PaymentMethodType.cod:
        return 'Pay cash to rider at your doorstep';
      case PaymentMethodType.jazzcash:
        return 'Pay securely via JazzCash Mobile Account';
      case PaymentMethodType.easypaisa:
        return 'Instant checkout with EasyPaisa Wallet';
    }
  }

  static PaymentMethodType fromString(String value) {
    final normalized = value.toLowerCase();
    if (normalized.contains('jazz')) return PaymentMethodType.jazzcash;
    if (normalized.contains('easy')) return PaymentMethodType.easypaisa;
    return PaymentMethodType.cod;
  }
}

class OrderModel {
  final String id;
  final String orderNumber;
  final String userId;
  final String customerName;
  final String customerPhone;
  final String vendorId;
  final String vendorName;
  final String vendorAddress;
  final String vendorImageUrl;
  final List<CartItemModel> items;
  final double subtotal;
  final double deliveryFee;
  final double discount;
  final double totalAmount;
  final OrderStatus status;
  final PaymentMethodType paymentMethod;
  final String paymentStatus;
  final String deliveryAddress;
  final String deliveryNote;
  final double deliveryLatitude;
  final double deliveryLongitude;
  final double vendorLatitude;
  final double vendorLongitude;
  final String? riderName;
  final String? riderPhone;
  final int estimatedMinutes;
  final bool isReviewed;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const OrderModel({
    required this.id,
    required this.orderNumber,
    required this.userId,
    this.customerName = 'Customer',
    this.customerPhone = '',
    required this.vendorId,
    required this.vendorName,
    this.vendorAddress = '',
    this.vendorImageUrl = '',
    required this.items,
    required this.subtotal,
    required this.deliveryFee,
    this.discount = 0.0,
    required this.totalAmount,
    required this.status,
    required this.paymentMethod,
    this.paymentStatus = 'Pending',
    required this.deliveryAddress,
    this.deliveryNote = '',
    this.deliveryLatitude = 31.5204,
    this.deliveryLongitude = 74.3587,
    this.vendorLatitude = 31.5150,
    this.vendorLongitude = 74.3520,
    this.riderName,
    this.riderPhone,
    this.estimatedMinutes = 25,
    this.isReviewed = false,
    required this.createdAt,
    this.updatedAt,
  });

  int get totalItemCount => items.fold(0, (sum, item) => sum + item.quantity);

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map<String, dynamic>>()
            .map(CartItemModel.fromJson)
            .toList()
        : <CartItemModel>[];

    return OrderModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      orderNumber: (json['orderNumber'] ?? json['order_number'] ?? '#LD-1001').toString(),
      userId: (json['userId'] ?? json['user_id'] ?? '').toString(),
      customerName: (json['customerName'] ?? json['customer_name'] ?? 'Customer').toString(),
      customerPhone: (json['customerPhone'] ?? json['customer_phone'] ?? '').toString(),
      vendorId: (json['vendorId'] ?? json['vendor_id'] ?? '').toString(),
      vendorName: (json['vendorName'] ?? json['vendor_name'] ?? '').toString(),
      vendorAddress: (json['vendorAddress'] ?? json['vendor_address'] ?? '').toString(),
      vendorImageUrl: (json['vendorImageUrl'] ?? json['vendor_image_url'] ?? '').toString(),
      items: items,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      deliveryFee: (json['deliveryFee'] as num?)?.toDouble() ??
          (json['delivery_fee'] as num?)?.toDouble() ??
          0.0,
      discount: (json['discount'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['totalAmount'] as num?)?.toDouble() ??
          (json['total_amount'] as num?)?.toDouble() ??
          0.0,
      status: OrderStatusX.fromString((json['status'] ?? 'confirmed').toString()),
      paymentMethod: PaymentMethodTypeX.fromString(
        (json['paymentMethod'] ?? json['payment_method'] ?? 'cod').toString(),
      ),
      paymentStatus: (json['paymentStatus'] ?? json['payment_status'] ?? 'Pending').toString(),
      deliveryAddress: (json['deliveryAddress'] ?? json['delivery_address'] ?? '').toString(),
      deliveryNote: (json['deliveryNote'] ?? json['delivery_note'] ?? '').toString(),
      deliveryLatitude: (json['deliveryLatitude'] as num?)?.toDouble() ?? 31.5204,
      deliveryLongitude: (json['deliveryLongitude'] as num?)?.toDouble() ?? 74.3587,
      vendorLatitude: (json['vendorLatitude'] as num?)?.toDouble() ?? 31.5150,
      vendorLongitude: (json['vendorLongitude'] as num?)?.toDouble() ?? 74.3520,
      riderName: json['riderName'] as String? ?? json['rider_name'] as String?,
      riderPhone: json['riderPhone'] as String? ?? json['rider_phone'] as String?,
      estimatedMinutes: (json['estimatedMinutes'] as num?)?.toInt() ?? 25,
      isReviewed: json['isReviewed'] as bool? ?? json['is_reviewed'] as bool? ?? false,
      createdAt: _parseDate(json['createdAt'] ?? json['created_at']) ?? DateTime.now(),
      updatedAt: _parseDate(json['updatedAt'] ?? json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'orderNumber': orderNumber,
      'userId': userId,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'vendorId': vendorId,
      'vendorName': vendorName,
      'vendorAddress': vendorAddress,
      'vendorImageUrl': vendorImageUrl,
      'items': items.map((e) => e.toJson()).toList(),
      'subtotal': subtotal,
      'deliveryFee': deliveryFee,
      'discount': discount,
      'totalAmount': totalAmount,
      'status': status.name,
      'paymentMethod': paymentMethod.name,
      'paymentStatus': paymentStatus,
      'deliveryAddress': deliveryAddress,
      'deliveryNote': deliveryNote,
      'deliveryLatitude': deliveryLatitude,
      'deliveryLongitude': deliveryLongitude,
      'vendorLatitude': vendorLatitude,
      'vendorLongitude': vendorLongitude,
      'riderName': riderName,
      'riderPhone': riderPhone,
      'estimatedMinutes': estimatedMinutes,
      'isReviewed': isReviewed,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  OrderModel copyWith({
    String? id,
    String? orderNumber,
    String? userId,
    String? customerName,
    String? customerPhone,
    String? vendorId,
    String? vendorName,
    String? vendorAddress,
    String? vendorImageUrl,
    List<CartItemModel>? items,
    double? subtotal,
    double? deliveryFee,
    double? discount,
    double? totalAmount,
    OrderStatus? status,
    PaymentMethodType? paymentMethod,
    String? paymentStatus,
    String? deliveryAddress,
    String? deliveryNote,
    double? deliveryLatitude,
    double? deliveryLongitude,
    double? vendorLatitude,
    double? vendorLongitude,
    String? riderName,
    String? riderPhone,
    int? estimatedMinutes,
    bool? isReviewed,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return OrderModel(
      id: id ?? this.id,
      orderNumber: orderNumber ?? this.orderNumber,
      userId: userId ?? this.userId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      vendorId: vendorId ?? this.vendorId,
      vendorName: vendorName ?? this.vendorName,
      vendorAddress: vendorAddress ?? this.vendorAddress,
      vendorImageUrl: vendorImageUrl ?? this.vendorImageUrl,
      items: items ?? this.items,
      subtotal: subtotal ?? this.subtotal,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      discount: discount ?? this.discount,
      totalAmount: totalAmount ?? this.totalAmount,
      status: status ?? this.status,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      deliveryAddress: deliveryAddress ?? this.deliveryAddress,
      deliveryNote: deliveryNote ?? this.deliveryNote,
      deliveryLatitude: deliveryLatitude ?? this.deliveryLatitude,
      deliveryLongitude: deliveryLongitude ?? this.deliveryLongitude,
      vendorLatitude: vendorLatitude ?? this.vendorLatitude,
      vendorLongitude: vendorLongitude ?? this.vendorLongitude,
      riderName: riderName ?? this.riderName,
      riderPhone: riderPhone ?? this.riderPhone,
      estimatedMinutes: estimatedMinutes ?? this.estimatedMinutes,
      isReviewed: isReviewed ?? this.isReviewed,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }
}
