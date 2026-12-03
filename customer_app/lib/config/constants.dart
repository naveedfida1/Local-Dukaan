import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand Palette
  static const Color primaryGreen = Color(0xFF1B5E20);
  static const Color primaryGreenLight = Color(0xFF2E7D32);
  static const Color primaryGreenDark = Color(0xFF0D3B12);
  static const Color primaryGreenSurface = Color(0xFFE8F5E9);

  static const Color accentOrange = Color(0xFFFF6D00);
  static const Color accentOrangeLight = Color(0xFFFF9E40);
  static const Color accentOrangeSurface = Color(0xFFFFF3E0);

  // Neutrals
  static const Color background = Color(0xFFFAFAFA);
  static const Color surface = Colors.white;
  static const Color surfaceVariant = Color(0xFFF3F5F4);
  static const Color textPrimary = Color(0xFF1A1D1E);
  static const Color textSecondary = Color(0xFF5F666D);
  static const Color textMuted = Color(0xFF9AA1A8);
  static const Color border = Color(0xFFE6E9EC);
  static const Color shimmerBase = Color(0xFFE8ECEF);
  static const Color shimmerHighlight = Color(0xFFF7F9FA);

  // Semantic
  static const Color success = Color(0xFF2E7D32);
  static const Color successLight = Color(0xFFE8F5E9);
  static const Color warning = Color(0xFFF57C00);
  static const Color warningLight = Color(0xFFFFF3E0);
  static const Color error = Color(0xFFD32F2F);
  static const Color errorLight = Color(0xFFFFEBEE);
  static const Color info = Color(0xFF1976D2);
  static const Color infoLight = Color(0xFFE3F2FD);
  static const Color ratingGold = Color(0xFFFFB300);

  // Gradients
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1B5E20),
      Color(0xFF2E7D32),
      Color(0xFF144718),
    ],
  );

  static const LinearGradient accentGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFFF6D00),
      Color(0xFFFF8F00),
    ],
  );
}

class AppConstants {
  AppConstants._();

  static const String appName = 'LocalDukan';
  static const String appTagline = 'Your Neighborhood, Delivered Fresh';
  static const String currencySymbol = 'Rs.';
  static const String countryCode = '+92';

  // Role-based Demo Mobile Numbers (10-digit national format & full E.164)
  static const String demoCustomerDigits = '3001234567';
  static const String demoVendorDigits = '3011234567';
  static const String demoAdminDigits = '3021234567';
  static const String demoCustomerPhone = '+923001234567';
  static const String demoVendorPhone = '+923011234567';
  static const String demoAdminPhone = '+923021234567';
  static const String defaultRiderPhone = '+923007788990';

  // API Configuration (override with --dart-define=API_BASE_URL=...)
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000/api/v1',
  );

  static const Duration apiTimeout = Duration(seconds: 15);
  static const Duration otpTimeout = Duration(seconds: 60);

  // Default Coordinates (Lahore, Pakistan)
  static const double defaultLatitude = 31.5204;
  static const double defaultLongitude = 74.3587;
  static const String defaultCity = 'Lahore';
  static const String defaultArea = 'Gulberg III, Lahore';
  static const double defaultSearchRadiusKm = 5.0;

  // Delivery Fees
  static const double standardDeliveryFee = 50.0;
  static const double freeDeliveryThreshold = 1500.0;

  // SharedPreferences Keys
  static const String prefOnboardingSeen = 'onboarding_seen';
  static const String prefSelectedRole = 'selected_role';
  static const String prefAuthToken = 'auth_token';
  static const String prefUserJson = 'user_json';
  static const String prefCartJson = 'cart_json';
  static const String prefOrdersJson = 'orders_json';
  static const String prefSavedAddress = 'saved_address';
  static const String prefSavedLat = 'saved_lat';
  static const String prefSavedLng = 'saved_lng';
  static const String prefSelectedPayment = 'selected_payment';
  static const String prefNotificationsEnabled = 'notifications_enabled';
}

class ApiEndpoints {
  ApiEndpoints._();

  static const String login = '/auth/login';
  static const String verifyOtp = '/auth/verify-otp';
  static const String profile = '/users/profile';
  static const String updateFcmToken = '/users/fcm-token';
  static const String categories = '/categories';
  static const String vendors = '/vendors';
  static const String nearbyVendors = '/vendors/nearby';
  static String vendorDetail(String id) => '/vendors/$id';
  static String vendorProducts(String id) => '/vendors/$id/products';
  static const String searchProducts = '/products/search';
  static const String orders = '/orders';
  static String orderDetail(String id) => '/orders/$id';
  static const String reviews = '/reviews';
  static String vendorReviews(String vendorId) => '/vendors/$vendorId/reviews';
}
