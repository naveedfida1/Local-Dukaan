import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/vendor_model.dart';
import '../../providers/cart_provider.dart';
import '../../providers/product_provider.dart';
import '../../widgets/animated_search_bar.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/product_card.dart';
import '../../widgets/shimmer_loading.dart';

class VendorProductsScreen extends StatefulWidget {
  final VendorModel vendor;
  final String? initialCategory;

  const VendorProductsScreen({
    super.key,
    required this.vendor,
    this.initialCategory,
  });

  @override
  State<VendorProductsScreen> createState() => _VendorProductsScreenState();
}

class _VendorProductsScreenState extends State<VendorProductsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedCategory = 'All';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory ?? 'All';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().fetchVendorProducts(widget.vendor.id);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productProvider = context.watch<ProductProvider>();
    final allItems = productProvider.productsForVendor(widget.vendor.id);
    final categories = productProvider.productCategoriesForVendor(widget.vendor.id);

    final filtered = allItems.where((p) {
      if (_selectedCategory != 'All' && p.categoryName != _selectedCategory) {
        return false;
      }
      if (_query.trim().isNotEmpty) {
        final q = _query.trim().toLowerCase();
        return p.name.toLowerCase().contains(q) ||
            p.urduName.toLowerCase().contains(q) ||
            p.categoryName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.vendor.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${widget.vendor.deliveryTimeMinutes} min • Min ${AppConstants.currencySymbol} ${widget.vendor.minimumOrder.toStringAsFixed(0)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: AnimatedSearchBar(
                  controller: _searchController,
                  showFilterButton: false,
                  rotatingHints: const ['Search items inside this shop...'],
                  onChanged: (val) => setState(() => _query = val),
                ),
              ),
              SizedBox(
                height: 42,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = categories[index];
                    final selected = _selectedCategory == cat;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      selectedColor: AppColors.primaryGreen,
                      labelStyle: TextStyle(
                        color: selected ? Colors.white : AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: productProvider.isLoading && allItems.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(16),
                        child: ProductGridShimmer(count: 6),
                      )
                    : filtered.isEmpty
                        ? EmptyState(
                            icon: Icons.inventory_2_outlined,
                            title: 'No matching products',
                            subtitle: 'Try searching another item in this shop.',
                            actionLabel: 'Show All Items',
                            onAction: () {
                              _searchController.clear();
                              setState(() {
                                _query = '';
                                _selectedCategory = 'All';
                              });
                            },
                          )
                        : AnimationLimiter(
                            child: GridView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                              itemCount: filtered.length,
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 0.70,
                              ),
                              itemBuilder: (context, index) {
                                final product = filtered[index];
                                return AnimationConfiguration.staggeredGrid(
                                  position: index,
                                  columnCount: 2,
                                  duration: const Duration(milliseconds: 330),
                                  child: ScaleAnimation(
                                    child: FadeInAnimation(
                                      child: ProductCard(
                                        product: product,
                                        vendorName: widget.vendor.name,
                                        vendorDeliveryFee:
                                            widget.vendor.deliveryFee,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
              ),
            ],
          ),

          // Bottom Animated Cart Bar
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: Consumer<CartProvider>(
              builder: (context, cart, _) {
                if (cart.isEmpty) return const SizedBox.shrink();
                return Material(
                  color: AppColors.primaryGreen,
                  borderRadius: BorderRadius.circular(16),
                  elevation: 8,
                  child: InkWell(
                    onTap: () => Navigator.pushNamed(context, AppRoutes.cart),
                    borderRadius: BorderRadius.circular(16),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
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
                              '${cart.totalItemCount} items',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Checkout • ${AppConstants.currencySymbol} ${cart.totalAmount.toStringAsFixed(0)}',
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
                ).animate().slideY(begin: 0.3, end: 0).fadeIn();
              },
            ),
          ),
        ],
      ),
    );
  }
}
