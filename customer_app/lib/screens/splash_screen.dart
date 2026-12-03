import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../config/constants.dart';
import '../config/routes.dart';
import '../providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/location_provider.dart';
import '../providers/order_provider.dart';
import '../providers/product_provider.dart';
import '../providers/vendor_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapApp());
  }

  Future<void> _bootstrapApp() async {
    final auth = context.read<AuthProvider>();
    final location = context.read<LocationProvider>();
    final cart = context.read<CartProvider>();
    final vendor = context.read<VendorProvider>();
    final products = context.read<ProductProvider>();
    final orders = context.read<OrderProvider>();

    final locationInitialization = location.initializeLocation();
    final cartRestoration = cart.restoreCart();
    unawaited(locationInitialization);
    unawaited(cartRestoration);

    await Future.wait([
      auth.initialize(),
      Future<void>.delayed(const Duration(milliseconds: 650)),
    ]);

    if (!mounted) return;

    if (auth.isAuthenticated && auth.user != null) {
      await Future.wait([locationInitialization, cartRestoration]);
      await Future.wait([
        vendor.loadVendors(
          customerLat: location.latitude,
          customerLng: location.longitude,
        ),
        products.loadAllProducts(),
      ]);
      if (!mounted) return;
      await orders.loadOrders(auth.user!.id);
      if (!mounted) return;
      Navigator.pushReplacementNamed(
        context,
        AppRoutes.homeRouteForRole(auth.user!.role),
      );
    } else {
      Navigator.pushReplacementNamed(context, AppRoutes.roleSelection);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        child: Stack(
          children: [
            // Soft ambient circles
            Positioned(
              top: -70,
              right: -60,
              child: Container(
                width: 240,
                height: 240,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Positioned(
              bottom: -90,
              left: -50,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.accentOrange.withValues(alpha: 0.10),
                ),
              ),
            ),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                        width: 112,
                        height: 112,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 28,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            const Icon(
                              Icons.storefront_rounded,
                              size: 56,
                              color: AppColors.primaryGreen,
                            ),
                            Positioned(
                              right: 16,
                              bottom: 16,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  color: AppColors.accentOrange,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.bolt_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                      .animate()
                      .scale(
                        begin: const Offset(0.55, 0.55),
                        end: const Offset(1.0, 1.0),
                        duration: 650.ms,
                        curve: Curves.easeOutBack,
                      )
                      .fadeIn(duration: 500.ms),
                  const SizedBox(height: 24),
                  Text(
                        AppConstants.appName,
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                            ),
                      )
                      .animate()
                      .fadeIn(delay: 260.ms, duration: 480.ms)
                      .slideY(begin: 0.25, end: 0),
                  const SizedBox(height: 6),
                  Text(
                        AppConstants.appTagline,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Colors.white.withValues(alpha: 0.86),
                          fontWeight: FontWeight.w400,
                        ),
                      )
                      .animate()
                      .fadeIn(delay: 420.ms, duration: 480.ms)
                      .slideY(begin: 0.2, end: 0),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Sabzi • Doodh • Qasai • Kiryana',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ).animate().fadeIn(delay: 550.ms, duration: 400.ms),
                ],
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 44,
              child: Column(
                children: [
                  SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.6,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Preparing your workspace...',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.78),
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ).animate().fadeIn(delay: 650.ms),
            ),
          ],
        ),
      ),
    );
  }
}
