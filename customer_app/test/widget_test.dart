import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:customer_app/config/constants.dart';
import 'package:customer_app/config/routes.dart';
import 'package:customer_app/config/theme.dart';
import 'package:customer_app/main.dart';
import 'package:customer_app/models/order_model.dart';
import 'package:customer_app/models/product_model.dart';
import 'package:customer_app/models/user_model.dart';
import 'package:customer_app/models/vendor_model.dart';
import 'package:customer_app/providers/auth_provider.dart';
import 'package:customer_app/providers/cart_provider.dart';
import 'package:customer_app/providers/location_provider.dart';
import 'package:customer_app/providers/order_provider.dart';
import 'package:customer_app/providers/product_provider.dart';
import 'package:customer_app/providers/vendor_provider.dart';
import 'package:customer_app/screens/admin_panel/admin_dashboard_screen.dart';
import 'package:customer_app/screens/auth/role_selection_screen.dart';
import 'package:customer_app/screens/home/home_screen.dart';
import 'package:customer_app/screens/vendor_panel/vendor_dashboard_screen.dart';
import 'package:customer_app/services/auth_service.dart';
import 'package:customer_app/services/mock_data_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Multi-role authentication & demo numbers', () {
    test('uses distinct demo phone numbers and routes for each role', () {
      final phones = {
        AppConstants.demoCustomerPhone,
        AppConstants.demoVendorPhone,
        AppConstants.demoAdminPhone,
      };
      expect(phones.length, 3);

      expect(UserRole.customer.demoFullPhone, AppConstants.demoCustomerPhone);
      expect(UserRole.vendor.demoFullPhone, AppConstants.demoVendorPhone);
      expect(UserRole.admin.demoFullPhone, AppConstants.demoAdminPhone);

      expect(AppRoutes.homeRouteForRole(UserRole.customer), AppRoutes.home);
      expect(
        AppRoutes.homeRouteForRole(UserRole.vendor),
        AppRoutes.vendorDashboard,
      );
      expect(
        AppRoutes.homeRouteForRole(UserRole.admin),
        AppRoutes.adminDashboard,
      );
    });

    test(
      'rejects mismatched role demo numbers and signs in per role',
      () async {
        final authService = AuthService();

        expect(
          () => authService.validateRoleForPhone(
            AppConstants.demoVendorPhone,
            UserRole.customer,
          ),
          throwsException,
        );
        expect(
          () => authService.validateRoleForPhone(
            AppConstants.demoAdminPhone,
            UserRole.vendor,
          ),
          throwsException,
        );

        final dispatch = await authService.sendPhoneOtp(
          phoneNumber: AppConstants.demoVendorPhone,
          role: UserRole.vendor,
        );
        expect(dispatch.isDemoMode, isTrue);

        final vendorUser = await authService.verifyOtp(
          verificationId: dispatch.verificationId,
          smsCode: '123456',
          phoneNumber: AppConstants.demoVendorPhone,
          role: UserRole.vendor,
        );
        expect(vendorUser.role, UserRole.vendor);
        expect(vendorUser.vendorId, 'v_sabzi_1');

        final adminDispatch = await authService.sendPhoneOtp(
          phoneNumber: AppConstants.demoAdminPhone,
          role: UserRole.admin,
        );
        final adminUser = await authService.verifyOtp(
          verificationId: adminDispatch.verificationId,
          smsCode: '123456',
          phoneNumber: AppConstants.demoAdminPhone,
          role: UserRole.admin,
        );
        expect(adminUser.role, UserRole.admin);
        expect(adminUser.vendorId, isNull);
      },
    );
  });

  group('Catalog breadth, unique images & rider-only calls', () {
    test('provides 5 to 6 vendors in every shop category', () {
      final shopCategories = MockDataService.categories
          .where((c) => c.id != 'all')
          .toList();
      expect(shopCategories.length, 6);

      for (final category in shopCategories) {
        final count = MockDataService.vendors
            .where((v) => v.categoryId == category.id)
            .length;
        expect(
          count,
          inInclusiveRange(5, 6),
          reason: 'Category ${category.id} should have 5 or 6 vendors',
        );
        expect(category.vendorCount, count);
      }
      expect(MockDataService.vendors.length, 32);
    });

    test('assigns a distinct non-empty imageUrl to every product', () {
      final urls = MockDataService.products
          .map((p) => p.imageUrl.trim())
          .toList();
      expect(urls.every((u) => u.isNotEmpty), isTrue);
      expect(
        urls.toSet().length,
        MockDataService.products.length,
        reason: 'All products must have unique image URLs',
      );
    });

    test('contains zero WhatsApp relay metadata in vendors or orders', () {
      for (final vendor in MockDataService.vendors) {
        for (final tag in vendor.tags) {
          final lower = tag.toLowerCase();
          expect(lower.contains('whatsapp'), isFalse);
          expect(lower.contains('relay'), isFalse);
        }
      }
      final orders = MockDataService.initialOrders('user_test');
      for (final order in orders) {
        expect(order.customerName, isNotEmpty);
        expect(order.items, isNotEmpty);
        for (final item in order.items) {
          expect(item.product.vendorId, order.vendorId);
        }
      }
    });
  });

  group('CartProvider', () {
    test(
      'calculates totals, free delivery threshold, and promo discounts',
      () async {
        final cart = CartProvider();
        final sabziProduct = MockDataService.products.first;

        await cart.addItem(
          sabziProduct,
          vendorName: sabziProduct.vendorName,
          deliveryFee: 50,
        );

        expect(cart.totalItemCount, 1);
        expect(cart.subtotal, sabziProduct.effectivePrice);
        expect(cart.deliveryFee, 50);

        final invalidPromo = cart.applyPromoCode('INVALID');
        expect(invalidPromo, isNotNull);

        final validPromo = cart.applyPromoCode('DUKAN50');
        expect(validPromo, isNull);
        expect(cart.promoDiscount, 50);
      },
    );

    test('enforces single-vendor basket conflict unless replaced', () async {
      final cart = CartProvider();
      final firstVendorProduct = MockDataService.products.first;
      final otherVendorProduct = MockDataService.products.firstWhere(
        (p) => p.vendorId != firstVendorProduct.vendorId,
      );

      await cart.addItem(firstVendorProduct);
      expect(cart.hasVendorConflict(otherVendorProduct.vendorId), isTrue);

      await cart.addItem(otherVendorProduct, replaceExistingCart: false);
      expect(cart.activeVendorId, firstVendorProduct.vendorId);

      await cart.addItem(otherVendorProduct, replaceExistingCart: true);
      expect(cart.activeVendorId, otherVendorProduct.vendorId);
      expect(cart.totalItemCount, 1);
    });
  });

  group('Models JSON serialization', () {
    test('VendorModel round-trip preserves fields', () {
      final original = MockDataService.vendors.first;
      final restored = VendorModel.fromJson(original.toJson());
      expect(restored.id, original.id);
      expect(restored.name, original.name);
      expect(restored.distanceKm, original.distanceKm);
      expect(restored.tags, original.tags);
    });

    test('ProductModel and OrderModel round-trip serialize cleanly', () {
      final product = MockDataService.products.first;
      final restoredProduct = ProductModel.fromJson(product.toJson());
      expect(restoredProduct.id, product.id);
      expect(restoredProduct.effectivePrice, product.effectivePrice);

      final order = MockDataService.initialOrders('user_test').first;
      final restoredOrder = OrderModel.fromJson(order.toJson());
      expect(restoredOrder.orderNumber, order.orderNumber);
      expect(restoredOrder.customerName, order.customerName);
      expect(restoredOrder.status, order.status);
      expect(restoredOrder.paymentMethod, order.paymentMethod);
    });
  });

  group('Widget smoke tests', () {
    testWidgets('location picker scrolls and accepts another neighborhood', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(600, 560);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final location = LocationProvider();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider.value(value: location),
            ChangeNotifierProvider(create: (_) => VendorProvider()),
            ChangeNotifierProvider(create: (_) => ProductProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => OrderProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 350));

      await tester.tap(find.text('DELIVER TO'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Popular Neighborhoods'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final neighborhoodList = find.byType(ListView).last;
      await tester.drag(neighborhoodList, const Offset(0, -240));
      await tester.pump();
      expect(find.text('Garden Town, Lahore'), findsOneWidget);
      await tester.tap(find.text('Garden Town, Lahore'));
      await tester.pump(const Duration(milliseconds: 350));

      expect(location.currentArea, 'Garden Town, Lahore');
      expect(tester.takeException(), isNull);
    });

    testWidgets('LocalDukanApp boots splash screen cleanly', (tester) async {
      await tester.pumpWidget(const LocalDukanApp());
      expect(find.text('LocalDukan'), findsOneWidget);
      expect(find.byType(MaterialApp), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Login as Customer, Admin, or Vendor'), findsOneWidget);
    });

    testWidgets('RoleSelectionScreen renders all three role statements', (
      tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthProvider()),
            ChangeNotifierProvider(create: (_) => VendorProvider()),
            ChangeNotifierProvider(create: (_) => ProductProvider()),
            ChangeNotifierProvider(create: (_) => OrderProvider()),
            ChangeNotifierProvider(create: (_) => CartProvider()),
            ChangeNotifierProvider(create: (_) => LocationProvider()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const RoleSelectionScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Login as Customer'), findsOneWidget);
      expect(find.text('Login as Vendor'), findsOneWidget);
      expect(find.text('Login as Admin'), findsOneWidget);
      expect(find.textContaining('300'), findsWidgets);
      expect(find.textContaining('301'), findsWidgets);
      expect(find.textContaining('302'), findsWidgets);
    });

    testWidgets(
      'VendorDashboardScreen and AdminDashboardScreen build cleanly',
      (tester) async {
        final authVendor = AuthProvider();
        await authVendor.setSelectedRole(UserRole.vendor);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: authVendor),
              ChangeNotifierProvider(create: (_) => VendorProvider()),
              ChangeNotifierProvider(create: (_) => ProductProvider()),
              ChangeNotifierProvider(create: (_) => OrderProvider()),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const VendorDashboardScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Al-Rehman Fresh Sabzi & Fruit'), findsWidgets);
        expect(find.text('Catalog'), findsOneWidget);

        final authAdmin = AuthProvider();
        await authAdmin.setSelectedRole(UserRole.admin);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: authAdmin),
              ChangeNotifierProvider(create: (_) => VendorProvider()),
              ChangeNotifierProvider(create: (_) => ProductProvider()),
              ChangeNotifierProvider(create: (_) => OrderProvider()),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AdminDashboardScreen(),
            ),
          ),
        );
        await tester.pump(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('LocalDukan Admin'), findsOneWidget);
        expect(
          find.text('32 Neighborhood Vendors • 101 Active SKUs'),
          findsOneWidget,
        );
        await tester.ensureVisible(find.text('Total Orders'));
        await tester.tap(find.text('Total Orders'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 350));
        expect(find.text('All'), findsOneWidget);
      },
    );
  });
}
