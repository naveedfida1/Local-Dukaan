import 'package:badges/badges.dart' as badges;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/vendor_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/vendor_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/product_card.dart';
import '../../widgets/shimmer_loading.dart';

class VendorDetailScreen extends StatefulWidget {
  final VendorModel vendor;

  const VendorDetailScreen({
    super.key,
    required this.vendor,
  });

  @override
  State<VendorDetailScreen> createState() => _VendorDetailScreenState();
}

class _VendorDetailScreenState extends State<VendorDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().fetchVendorProducts(widget.vendor.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final vendor = context.watch<VendorProvider>().getVendorById(widget.vendor.id) ??
        widget.vendor;
    final reviews = context.watch<VendorProvider>().reviewsForVendor(vendor.id);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              // Collapsing Hero Banner
              SliverAppBar(
                expandedHeight: 230,
                pinned: true,
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                actions: [
                  Consumer<CartProvider>(
                    builder: (context, cart, _) {
                      return IconButton(
                        onPressed: () =>
                            Navigator.pushNamed(context, AppRoutes.cart),
                        icon: badges.Badge(
                          showBadge: cart.totalItemCount > 0,
                          badgeContent: Text(
                            '${cart.totalItemCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          badgeStyle: const badges.BadgeStyle(
                            badgeColor: AppColors.accentOrange,
                          ),
                          child: const Icon(Icons.shopping_bag_outlined),
                        ),
                      );
                    },
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  title: Text(
                    vendor.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      Hero(
                        tag: 'vendor_banner_${vendor.id}',
                        child: AppNetworkImage(
                          imageUrl: vendor.bannerUrl,
                          fit: BoxFit.cover,
                          fallbackIcon: Icons.storefront_rounded,
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.35),
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.72),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Shop Details Card
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryGreenSurface,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    vendor.categoryName,
                                    style: const TextStyle(
                                      color: AppColors.primaryGreenDark,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: vendor.isOpen
                                        ? AppColors.accentOrangeSurface
                                        : AppColors.errorLight,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    vendor.isOpen
                                        ? 'Open • Rider Delivery'
                                        : 'Currently Closed',
                                    style: TextStyle(
                                      color: vendor.isOpen
                                          ? AppColors.accentOrange
                                          : AppColors.error,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(
                              vendor.description,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                _VendorStat(
                                  icon: Icons.star_rounded,
                                  iconColor: AppColors.ratingGold,
                                  title: vendor.rating.toStringAsFixed(1),
                                  subtitle: '${vendor.reviewCount} reviews',
                                ),
                                _VendorStat(
                                  icon: Icons.bolt_rounded,
                                  iconColor: AppColors.accentOrange,
                                  title: '${vendor.deliveryTimeMinutes} min',
                                  subtitle: 'Delivery',
                                ),
                                _VendorStat(
                                  icon: Icons.delivery_dining_rounded,
                                  iconColor: AppColors.primaryGreen,
                                  title:
                                      '${AppConstants.currencySymbol} ${vendor.deliveryFee.toStringAsFixed(0)}',
                                  subtitle: 'Fee',
                                ),
                                _VendorStat(
                                  icon: Icons.place_outlined,
                                  iconColor: AppColors.info,
                                  title: '${vendor.distanceKm} km',
                                  subtitle: 'Distance',
                                ),
                              ],
                            ),
                            const Divider(height: 24),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 18,
                                  color: AppColors.textSecondary,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    '${vendor.address} • ${vendor.openHours}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ).animate().fadeIn().slideY(begin: 0.08, end: 0),

                      const SizedBox(height: 20),

                      // Products Header
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Available Items',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          TextButton.icon(
                            onPressed: () => Navigator.pushNamed(
                              context,
                              AppRoutes.vendorProducts,
                              arguments: vendor,
                            ),
                            icon: const Icon(Icons.grid_view_rounded, size: 17),
                            label: const Text('Full Catalog'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Product Grid
                      Consumer<ProductProvider>(
                        builder: (context, productProvider, _) {
                          final products =
                              productProvider.productsForVendor(vendor.id);

                          if (productProvider.isLoading && products.isEmpty) {
                            return const ProductGridShimmer(count: 4);
                          }

                          return AnimationLimiter(
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: products.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 0.70,
                              ),
                              itemBuilder: (context, index) {
                                final product = products[index];
                                return AnimationConfiguration.staggeredGrid(
                                  position: index,
                                  columnCount: 2,
                                  duration: const Duration(milliseconds: 340),
                                  child: ScaleAnimation(
                                    child: FadeInAnimation(
                                      child: ProductCard(
                                        product: product,
                                        vendorName: vendor.name,
                                        vendorDeliveryFee: vendor.deliveryFee,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      ),

                      if (reviews.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          'Customer Reviews',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        ...reviews.take(2).map(
                              (rev) => Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          rev.userName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Row(
                                          children: [
                                            const Icon(
                                              Icons.star_rounded,
                                              size: 16,
                                              color: AppColors.ratingGold,
                                            ),
                                            const SizedBox(width: 3),
                                            Text(
                                              rev.rating.toStringAsFixed(1),
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      rev.comment,
                                      style:
                                          Theme.of(context).textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ],
                      const SizedBox(height: 88),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Sticky Cart / Browse CTA
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Consumer<CartProvider>(
              builder: (context, cart, _) {
                if (cart.isEmpty) {
                  return CustomButton(
                    label: 'Browse All Shop Products',
                    icon: Icons.shopping_basket_outlined,
                    useGradient: true,
                    onPressed: () => Navigator.pushNamed(
                      context,
                      AppRoutes.vendorProducts,
                      arguments: vendor,
                    ),
                  );
                }

                return CustomButton(
                  label:
                      'View Basket (${cart.totalItemCount}) • ${AppConstants.currencySymbol} ${cart.totalAmount.toStringAsFixed(0)}',
                  icon: Icons.shopping_bag_rounded,
                  useGradient: true,
                  onPressed: () => Navigator.pushNamed(context, AppRoutes.cart),
                ).animate().slideY(begin: 0.3, end: 0).fadeIn();
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _VendorStat extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;

  const _VendorStat({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}
