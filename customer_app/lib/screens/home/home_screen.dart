import 'package:badges/badges.dart' as badges;
import 'package:carousel_slider/carousel_slider.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/order_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/vendor_provider.dart';
import '../../widgets/animated_search_bar.dart';
import '../../widgets/category_chip.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/order_status_badge.dart';
import '../../widgets/shimmer_loading.dart';
import '../../widgets/vendor_card.dart';

class _PromoBanner {
  final String tag;
  final String title;
  final String subtitle;
  final String ctaText;
  final IconData icon;
  final List<Color> gradient;

  const _PromoBanner({
    required this.tag,
    required this.title,
    required this.subtitle,
    required this.ctaText,
    required this.icon,
    required this.gradient,
  });
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _carouselIndex = 0;

  static const List<_PromoBanner> _banners = [
    _PromoBanner(
      tag: 'MORNING MANDI FRESH',
      title: 'Rs. 50 Off First Sabzi Order',
      subtitle: 'Use code DUKAN50 at checkout on fresh neighborhood produce',
      ctaText: 'Order Fresh',
      icon: Icons.eco_rounded,
      gradient: [Color(0xFF1B5E20), Color(0xFF388E3C)],
    ),
    _PromoBanner(
      tag: 'KHALIS DAIRY PROMISE',
      title: 'Morning Milk & Dahi by 7 AM',
      subtitle:
          'Zero adulteration, chilled doorstep delivery from local dairies',
      ctaText: 'Explore Dairy',
      icon: Icons.water_drop_rounded,
      gradient: [Color(0xFFE65100), Color(0xFFFF8F00)],
    ),
    _PromoBanner(
      tag: 'FREE DELIVERY',
      title: 'Free Delivery Above Rs. 1,500',
      subtitle:
          'Stock up monthly atta, rice & kiryana essentials with zero fee',
      ctaText: 'Shop Kiryana',
      icon: Icons.local_shipping_rounded,
      gradient: [Color(0xFF0D47A1), Color(0xFF1976D2)],
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initData());
  }

  Future<void> _initData() async {
    final location = context.read<LocationProvider>();
    final vendors = context.read<VendorProvider>();
    final products = context.read<ProductProvider>();
    final orders = context.read<OrderProvider>();
    final auth = context.read<AuthProvider>();

    await Future.wait([
      vendors.loadVendors(
        customerLat: location.latitude,
        customerLng: location.longitude,
      ),
      products.loadAllProducts(),
      if (auth.user != null) orders.loadOrders(auth.user!.id),
    ]);
  }

  Future<void> _onRefresh() async {
    final location = context.read<LocationProvider>();
    final vendors = context.read<VendorProvider>();
    await vendors.loadVendors(
      customerLat: location.latitude,
      customerLng: location.longitude,
      forceRefresh: true,
    );
  }

  void _showLocationPickerSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Consumer<LocationProvider>(
          builder: (context, location, _) {
            final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
            return SafeArea(
              top: false,
              child: SizedBox(
                height: maxHeight,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Delivery Location',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Choose your Lahore neighborhood to see nearby dukans.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 14),
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: const BorderSide(color: AppColors.primaryGreen),
                        ),
                        tileColor: AppColors.primaryGreenSurface,
                        leading: const Icon(
                          Icons.my_location_rounded,
                          color: AppColors.primaryGreen,
                        ),
                        title: const Text(
                          'Use Current GPS Location',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryGreenDark,
                          ),
                        ),
                        subtitle: Text(location.currentArea),
                        trailing: location.isLoading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 16,
                                color: AppColors.primaryGreen,
                              ),
                        onTap: () async {
                          await location.refreshGpsLocation();
                          if (!context.mounted) return;
                          final vendors = context.read<VendorProvider>();
                          final latitude = location.latitude;
                          final longitude = location.longitude;
                          if (ctx.mounted) Navigator.pop(ctx);
                          unawaited(
                            vendors.loadVendors(
                              customerLat: latitude,
                              customerLng: longitude,
                              forceRefresh: true,
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Popular Neighborhoods',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.only(bottom: 8),
                          itemCount: LocationProvider.lahorePresets.length,
                          itemBuilder: (context, index) {
                            final preset =
                                LocationProvider.lahorePresets[index];
                            final selected =
                                preset.area == location.currentArea;
                            return ListTile(
                              dense: true,
                              leading: Icon(
                                Icons.location_on_rounded,
                                color: selected
                                    ? AppColors.accentOrange
                                    : AppColors.textMuted,
                              ),
                              title: Text(
                                preset.area,
                                style: TextStyle(
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              subtitle: Text(
                                preset.fullAddress,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              trailing: selected
                                  ? const Icon(
                                      Icons.check_circle_rounded,
                                      color: AppColors.primaryGreen,
                                    )
                                  : null,
                              onTap: () async {
                                await location.setManualLocation(
                                  area: preset.area,
                                  fullAddress: preset.fullAddress,
                                  latitude: preset.latitude,
                                  longitude: preset.longitude,
                                );
                                if (!context.mounted) return;
                                final vendors = context.read<VendorProvider>();
                                if (ctx.mounted) Navigator.pop(ctx);
                                unawaited(
                                  vendors.loadVendors(
                                    customerLat: preset.latitude,
                                    customerLng: preset.longitude,
                                    forceRefresh: true,
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Stack(
          children: [
            RefreshIndicator(
              color: AppColors.primaryGreen,
              onRefresh: _onRefresh,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Top Location & Cart Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      child: Row(
                        children: [
                          Expanded(
                            child: Consumer<LocationProvider>(
                              builder: (context, location, _) {
                                return InkWell(
                                  onTap: _showLocationPickerSheet,
                                  borderRadius: BorderRadius.circular(14),
                                  child: Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryGreenSurface,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.location_on_rounded,
                                          color: AppColors.primaryGreen,
                                          size: 22,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  'DELIVER TO',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelSmall
                                                      ?.copyWith(
                                                        color: AppColors
                                                            .accentOrange,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        letterSpacing: 0.7,
                                                      ),
                                                ),
                                                const SizedBox(width: 4),
                                                const Icon(
                                                  Icons
                                                      .keyboard_arrow_down_rounded,
                                                  size: 16,
                                                  color: AppColors.accentOrange,
                                                ),
                                              ],
                                            ),
                                            Text(
                                              location.currentArea,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Consumer<CartProvider>(
                            builder: (context, cart, _) {
                              return IconButton(
                                onPressed: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.cart,
                                ),
                                icon: badges.Badge(
                                  showBadge: cart.totalItemCount > 0,
                                  badgeContent: Text(
                                    '${cart.totalItemCount}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  badgeStyle: const badges.BadgeStyle(
                                    badgeColor: AppColors.accentOrange,
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(9),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.shopping_bag_outlined,
                                      color: AppColors.textPrimary,
                                      size: 21,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ).animate().fadeIn(duration: 320.ms),
                    ),
                  ),

                  // Search Bar
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                      child:
                          AnimatedSearchBar(
                                readOnly: true,
                                onTap: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.search,
                                ),
                                onFilterTap: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.search,
                                ),
                              )
                              .animate()
                              .fadeIn(delay: 80.ms)
                              .slideY(begin: 0.1, end: 0),
                    ),
                  ),

                  // Active Order Live Banner (if any)
                  SliverToBoxAdapter(
                    child: Consumer<OrderProvider>(
                      builder: (context, orderProvider, _) {
                        final active = orderProvider.activeOrders;
                        if (active.isEmpty) return const SizedBox.shrink();
                        final OrderModel liveOrder = active.first;

                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                          child: InkWell(
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.orderTracking,
                              arguments: liveOrder,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                gradient: AppColors.primaryGradient,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppColors.primaryGreen.withValues(
                                      alpha: 0.25,
                                    ),
                                    blurRadius: 14,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.delivery_dining_rounded,
                                      color: Colors.white,
                                      size: 24,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              'Live Order ${liveOrder.orderNumber}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                                fontSize: 13.5,
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            OrderStatusBadge(
                                              status: liveOrder.status,
                                              compact: true,
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${liveOrder.vendorName} • Arriving in ~${liveOrder.estimatedMinutes} min',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.88,
                                            ),
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    color: Colors.white,
                                    size: 16,
                                  ),
                                ],
                              ),
                            ),
                          ).animate().fadeIn().slideY(begin: -0.08, end: 0),
                        );
                      },
                    ),
                  ),

                  // Promo Carousel
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        CarouselSlider.builder(
                          itemCount: _banners.length,
                          options: CarouselOptions(
                            height: 152,
                            viewportFraction: 0.90,
                            enlargeCenterPage: true,
                            autoPlay: true,
                            autoPlayInterval: const Duration(seconds: 5),
                            onPageChanged: (index, _) =>
                                setState(() => _carouselIndex = index),
                          ),
                          itemBuilder: (context, index, _) {
                            final banner = _banners[index];
                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(18),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: banner.gradient,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withValues(
                                              alpha: 0.2,
                                            ),
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                          ),
                                          child: Text(
                                            banner.tag,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.6,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          banner.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 16.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          banner.subtitle,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white.withValues(
                                              alpha: 0.9,
                                            ),
                                            fontSize: 11.5,
                                            height: 1.3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Container(
                                    width: 64,
                                    height: 64,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                    ),
                                    child: Icon(
                                      banner.icon,
                                      color: Colors.white,
                                      size: 34,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(_banners.length, (i) {
                            final active = i == _carouselIndex;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: active ? 22 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.primaryGreen
                                    : AppColors.border,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            );
                          }),
                        ),
                      ],
                    ).animate().fadeIn(delay: 140.ms),
                  ),

                  // Categories Horizontal List
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              'Shop by Category',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Consumer<VendorProvider>(
                            builder: (context, vendorProvider, _) {
                              if (vendorProvider.isLoading &&
                                  vendorProvider.categories.isEmpty) {
                                return const CategoryChipsShimmer();
                              }

                              return SizedBox(
                                height: 46,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  itemCount: vendorProvider.categories.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(width: 10),
                                  itemBuilder: (context, index) {
                                    final category =
                                        vendorProvider.categories[index];
                                    return CategoryChip(
                                      category: category,
                                      isSelected:
                                          vendorProvider.selectedCategoryId ==
                                          category.id,
                                      onTap: () => vendorProvider
                                          .selectCategory(category.id),
                                    );
                                  },
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Nearby Shops Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
                      child: Consumer<VendorProvider>(
                        builder: (context, vendorProvider, _) {
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Nearby Neighborhood Shops',
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                  Text(
                                    '${vendorProvider.filteredVendors.length} trusted dukans around you',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                              TextButton(
                                onPressed: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.search,
                                ),
                                child: const Text('See All'),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),

                  // Vendor Cards List with Staggered Animation
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 110),
                    sliver: Consumer<VendorProvider>(
                      builder: (context, vendorProvider, _) {
                        if (vendorProvider.isLoading &&
                            vendorProvider.allVendors.isEmpty) {
                          return const SliverToBoxAdapter(
                            child: VendorListShimmer(count: 3),
                          );
                        }

                        final vendors = vendorProvider.filteredVendors;
                        if (vendors.isEmpty) {
                          return SliverToBoxAdapter(
                            child: EmptyState(
                              icon: Icons.store_mall_directory_outlined,
                              title: 'No shops found in this category',
                              subtitle:
                                  'Try resetting filters or exploring nearby neighborhoods.',
                              actionLabel: 'Show All Shops',
                              onAction: vendorProvider.resetFilters,
                            ),
                          );
                        }

                        return SliverToBoxAdapter(
                          child: AnimationLimiter(
                            child: Column(
                              children: List.generate(vendors.length, (index) {
                                final vendor = vendors[index];
                                return AnimationConfiguration.staggeredList(
                                  position: index,
                                  duration: const Duration(milliseconds: 380),
                                  child: SlideAnimation(
                                    verticalOffset: 28,
                                    child: FadeInAnimation(
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 16,
                                        ),
                                        child: VendorCard(
                                          vendor: vendor,
                                          onTap: () => Navigator.pushNamed(
                                            context,
                                            AppRoutes.vendorDetail,
                                            arguments: vendor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Floating Cart Summary Bar
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: Consumer<CartProvider>(
                builder: (context, cart, _) {
                  if (cart.isEmpty) return const SizedBox.shrink();
                  return Material(
                    color: AppColors.primaryGreen,
                    borderRadius: BorderRadius.circular(16),
                    elevation: 8,
                    shadowColor: AppColors.primaryGreen.withValues(alpha: 0.4),
                    child: InkWell(
                      onTap: () => Navigator.pushNamed(context, AppRoutes.cart),
                      borderRadius: BorderRadius.circular(16),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${cart.totalItemCount}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'View Your Basket',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                  Text(
                                    cart.activeVendorName ?? '',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              '${AppConstants.currencySymbol} ${cart.totalAmount.toStringAsFixed(0)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ).animate().slideY(begin: 0.4, end: 0).fadeIn();
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        onTap: (index) {
          switch (index) {
            case 0:
              break;
            case 1:
              Navigator.pushNamed(context, AppRoutes.search);
              break;
            case 2:
              Navigator.pushNamed(context, AppRoutes.orderHistory);
              break;
            case 3:
              Navigator.pushNamed(context, AppRoutes.profile);
              break;
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.search_rounded),
            label: 'Search',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long_rounded),
            label: 'Orders',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
