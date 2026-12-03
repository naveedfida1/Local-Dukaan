import 'product_model.dart';

class CartItemModel {
  final ProductModel product;
  final int quantity;
  final String vendorName;
  final String specialNote;

  const CartItemModel({
    required this.product,
    required this.quantity,
    this.vendorName = '',
    this.specialNote = '',
  });

  double get lineTotal => product.effectivePrice * quantity;
  double get savings =>
      product.hasDiscount ? (product.price - product.effectivePrice) * quantity : 0.0;

  factory CartItemModel.fromJson(Map<String, dynamic> json) {
    final productJson = json['product'] as Map<String, dynamic>? ?? <String, dynamic>{};
    return CartItemModel(
      product: ProductModel.fromJson(productJson),
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      vendorName: (json['vendorName'] ?? json['vendor_name'] ?? '').toString(),
      specialNote: (json['specialNote'] ?? json['special_note'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'product': product.toJson(),
      'quantity': quantity,
      'vendorName': vendorName,
      'specialNote': specialNote,
    };
  }

  CartItemModel copyWith({
    ProductModel? product,
    int? quantity,
    String? vendorName,
    String? specialNote,
  }) {
    return CartItemModel(
      product: product ?? this.product,
      quantity: quantity ?? this.quantity,
      vendorName: vendorName ?? this.vendorName,
      specialNote: specialNote ?? this.specialNote,
    );
  }
}
