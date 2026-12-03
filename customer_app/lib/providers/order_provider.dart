import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/constants.dart';
import '../models/cart_item_model.dart';
import '../models/order_model.dart';
import '../models/vendor_model.dart';
import '../services/api_service.dart';
import '../services/mock_data_service.dart';

class OrderProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService.instance;

  List<OrderModel> _orders = [];
  PaymentMethodType _selectedPaymentMethod = PaymentMethodType.cod;
  String _walletPhone = '';
  bool _isLoading = false;
  bool _isPlacingOrder = false;
  String? _errorMessage;

  List<OrderModel> get orders => List.unmodifiable(_orders);
  List<OrderModel> get activeOrders =>
      _orders.where((o) => o.status.isActive).toList();
  List<OrderModel> get pastOrders =>
      _orders.where((o) => !o.status.isActive).toList();

  List<OrderModel> ordersForVendor(String vendorId) =>
      _orders.where((o) => o.vendorId == vendorId).toList();

  PaymentMethodType get selectedPaymentMethod => _selectedPaymentMethod;
  String get walletPhone => _walletPhone;
  bool get isLoading => _isLoading;
  bool get isPlacingOrder => _isPlacingOrder;
  String? get errorMessage => _errorMessage;

  Future<void> loadOrders(String userId, {bool forceRefresh = false}) async {
    if (_orders.isNotEmpty && !forceRefresh) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    final savedPayment = prefs.getString(AppConstants.prefSelectedPayment);
    if (savedPayment != null) {
      _selectedPaymentMethod = PaymentMethodTypeX.fromString(savedPayment);
    }

    final localJson = prefs.getString(AppConstants.prefOrdersJson);
    if (localJson != null && localJson.isNotEmpty) {
      try {
        final decoded = jsonDecode(localJson) as List<dynamic>;
        _orders = decoded
            .whereType<Map<String, dynamic>>()
            .map(OrderModel.fromJson)
            .toList();
      } catch (_) {
        _orders = MockDataService.initialOrders(userId);
      }
    } else {
      _orders = MockDataService.initialOrders(userId);
    }
    notifyListeners();

    try {
      final response = await _apiService.get(ApiEndpoints.orders);
      final raw = response.data;
      List<OrderModel> remoteOrders = [];
      if (raw is Map<String, dynamic> && raw['data'] is List) {
        remoteOrders = (raw['data'] as List)
            .whereType<Map<String, dynamic>>()
            .map(OrderModel.fromJson)
            .toList();
      } else if (raw is List) {
        remoteOrders = raw
            .whereType<Map<String, dynamic>>()
            .map(OrderModel.fromJson)
            .toList();
      }
      if (remoteOrders.isNotEmpty) {
        _orders = remoteOrders;
        await _persistOrders();
        _isLoading = false;
        notifyListeners();
        return;
      }
    } catch (_) {
      // Fall back cleanly to locally stored or demo orders
    }

    if (localJson == null || localJson.isEmpty) {
      await _persistOrders();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<void> setPaymentMethod(
    PaymentMethodType method, {
    String? walletPhone,
  }) async {
    _selectedPaymentMethod = method;
    if (walletPhone != null) {
      _walletPhone = walletPhone;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefSelectedPayment, method.name);
    notifyListeners();
  }

  Future<OrderModel?> placeOrder({
    required String userId,
    String customerName = 'Customer',
    String customerPhone = '',
    required VendorModel vendor,
    required List<CartItemModel> items,
    required double subtotal,
    required double deliveryFee,
    required double discount,
    required double totalAmount,
    required String deliveryAddress,
    required double deliveryLat,
    required double deliveryLng,
    String deliveryNote = '',
  }) async {
    _isPlacingOrder = true;
    _errorMessage = null;
    notifyListeners();

    final orderNum = 1050 + Random().nextInt(8900);
    final now = DateTime.now();

    final newOrder = OrderModel(
      id: 'ord_${now.millisecondsSinceEpoch}',
      orderNumber: '#LD-$orderNum',
      userId: userId,
      customerName: customerName,
      customerPhone: customerPhone,
      vendorId: vendor.id,
      vendorName: vendor.name,
      vendorAddress: vendor.address,
      vendorImageUrl: vendor.bannerUrl,
      items: List<CartItemModel>.from(items),
      subtotal: subtotal,
      deliveryFee: deliveryFee,
      discount: discount,
      totalAmount: totalAmount,
      status: OrderStatus.confirmed,
      paymentMethod: _selectedPaymentMethod,
      paymentStatus: _selectedPaymentMethod == PaymentMethodType.cod
          ? 'Pay on Delivery'
          : 'Paid via ${_selectedPaymentMethod.title}',
      deliveryAddress: deliveryAddress,
      deliveryNote: deliveryNote,
      deliveryLatitude: deliveryLat,
      deliveryLongitude: deliveryLng,
      vendorLatitude: vendor.latitude,
      vendorLongitude: vendor.longitude,
      riderName: 'Zain Abbas',
      riderPhone: AppConstants.defaultRiderPhone,
      estimatedMinutes: vendor.deliveryTimeMinutes,
      createdAt: now,
      updatedAt: now,
    );

    try {
      await _apiService.post(ApiEndpoints.orders, data: newOrder.toJson());
    } catch (e) {
      debugPrint('Order API fallback to local persistence: $e');
    }

    _orders.insert(0, newOrder);
    await _persistOrders();

    _isPlacingOrder = false;
    notifyListeners();
    return newOrder;
  }

  OrderModel? getOrderById(String orderId) {
    for (final order in _orders) {
      if (order.id == orderId) return order;
    }
    return null;
  }

  Future<void> advanceOrderStatus(String orderId) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return;

    final current = _orders[idx];
    OrderStatus nextStatus;
    int eta;
    switch (current.status) {
      case OrderStatus.confirmed:
        nextStatus = OrderStatus.preparing;
        eta = (current.estimatedMinutes * 0.7).round().clamp(5, 30);
        break;
      case OrderStatus.preparing:
        nextStatus = OrderStatus.outForDelivery;
        eta = (current.estimatedMinutes * 0.4).round().clamp(4, 18);
        break;
      case OrderStatus.outForDelivery:
        nextStatus = OrderStatus.delivered;
        eta = 0;
        break;
      case OrderStatus.delivered:
      case OrderStatus.cancelled:
        return;
    }

    _orders[idx] = current.copyWith(
      status: nextStatus,
      estimatedMinutes: eta,
      paymentStatus: nextStatus == OrderStatus.delivered
          ? 'Paid'
          : current.paymentStatus,
      updatedAt: DateTime.now(),
    );

    await _persistOrders();
    notifyListeners();
  }

  Future<void> updateOrderStatus(
    String orderId,
    OrderStatus newStatus, {
    String? riderName,
    String? riderPhone,
  }) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return;

    final current = _orders[idx];
    final eta =
        newStatus == OrderStatus.delivered || newStatus == OrderStatus.cancelled
        ? 0
        : newStatus == OrderStatus.outForDelivery
        ? 10
        : current.estimatedMinutes;

    _orders[idx] = current.copyWith(
      status: newStatus,
      riderName: riderName ?? current.riderName,
      riderPhone: riderPhone ?? current.riderPhone,
      estimatedMinutes: eta,
      paymentStatus: newStatus == OrderStatus.delivered
          ? 'Paid'
          : (newStatus == OrderStatus.cancelled
                ? 'Cancelled'
                : current.paymentStatus),
      updatedAt: DateTime.now(),
    );

    await _persistOrders();
    notifyListeners();
  }

  Future<void> cancelOrder(String orderId) =>
      updateOrderStatus(orderId, OrderStatus.cancelled);

  Future<void> markOrderReviewed(String orderId) async {
    final idx = _orders.indexWhere((o) => o.id == orderId);
    if (idx < 0) return;

    _orders[idx] = _orders[idx].copyWith(isReviewed: true);
    await _persistOrders();
    notifyListeners();
  }

  Future<void> _persistOrders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AppConstants.prefOrdersJson,
        jsonEncode(_orders.map((o) => o.toJson()).toList()),
      );
    } catch (e) {
      debugPrint('Persist orders failed: $e');
    }
  }
}
