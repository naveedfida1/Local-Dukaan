import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/constants.dart';
import '../models/cart_item_model.dart';
import '../models/product_model.dart';

class CartProvider extends ChangeNotifier {
  final List<CartItemModel> _items = [];
  String? _activeVendorId;
  String? _activeVendorName;
  double _baseDeliveryFee = AppConstants.standardDeliveryFee;
  String _promoCode = '';
  double _promoDiscount = 0.0;

  List<CartItemModel> get items => List.unmodifiable(_items);
  String? get activeVendorId => _activeVendorId;
  String? get activeVendorName => _activeVendorName;
  String get promoCode => _promoCode;
  double get promoDiscount => _promoDiscount;

  bool get isEmpty => _items.isEmpty;
  int get totalItemCount => _items.fold(0, (sum, item) => sum + item.quantity);

  double get subtotal =>
      _items.fold(0.0, (sum, item) => sum + item.lineTotal);

  double get productSavings =>
      _items.fold(0.0, (sum, item) => sum + item.savings);

  double get deliveryFee {
    if (_items.isEmpty) return 0.0;
    if (subtotal >= AppConstants.freeDeliveryThreshold) return 0.0;
    return _baseDeliveryFee;
  }

  double get totalAmount {
    final total = subtotal + deliveryFee - _promoDiscount;
    return total < 0 ? 0.0 : total;
  }

  bool get qualifiesForFreeDelivery =>
      subtotal >= AppConstants.freeDeliveryThreshold;

  double get amountNeededForFreeDelivery {
    final diff = AppConstants.freeDeliveryThreshold - subtotal;
    return diff > 0 ? diff : 0.0;
  }

  int quantityForProduct(String productId) {
    for (final item in _items) {
      if (item.product.id == productId) return item.quantity;
    }
    return 0;
  }

  bool hasVendorConflict(String vendorId) {
    return _items.isNotEmpty &&
        _activeVendorId != null &&
        _activeVendorId != vendorId;
  }

  Future<void> restoreCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(AppConstants.prefCartJson);
      if (raw == null || raw.isEmpty) return;

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final rawItems = decoded['items'];
      if (rawItems is List) {
        _items
          ..clear()
          ..addAll(
            rawItems
                .whereType<Map<String, dynamic>>()
                .map(CartItemModel.fromJson),
          );
      }
      _activeVendorId = decoded['vendorId'] as String?;
      _activeVendorName = decoded['vendorName'] as String?;
      _baseDeliveryFee =
          (decoded['deliveryFee'] as num?)?.toDouble() ??
          AppConstants.standardDeliveryFee;
      notifyListeners();
    } catch (e) {
      debugPrint('Cart restore skipped: $e');
    }
  }

  Future<void> addItem(
    ProductModel product, {
    String? vendorName,
    double deliveryFee = AppConstants.standardDeliveryFee,
    bool replaceExistingCart = false,
  }) async {
    if (hasVendorConflict(product.vendorId)) {
      if (!replaceExistingCart) {
        return;
      }
      _items.clear();
      _promoCode = '';
      _promoDiscount = 0.0;
    }

    _activeVendorId = product.vendorId;
    _activeVendorName =
        (vendorName != null && vendorName.isNotEmpty)
            ? vendorName
            : product.vendorName;
    _baseDeliveryFee = deliveryFee;

    final existingIndex = _items.indexWhere((i) => i.product.id == product.id);
    if (existingIndex >= 0) {
      final current = _items[existingIndex];
      _items[existingIndex] = current.copyWith(quantity: current.quantity + 1);
    } else {
      _items.add(
        CartItemModel(
          product: product,
          quantity: 1,
          vendorName: _activeVendorName ?? '',
        ),
      );
    }

    _recalculatePromo();
    notifyListeners();
    await _saveCart();
  }

  Future<void> incrementQuantity(String productId) async {
    final index = _items.indexWhere((i) => i.product.id == productId);
    if (index < 0) return;

    final current = _items[index];
    _items[index] = current.copyWith(quantity: current.quantity + 1);
    _recalculatePromo();
    notifyListeners();
    await _saveCart();
  }

  Future<void> decrementQuantity(String productId) async {
    final index = _items.indexWhere((i) => i.product.id == productId);
    if (index < 0) return;

    final current = _items[index];
    if (current.quantity <= 1) {
      _items.removeAt(index);
    } else {
      _items[index] = current.copyWith(quantity: current.quantity - 1);
    }

    if (_items.isEmpty) {
      _activeVendorId = null;
      _activeVendorName = null;
      _promoCode = '';
      _promoDiscount = 0.0;
    } else {
      _recalculatePromo();
    }

    notifyListeners();
    await _saveCart();
  }

  Future<void> removeItem(String productId) async {
    _items.removeWhere((i) => i.product.id == productId);
    if (_items.isEmpty) {
      _activeVendorId = null;
      _activeVendorName = null;
      _promoCode = '';
      _promoDiscount = 0.0;
    } else {
      _recalculatePromo();
    }
    notifyListeners();
    await _saveCart();
  }

  String? applyPromoCode(String code) {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) {
      return 'Enter a promo code first.';
    }
    if (normalized == 'DUKAN50') {
      _promoCode = normalized;
      _promoDiscount = 50.0;
      notifyListeners();
      return null;
    }
    if (normalized == 'FRESH100') {
      if (subtotal < 600) {
        return 'FRESH100 requires a minimum subtotal of Rs. 600.';
      }
      _promoCode = normalized;
      _promoDiscount = 100.0;
      notifyListeners();
      return null;
    }
    if (normalized == 'WELCOME') {
      _promoCode = normalized;
      _promoDiscount = (subtotal * 0.10).clamp(0.0, 150.0).roundToDouble();
      notifyListeners();
      return null;
    }
    return 'Invalid promo code. Try DUKAN50 or FRESH100.';
  }

  void clearPromoCode() {
    _promoCode = '';
    _promoDiscount = 0.0;
    notifyListeners();
  }

  void _recalculatePromo() {
    if (_promoCode == 'WELCOME') {
      _promoDiscount = (subtotal * 0.10).clamp(0.0, 150.0).roundToDouble();
    } else if (_promoCode == 'FRESH100' && subtotal < 600) {
      _promoCode = '';
      _promoDiscount = 0.0;
    }
  }

  Future<void> clearCart() async {
    _items.clear();
    _activeVendorId = null;
    _activeVendorName = null;
    _promoCode = '';
    _promoDiscount = 0.0;
    notifyListeners();
    await _saveCart();
  }

  Future<void> _saveCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AppConstants.prefCartJson,
        jsonEncode({
          'vendorId': _activeVendorId,
          'vendorName': _activeVendorName,
          'deliveryFee': _baseDeliveryFee,
          'items': _items.map((e) => e.toJson()).toList(),
        }),
      );
    } catch (e) {
      debugPrint('Cart save failed: $e');
    }
  }
}
