import 'package:flutter/foundation.dart';

import '../config/constants.dart';
import '../models/category_model.dart';
import '../models/review_model.dart';
import '../models/vendor_model.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../services/mock_data_service.dart';

enum VendorSortOption { nearest, topRated, fastestDelivery }

class VendorProvider extends ChangeNotifier {
  final ApiService _apiService = ApiService.instance;
  final LocationService _locationService = LocationService();

  List<CategoryModel> _categories = [];
  List<VendorModel> _vendors = [];
  final Map<String, List<ReviewModel>> _reviewsByVendor = {};

  String _selectedCategoryId = 'all';
  String _searchQuery = '';
  bool _openNowOnly = false;
  double _maxDistanceKm = 15.0;
  double _minRating = 0.0;
  VendorSortOption _sortOption = VendorSortOption.nearest;

  bool _isLoading = false;
  String? _errorMessage;

  List<CategoryModel> get categories => _categories;
  List<VendorModel> get allVendors => _vendors;
  String get selectedCategoryId => _selectedCategoryId;
  String get searchQuery => _searchQuery;
  bool get openNowOnly => _openNowOnly;
  double get maxDistanceKm => _maxDistanceKm;
  double get minRating => _minRating;
  VendorSortOption get sortOption => _sortOption;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<VendorModel> get featuredVendors =>
      _vendors.where((v) => v.isFeatured).toList();

  List<VendorModel> get filteredVendors {
    final q = _searchQuery.trim().toLowerCase();

    final list = _vendors.where((v) {
      if (_selectedCategoryId != 'all' && v.categoryId != _selectedCategoryId) {
        return false;
      }
      if (_openNowOnly && !v.isOpen) {
        return false;
      }
      if (v.distanceKm > _maxDistanceKm) {
        return false;
      }
      if (v.rating < _minRating) {
        return false;
      }
      if (q.isNotEmpty) {
        final matchesName = v.name.toLowerCase().contains(q);
        final matchesCat = v.categoryName.toLowerCase().contains(q);
        final matchesArea = v.area.toLowerCase().contains(q);
        final matchesTags = v.tags.any((t) => t.toLowerCase().contains(q));
        if (!matchesName && !matchesCat && !matchesArea && !matchesTags) {
          return false;
        }
      }
      return true;
    }).toList();

    switch (_sortOption) {
      case VendorSortOption.nearest:
        list.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
        break;
      case VendorSortOption.topRated:
        list.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case VendorSortOption.fastestDelivery:
        list.sort(
          (a, b) => a.deliveryTimeMinutes.compareTo(b.deliveryTimeMinutes),
        );
        break;
    }

    return list;
  }

  Future<void> loadVendors({
    double? customerLat,
    double? customerLng,
    bool forceRefresh = false,
  }) async {
    if (_vendors.isNotEmpty && !forceRefresh) return;

    _isLoading = true;
    _errorMessage = null;
    _seedMockVendors(customerLat: customerLat, customerLng: customerLng);
    _seedSampleReviews();
    _syncCategoryCounts();
    notifyListeners();

    try {
      await _fetchFromApi(customerLat: customerLat, customerLng: customerLng);
    } catch (e) {
      debugPrint('API vendors fallback to neighborhood catalog: $e');
      if (_vendors.isEmpty) {
        _seedMockVendors(customerLat: customerLat, customerLng: customerLng);
      }
    }

    _seedSampleReviews();
    _syncCategoryCounts();
    _isLoading = false;
    notifyListeners();
  }

  void _seedMockVendors({double? customerLat, double? customerLng}) {
    _categories = List<CategoryModel>.from(MockDataService.categories);
    _vendors = MockDataService.vendors.map((vendor) {
      if (customerLat == null || customerLng == null) return vendor;
      final distance = _locationService.calculateDistanceKm(
        customerLat,
        customerLng,
        vendor.latitude,
        vendor.longitude,
      );
      return vendor.copyWith(distanceKm: distance);
    }).toList();
  }

  void _syncCategoryCounts() {
    if (_categories.isEmpty) return;
    _categories = _categories.map((cat) {
      final count = cat.id == 'all'
          ? _vendors.length
          : _vendors.where((v) => v.categoryId == cat.id).length;
      return cat.copyWith(vendorCount: count);
    }).toList();
  }

  Future<void> _fetchFromApi({double? customerLat, double? customerLng}) async {
    final catResponse = await _apiService.get(ApiEndpoints.categories);
    final vendorResponse = await _apiService.get(
      ApiEndpoints.nearbyVendors,
      queryParameters: {'lat': ?customerLat, 'lng': ?customerLng},
    );

    final catData = catResponse.data;
    final vendorData = vendorResponse.data;

    if (catData is Map<String, dynamic> && catData['data'] is List) {
      _categories = (catData['data'] as List)
          .whereType<Map<String, dynamic>>()
          .map(CategoryModel.fromJson)
          .toList();
    } else if (catData is List) {
      _categories = catData
          .whereType<Map<String, dynamic>>()
          .map(CategoryModel.fromJson)
          .toList();
    }

    if (vendorData is Map<String, dynamic> && vendorData['data'] is List) {
      _vendors = (vendorData['data'] as List)
          .whereType<Map<String, dynamic>>()
          .map(VendorModel.fromJson)
          .toList();
    } else if (vendorData is List) {
      _vendors = vendorData
          .whereType<Map<String, dynamic>>()
          .map(VendorModel.fromJson)
          .toList();
    }

    if (_categories.isEmpty) {
      _categories = List<CategoryModel>.from(MockDataService.categories);
    }
    if (_vendors.isEmpty) {
      throw Exception('No vendors returned from server');
    }
  }

  void _seedSampleReviews() {
    if (_reviewsByVendor.isNotEmpty) return;
    for (final review in MockDataService.sampleReviews) {
      _reviewsByVendor.putIfAbsent(review.vendorId, () => []).add(review);
    }
  }

  void selectCategory(String categoryId) {
    _selectedCategoryId = categoryId;
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void updateFilters({
    bool? openNowOnly,
    double? maxDistanceKm,
    double? minRating,
    VendorSortOption? sortOption,
    String? categoryId,
  }) {
    if (openNowOnly != null) _openNowOnly = openNowOnly;
    if (maxDistanceKm != null) _maxDistanceKm = maxDistanceKm;
    if (minRating != null) _minRating = minRating;
    if (sortOption != null) _sortOption = sortOption;
    if (categoryId != null) _selectedCategoryId = categoryId;
    notifyListeners();
  }

  void resetFilters() {
    _selectedCategoryId = 'all';
    _searchQuery = '';
    _openNowOnly = false;
    _maxDistanceKm = 15.0;
    _minRating = 0.0;
    _sortOption = VendorSortOption.nearest;
    notifyListeners();
  }

  void toggleVendorOpenStatus(String vendorId) {
    final idx = _vendors.indexWhere((v) => v.id == vendorId);
    if (idx < 0) return;
    _vendors[idx] = _vendors[idx].copyWith(isOpen: !_vendors[idx].isOpen);
    notifyListeners();
  }

  void toggleVendorVerified(String vendorId) {
    final idx = _vendors.indexWhere((v) => v.id == vendorId);
    if (idx < 0) return;
    _vendors[idx] = _vendors[idx].copyWith(
      isVerified: !_vendors[idx].isVerified,
    );
    notifyListeners();
  }

  void toggleVendorFeatured(String vendorId) {
    final idx = _vendors.indexWhere((v) => v.id == vendorId);
    if (idx < 0) return;
    _vendors[idx] = _vendors[idx].copyWith(
      isFeatured: !_vendors[idx].isFeatured,
    );
    notifyListeners();
  }

  void updateVendor(VendorModel updated) {
    final idx = _vendors.indexWhere((v) => v.id == updated.id);
    if (idx >= 0) {
      _vendors[idx] = updated;
    } else {
      _vendors.add(updated);
    }
    _syncCategoryCounts();
    notifyListeners();
  }

  void addVendor(VendorModel vendor) {
    _vendors.insert(0, vendor);
    _syncCategoryCounts();
    notifyListeners();
  }

  VendorModel? getVendorById(String id) {
    for (final v in _vendors) {
      if (v.id == id) return v;
    }
    return null;
  }

  List<ReviewModel> reviewsForVendor(String vendorId) {
    return List<ReviewModel>.unmodifiable(
      _reviewsByVendor[vendorId] ?? const [],
    );
  }

  Future<bool> submitReview(ReviewModel review) async {
    try {
      await _apiService.post(ApiEndpoints.reviews, data: review.toJson());
    } catch (e) {
      debugPrint('Review API skipped (local saved): $e');
    }

    _reviewsByVendor.putIfAbsent(review.vendorId, () => []).insert(0, review);

    final idx = _vendors.indexWhere((v) => v.id == review.vendorId);
    if (idx >= 0) {
      final current = _vendors[idx];
      final newCount = current.reviewCount + 1;
      final newAvg =
          ((current.rating * current.reviewCount) + review.rating) / newCount;
      _vendors[idx] = current.copyWith(
        rating: double.parse(newAvg.toStringAsFixed(1)),
        reviewCount: newCount,
      );
    }

    notifyListeners();
    return true;
  }
}
