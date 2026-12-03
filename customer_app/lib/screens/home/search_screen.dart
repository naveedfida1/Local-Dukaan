import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/vendor_model.dart';
import '../../providers/product_provider.dart';
import '../../providers/vendor_provider.dart';
import '../../widgets/animated_search_bar.dart';
import '../../widgets/category_chip.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/product_card.dart';
import '../../widgets/vendor_card.dart';

class SearchScreen extends StatefulWidget {
  final String? initialQuery;
  final String? initialCategoryId;

  const SearchScreen({
    super.key,
    this.initialQuery,
    this.initialCategoryId,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _searchController;
  late final TabController _tabController;

  String _query = '';
  String _selectedCategoryId = 'all';
  bool _openOnly = false;
  bool _discountedOnly = false;
  double _maxDistanceKm = 10.0;
  VendorSortOption _sortOption = VendorSortOption.nearest;

  static const List<String> _popularTags = [
    'Tomatoes',
    'Khalis Milk',
    'Atta',
    'Chicken',
    'Roghni Naan',
    'Matka Dahi',
  ];

  @override
  void initState() {
    super.initState();
    _query = widget.initialQuery ?? '';
    _selectedCategoryId = widget.initialCategoryId ?? 'all';
    _searchController = TextEditingController(text: _query);
    _tabController = TabController(length: 2, vsync: this);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<ProductProvider>().loadAllProducts();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _openFilterSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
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
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Filter & Sort',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      TextButton(
                        onPressed: () {
                          setSheetState(() {
                            _openOnly = false;
                            _discountedOnly = false;
                            _maxDistanceKm = 10.0;
                            _sortOption = VendorSortOption.nearest;
                            _selectedCategoryId = 'all';
                          });
                          setState(() {});
                        },
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Open Shops Only'),
                    activeThumbColor: AppColors.primaryGreen,
                    value: _openOnly,
                    onChanged: (val) {
                      setSheetState(() => _openOnly = val);
                      setState(() {});
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Discounted Items Only'),
                    activeThumbColor: AppColors.accentOrange,
                    value: _discountedOnly,
                    onChanged: (val) {
                      setSheetState(() => _discountedOnly = val);
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Maximum Distance: ${_maxDistanceKm.toStringAsFixed(0)} km',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Slider(
                    value: _maxDistanceKm,
                    min: 1,
                    max: 15,
                    divisions: 14,
                    activeColor: AppColors.primaryGreen,
                    label: '${_maxDistanceKm.toStringAsFixed(0)} km',
                    onChanged: (val) {
                      setSheetState(() => _maxDistanceKm = val);
                      setState(() {});
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Sort By',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Nearest'),
                        selected: _sortOption == VendorSortOption.nearest,
                        onSelected: (_) {
                          setSheetState(
                            () => _sortOption = VendorSortOption.nearest,
                          );
                          setState(() {});
                        },
                      ),
                      ChoiceChip(
                        label: const Text('Top Rated'),
                        selected: _sortOption == VendorSortOption.topRated,
                        onSelected: (_) {
                          setSheetState(
                            () => _sortOption = VendorSortOption.topRated,
                          );
                          setState(() {});
                        },
                      ),
                      ChoiceChip(
                        label: const Text('Fastest Delivery'),
                        selected:
                            _sortOption == VendorSortOption.fastestDelivery,
                        onSelected: (_) {
                          setSheetState(
                            () =>
                                _sortOption = VendorSortOption.fastestDelivery,
                          );
                          setState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('Apply Filters'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  List<VendorModel> _filterVendors(VendorProvider provider) {
    final q = _query.trim().toLowerCase();
    final filtered = provider.allVendors.where((v) {
      if (_selectedCategoryId != 'all' && v.categoryId != _selectedCategoryId) {
        return false;
      }
      if (_openOnly && !v.isOpen) return false;
      if (v.distanceKm > _maxDistanceKm) return false;
      if (q.isNotEmpty) {
        final match = v.name.toLowerCase().contains(q) ||
            v.categoryName.toLowerCase().contains(q) ||
            v.area.toLowerCase().contains(q) ||
            v.tags.any((t) => t.toLowerCase().contains(q));
        if (!match) return false;
      }
      return true;
    }).toList();

    switch (_sortOption) {
      case VendorSortOption.nearest:
        filtered.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
        break;
      case VendorSortOption.topRated:
        filtered.sort((a, b) => b.rating.compareTo(a.rating));
        break;
      case VendorSortOption.fastestDelivery:
        filtered.sort(
          (a, b) => a.deliveryTimeMinutes.compareTo(b.deliveryTimeMinutes),
        );
        break;
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final vendorProvider = context.watch<VendorProvider>();
    final productProvider = context.watch<ProductProvider>();

    final matchingVendors = _filterVendors(vendorProvider);
    final matchingProducts = productProvider.searchProducts(
      query: _query,
      categoryId: _selectedCategoryId,
      discountedOnly: _discountedOnly,
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Search LocalDukan'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(156),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: AnimatedSearchBar(
                  controller: _searchController,
                  autofocus: widget.initialQuery == null,
                  onChanged: (value) => setState(() => _query = value),
                  onFilterTap: _openFilterSheet,
                ),
              ),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: vendorProvider.categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = vendorProvider.categories[index];
                    return CategoryChip(
                      category: cat,
                      isSelected: _selectedCategoryId == cat.id,
                      onTap: () =>
                          setState(() => _selectedCategoryId = cat.id),
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              TabBar(
                controller: _tabController,
                labelColor: AppColors.primaryGreen,
                unselectedLabelColor: AppColors.textSecondary,
                indicatorColor: AppColors.primaryGreen,
                indicatorWeight: 2.8,
                tabs: [
                  Tab(text: 'Products (${matchingProducts.length})'),
                  Tab(text: 'Shops (${matchingVendors.length})'),
                ],
              ),
            ],
          ),
        ),
      ),
      body: Column(
        children: [
          if (_query.trim().isEmpty)
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _popularTags.map((tag) {
                  return ActionChip(
                    label: Text(tag),
                    avatar: const Icon(
                      Icons.trending_up_rounded,
                      size: 16,
                      color: AppColors.accentOrange,
                    ),
                    onPressed: () {
                      _searchController.text = tag;
                      setState(() => _query = tag);
                    },
                  );
                }).toList(),
              ),
            ).animate().fadeIn(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                // Products Tab
                matchingProducts.isEmpty
                    ? EmptyState(
                        icon: Icons.search_off_rounded,
                        title: 'No matching items',
                        subtitle:
                            'Try another keyword like Atta, Tomatoes, or Milk.',
                        actionLabel: 'Clear Search',
                        onAction: () {
                          _searchController.clear();
                          setState(() {
                            _query = '';
                            _selectedCategoryId = 'all';
                            _discountedOnly = false;
                          });
                        },
                      )
                    : AnimationLimiter(
                        child: GridView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: matchingProducts.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                            childAspectRatio: 0.70,
                          ),
                          itemBuilder: (context, index) {
                            final product = matchingProducts[index];
                            final vendor =
                                vendorProvider.getVendorById(product.vendorId);
                            return AnimationConfiguration.staggeredGrid(
                              position: index,
                              columnCount: 2,
                              duration: const Duration(milliseconds: 340),
                              child: ScaleAnimation(
                                child: FadeInAnimation(
                                  child: ProductCard(
                                    product: product,
                                    vendorName:
                                        vendor?.name ?? product.vendorName,
                                    vendorDeliveryFee: vendor?.deliveryFee ??
                                        AppConstants.standardDeliveryFee,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                // Shops Tab
                matchingVendors.isEmpty
                    ? EmptyState(
                        icon: Icons.storefront_outlined,
                        title: 'No shops match your filters',
                        subtitle:
                            'Expand your distance radius or switch categories.',
                        actionLabel: 'Reset Filters',
                        onAction: () {
                          _searchController.clear();
                          setState(() {
                            _query = '';
                            _selectedCategoryId = 'all';
                            _openOnly = false;
                            _maxDistanceKm = 10.0;
                          });
                        },
                      )
                    : AnimationLimiter(
                        child: ListView.separated(
                          padding: const EdgeInsets.all(16),
                          itemCount: matchingVendors.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 14),
                          itemBuilder: (context, index) {
                            final vendor = matchingVendors[index];
                            return AnimationConfiguration.staggeredList(
                              position: index,
                              duration: const Duration(milliseconds: 360),
                              child: SlideAnimation(
                                verticalOffset: 24,
                                child: FadeInAnimation(
                                  child: VendorCard(
                                    vendor: vendor,
                                    heroTagPrefix: 'search',
                                    onTap: () => Navigator.pushNamed(
                                      context,
                                      AppRoutes.vendorDetail,
                                      arguments: vendor,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
