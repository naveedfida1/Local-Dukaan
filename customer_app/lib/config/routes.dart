import 'package:flutter/material.dart';

import '../config/constants.dart';
import '../models/order_model.dart';
import '../models/user_model.dart';
import '../models/vendor_model.dart';
import '../screens/admin_panel/admin_dashboard_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/otp_verification_screen.dart';
import '../screens/auth/role_selection_screen.dart';
import '../screens/cart/cart_screen.dart';
import '../screens/home/home_screen.dart';
import '../screens/home/search_screen.dart';
import '../screens/onboarding/onboarding_screen.dart';
import '../screens/order/checkout_screen.dart';
import '../screens/order/order_history_screen.dart';
import '../screens/order/order_tracking_screen.dart';
import '../screens/payment/payment_screen.dart';
import '../screens/profile/edit_profile_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/reviews/review_screen.dart';
import '../screens/splash_screen.dart';
import '../screens/vendor/vendor_detail_screen.dart';
import '../screens/vendor/vendor_products_screen.dart';
import '../screens/vendor_panel/vendor_dashboard_screen.dart';

enum RouteTransitionType {
  slideRight,
  slideUp,
  fade,
}

class AppRoutes {
  AppRoutes._();

  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String roleSelection = '/role-selection';
  static const String login = '/login';
  static const String otpVerification = '/otp-verification';
  static const String home = '/home';
  static const String vendorDashboard = '/vendor-dashboard';
  static const String adminDashboard = '/admin-dashboard';
  static const String search = '/search';
  static const String vendorDetail = '/vendor-detail';
  static const String vendorProducts = '/vendor-products';
  static const String cart = '/cart';
  static const String checkout = '/checkout';
  static const String orderTracking = '/order-tracking';
  static const String orderHistory = '/order-history';
  static const String payment = '/payment';
  static const String profile = '/profile';
  static const String editProfile = '/edit-profile';
  static const String review = '/review';

  static String homeRouteForRole(UserRole role) {
    switch (role) {
      case UserRole.customer:
        return home;
      case UserRole.vendor:
        return vendorDashboard;
      case UserRole.admin:
        return adminDashboard;
    }
  }

  static Route<dynamic> onGenerateRoute(RouteSettings settings) {
    final args = settings.arguments;

    switch (settings.name) {
      case splash:
        return _buildRoute(
          const SplashScreen(),
          settings,
          transition: RouteTransitionType.fade,
        );
      case onboarding:
        return _buildRoute(
          const OnboardingScreen(),
          settings,
          transition: RouteTransitionType.fade,
        );
      case roleSelection:
        return _buildRoute(
          const RoleSelectionScreen(),
          settings,
          transition: RouteTransitionType.fade,
        );
      case login:
        return _buildRoute(
          const LoginScreen(),
          settings,
          transition: RouteTransitionType.fade,
        );
      case otpVerification:
        final map = args is Map<String, dynamic> ? args : <String, dynamic>{};
        return _buildRoute(
          OtpVerificationScreen(
            phoneNumber:
                (map['phoneNumber'] as String?) ?? AppConstants.demoCustomerPhone,
            verificationId: map['verificationId'] as String?,
          ),
          settings,
        );
      case home:
        return _buildRoute(
          const HomeScreen(),
          settings,
          transition: RouteTransitionType.fade,
        );
      case vendorDashboard:
        return _buildRoute(
          const VendorDashboardScreen(),
          settings,
          transition: RouteTransitionType.fade,
        );
      case adminDashboard:
        return _buildRoute(
          const AdminDashboardScreen(),
          settings,
          transition: RouteTransitionType.fade,
        );
      case search:
        final map = args is Map<String, dynamic> ? args : <String, dynamic>{};
        return _buildRoute(
          SearchScreen(
            initialQuery: map['query'] as String?,
            initialCategoryId: map['categoryId'] as String?,
          ),
          settings,
          transition: RouteTransitionType.slideUp,
        );
      case vendorDetail:
        if (args is VendorModel) {
          return _buildRoute(
            VendorDetailScreen(vendor: args),
            settings,
          );
        }
        return _errorRoute('Vendor information not provided', settings);
      case vendorProducts:
        if (args is VendorModel) {
          return _buildRoute(
            VendorProductsScreen(vendor: args),
            settings,
          );
        }
        if (args is Map<String, dynamic> && args['vendor'] is VendorModel) {
          return _buildRoute(
            VendorProductsScreen(
              vendor: args['vendor'] as VendorModel,
              initialCategory: args['category'] as String?,
            ),
            settings,
          );
        }
        return _errorRoute('Vendor products require a vendor', settings);
      case cart:
        return _buildRoute(
          const CartScreen(),
          settings,
          transition: RouteTransitionType.slideUp,
        );
      case checkout:
        return _buildRoute(
          const CheckoutScreen(),
          settings,
        );
      case orderTracking:
        if (args is OrderModel) {
          return _buildRoute(
            OrderTrackingScreen(order: args),
            settings,
          );
        }
        return _errorRoute('Order details not provided', settings);
      case orderHistory:
        return _buildRoute(
          const OrderHistoryScreen(),
          settings,
        );
      case payment:
        final map = args is Map<String, dynamic> ? args : <String, dynamic>{};
        return _buildRoute(
          PaymentScreen(
            selectedMethod: map['selectedMethod'] as PaymentMethodType?,
            selectAndReturn: (map['selectAndReturn'] as bool?) ?? false,
          ),
          settings,
          transition: RouteTransitionType.slideUp,
        );
      case profile:
        return _buildRoute(
          const ProfileScreen(),
          settings,
        );
      case editProfile:
        return _buildRoute(
          const EditProfileScreen(),
          settings,
        );
      case review:
        if (args is OrderModel) {
          return _buildRoute(
            ReviewScreen(order: args),
            settings,
            transition: RouteTransitionType.slideUp,
          );
        }
        return _errorRoute('Order not provided for review', settings);
      default:
        return _errorRoute('Page not found: ${settings.name}', settings);
    }
  }

  static PageRouteBuilder<dynamic> _buildRoute(
    Widget page,
    RouteSettings settings, {
    RouteTransitionType transition = RouteTransitionType.slideRight,
  }) {
    return PageRouteBuilder<dynamic>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );

        switch (transition) {
          case RouteTransitionType.fade:
            return FadeTransition(opacity: curved, child: child);
          case RouteTransitionType.slideUp:
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.12),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          case RouteTransitionType.slideRight:
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0.18, 0),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
        }
      },
    );
  }

  static MaterialPageRoute<dynamic> _errorRoute(
    String message,
    RouteSettings settings,
  ) {
    return MaterialPageRoute<dynamic>(
      settings: settings,
      builder: (_) => Scaffold(
        appBar: AppBar(title: const Text('LocalDukan')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ),
      ),
    );
  }
}
