import 'package:flutter/foundation.dart';

import '../config/constants.dart';
import '../models/product_model.dart';
import '../services/api_service.dart';
import '../services/mock_data_service.dart';

class ProductProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService.instance;

  final Map<String, List<ProductModel>> _productsByVendor = {};
  List<ProductModel> _allProducts = [];
  bool _isLoading = false;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  List<ProductModel> get allProducts => _allProducts;

  List<ProductModel> productsForVendor(String vendorId) {
    if (_productsByVendor.containsKey(vendorId)) {
      return _productsByVendor[vendorId]!;
    }
    if (_allProducts.isNotEmpty) {
      return _allProducts.where((p) => p.vendorId == vendorId).toList();
    }
    return const [];
  }

  List<String> productCategoriesForVendor(String vendorId) {
    final products = productsForVendor(vendorId);
    final categories = <String>{'All'};
    for (final p in products) {
      if (p.categoryName.isNotEmpty) {
        categories.add(p.categoryName);
      }
    }
    return categories.toList();
  }

  void _rebuildVendorIndex() {
    _productsByVendor.clear();
    for (final product in _allProducts) {
      _productsByVendor.putIfAbsent(product.vendorId, () => []).add(product);
    }
  }

  Future<void> loadAllProducts({bool forceRefresh = false}) async {
    if (_allProducts.isNotEmpty && !forceRefresh) return;
    _allProducts = List<ProductModel>.from(MockDataService.products);
    _rebuildVendorIndex();
    notifyListeners();
  }

  Future<void> fetchVendorProducts(
    String vendorId, {
    bool forceRefresh = false,
  }) async {
    if (_productsByVendor.containsKey(vendorId) && !forceRefresh) {
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final response =
          await _apiService.get(ApiEndpoints.vendorProducts(vendorId));
      final raw = response.data;
      List<ProductModel> parsed = [];
      if (raw is Map<String, dynamic> && raw['data'] is List) {
        parsed = (raw['data'] as List)
            .whereType<Map<String, dynamic>>()
            .map(ProductModel.fromJson)
            .toList();
      } else if (raw is List) {
        parsed = raw
            .whereType<Map<String, dynamic>>()
            .map(ProductModel.fromJson)
            .toList();
      }
      if (parsed.isEmpty) {
        throw Exception('No products returned');
      }
      _productsByVendor[vendorId] = parsed;
    } catch (_) {
      if (_allProducts.isEmpty) {
        _allProducts = List<ProductModel>.from(MockDataService.products);
      }
      _productsByVendor[vendorId] =
          _allProducts.where((p) => p.vendorId == vendorId).toList();
    }

    if (_allProducts.isEmpty) {
      _allProducts = List<ProductModel>.from(MockDataService.products);
    }
    _isLoading = false;
    notifyListeners();
  }

  void toggleProductAvailability(String productId) {
    final idx = _allProducts.indexWhere((p) => p.id == productId);
    if (idx < 0) return;
    final updated = _allProducts[idx].copyWith(
      isAvailable: !_allProducts[idx].isAvailable,
    );
    _allProducts[idx] = updated;
    _rebuildVendorIndex();
    notifyListeners();
  }

  void addProduct(ProductModel product) {
    _allProducts.insert(0, product);
    _rebuildVendorIndex();
    notifyListeners();
  }

  void updateProduct(ProductModel updated) {
    final idx = _allProducts.indexWhere((p) => p.id == updated.id);
    if (idx >= 0) {
      _allProducts[idx] = updated;
    } else {
      _allProducts.insert(0, updated);
    }
    _rebuildVendorIndex();
    notifyListeners();
  }

  void deleteProduct(String productId) {
    _allProducts.removeWhere((p) => p.id == productId);
    _rebuildVendorIndex();
    notifyListeners();
  }

  List<ProductModel> searchProducts({
    required String query,
    String? categoryId,
    bool discountedOnly = false,
    String sortBy = 'relevance',
  }) {
    if (_allProducts.isEmpty) {
      _allProducts = List<ProductModel>.from(MockDataService.products);
      _rebuildVendorIndex();
    }

    final q = query.trim().toLowerCase();
    final filtered = _allProducts.where((p) {
      if (categoryId != null &&
          categoryId != 'all' &&
          p.categoryId != categoryId) {
        return false;
      }
      if (discountedOnly && !p.hasDiscount) {
        return false;
      }
      if (q.isNotEmpty) {
        final hitName = p.name.toLowerCase().contains(q);
        final hitUrdu = p.urduName.toLowerCase().contains(q);
        final hitCat = p.categoryName.toLowerCase().contains(q);
        final hitVendor = p.vendorName.toLowerCase().contains(q);
        if (!hitName && !hitUrdu && !hitCat && !hitVendor) {
          return false;
        }
      }
      return true;
    }).toList();

    switch (sortBy) {
      case 'price_low':
        filtered.sort((a, b) => a.effectivePrice.compareTo(b.effectivePrice));
        break;
      case 'price_high':
        filtered.sort((a, b) => b.effectivePrice.compareTo(a.effectivePrice));
        break;
      default:
        break;
    }

    return filtered;
  }
}
