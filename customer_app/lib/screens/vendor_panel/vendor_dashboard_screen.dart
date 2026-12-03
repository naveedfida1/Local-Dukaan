import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/order_model.dart';
import '../../models/product_model.dart';
import '../../models/vendor_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/vendor_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/order_status_badge.dart';
import '../../widgets/shimmer_loading.dart';

class VendorDashboardScreen extends StatefulWidget {
  const VendorDashboardScreen({super.key});

  @override
  State<VendorDashboardScreen> createState() => _VendorDashboardScreenState();
}

class _VendorDashboardScreenState extends State<VendorDashboardScreen> {
  int _tabIndex = 0;
  String _orderFilter = 'all';
  String _catalogQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initData());
  }

  Future<void> _initData() async {
    final auth = context.read<AuthProvider>();
    final vendorProvider = context.read<VendorProvider>();
    final productProvider = context.read<ProductProvider>();
    final orderProvider = context.read<OrderProvider>();

    await Future.wait([
      vendorProvider.loadVendors(),
      productProvider.loadAllProducts(),
      orderProvider.loadOrders(auth.user?.id ?? 'vendor_demo_v_sabzi_1'),
    ]);
  }

  String _activeVendorId(AuthProvider auth, VendorProvider vendors) {
    final preferred = auth.user?.vendorId;
    if (preferred != null && vendors.getVendorById(preferred) != null) {
      return preferred;
    }
    if (vendors.allVendors.isNotEmpty) return vendors.allVendors.first.id;
    return 'v_sabzi_1';
  }

  Future<void> _switchRoleLogout() async {
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.roleSelection,
      (_) => false,
    );
  }

  static String _defaultImageForCategory(String categoryId) {
    const base = 'https://www.themealdb.com/images/ingredients/';
    switch (categoryId) {
      case 'dairy':
        return '${base}Cream-Small.png';
      case 'qasai':
        return '${base}Beef%20Brisket-Small.png';
      case 'kiryana':
        return '${base}Olive%20Oil-Small.png';
      case 'bakery':
        return '${base}Filo%20Pastry-Small.png';
      case 'fruits':
        return '${base}Apricot-Small.png';
      case 'sabzi':
      default:
        return '${base}Courgettes-Small.png';
    }
  }

  void _showAddProductSheet(VendorModel vendor) {
    final nameCtrl = TextEditingController();
    final urduCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final discountCtrl = TextEditingController();
    final unitCtrl = TextEditingController(text: '1 kg');
    final descCtrl = TextEditingController();
    String subCat = vendor.categoryName;
    bool freshToday = true;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                16,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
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
                    Text(
                      'Add Product to ${vendor.name}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Product Name *',
                        hintText: 'e.g. Fresh Spinach (Palak)',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: urduCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Urdu Name (optional)',
                        hintText: 'e.g. تازہ پالک',
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: priceCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Price (Rs.) *',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: discountCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Sale Price (opt.)',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: unitCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Unit / Weight *',
                        hintText: '1 kg, 500 g, 1 Dozen',
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: descCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Short Description',
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: freshToday,
                      onChanged: (v) => setSheetState(() => freshToday = v),
                      activeTrackColor: AppColors.primaryGreen,
                      title: const Text('Mark as Fresh Today'),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final name = nameCtrl.text.trim();
                          final price = double.tryParse(priceCtrl.text.trim());
                          final discount =
                              double.tryParse(discountCtrl.text.trim());
                          final unit = unitCtrl.text.trim();
                          if (name.isEmpty || price == null || price <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Enter a valid name and price.'),
                              ),
                            );
                            return;
                          }
                          final newProduct = ProductModel(
                            id: 'p_vendor_${DateTime.now().millisecondsSinceEpoch}',
                            vendorId: vendor.id,
                            vendorName: vendor.name,
                            categoryId: vendor.categoryId,
                            categoryName: subCat,
                            name: name,
                            urduName: urduCtrl.text.trim(),
                            description: descCtrl.text.trim().isNotEmpty
                                ? descCtrl.text.trim()
                                : 'Fresh item added directly by ${vendor.name}.',
                            price: price,
                            discountPrice:
                                (discount != null && discount > 0 && discount < price)
                                    ? discount
                                    : null,
                            unit: unit.isNotEmpty ? unit : '1 kg',
                            imageUrl: _defaultImageForCategory(vendor.categoryId),
                            isAvailable: true,
                            isFreshToday: freshToday,
                          );
                          context.read<ProductProvider>().addProduct(newProduct);
                          Navigator.pop(ctx);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('${newProduct.name} added to shop!'),
                            ),
                          );
                        },
                        icon: const Icon(Icons.add_circle_outline_rounded),
                        label: const Text('Save Product'),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showEditPriceDialog(ProductModel product) {
    final priceCtrl =
        TextEditingController(text: product.price.toStringAsFixed(0));
    final discountCtrl = TextEditingController(
      text: product.discountPrice?.toStringAsFixed(0) ?? '',
    );

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Update ${product.name}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Regular Price (Rs.)'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: discountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Discount Price (leave blank for none)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final newPrice = double.tryParse(priceCtrl.text.trim());
              if (newPrice == null || newPrice <= 0) return;
              final newDiscount = double.tryParse(discountCtrl.text.trim());
              final hasValidDiscount = newDiscount != null &&
                  newDiscount > 0 &&
                  newDiscount < newPrice;
              context.read<ProductProvider>().updateProduct(
                    product.copyWith(
                      price: newPrice,
                      discountPrice: hasValidDiscount ? newDiscount : null,
                      clearDiscount: !hasValidDiscount,
                    ),
                  );
              Navigator.pop(ctx);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final vendorProvider = context.watch<VendorProvider>();
    final productProvider = context.watch<ProductProvider>();
    final orderProvider = context.watch<OrderProvider>();

    final vendorId = _activeVendorId(auth, vendorProvider);
    final vendor = vendorProvider.getVendorById(vendorId);
    final vendorOrders = orderProvider.ordersForVendor(vendorId);
    final vendorProducts = productProvider.productsForVendor(vendorId);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              vendor?.name ?? 'Vendor Portal',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              vendor != null
                  ? '${vendor.area} • ${vendor.isOpen ? 'Open for Orders' : 'Closed'}'
                  : 'Shop Management Panel',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: (vendor?.isOpen ?? true)
                        ? AppColors.primaryGreen
                        : AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
        actions: [
          if (vendor != null)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Switch.adaptive(
                value: vendor.isOpen,
                activeTrackColor: AppColors.primaryGreen,
                onChanged: (_) => vendorProvider.toggleVendorOpenStatus(vendor.id),
              ),
            ),
        ],
      ),
      body: vendor == null
          ? const Center(child: CircularProgressIndicator())
          : IndexedStack(
              index: _tabIndex,
              children: [
                _buildOverviewTab(vendor, vendorOrders, vendorProducts),
                _buildOrdersTab(vendorOrders, orderProvider),
                _buildCatalogTab(vendor, vendorProducts, productProvider),
                _buildProfileTab(vendor, auth),
              ],
            ),
      floatingActionButton: _tabIndex == 2 && vendor != null
          ? FloatingActionButton.extended(
              onPressed: () => _showAddProductSheet(vendor),
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add Item'),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        onTap: (i) => setState(() => _tabIndex = i),
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.dashboard_outlined),
            activeIcon: Icon(Icons.dashboard_rounded),
            label: 'Overview',
          ),
          BottomNavigationBarItem(
            icon: Badge(
              isLabelVisible:
                  vendorOrders.any((o) => o.status.isActive),
              label: Text(
                '${vendorOrders.where((o) => o.status.isActive).length}',
              ),
              child: const Icon(Icons.receipt_long_outlined),
            ),
            activeIcon: const Icon(Icons.receipt_long_rounded),
            label: 'Orders',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.inventory_2_outlined),
            activeIcon: Icon(Icons.inventory_2_rounded),
            label: 'Catalog',
          ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.storefront_outlined),
            activeIcon: Icon(Icons.storefront_rounded),
            label: 'Shop',
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab(
    VendorModel vendor,
    List<OrderModel> vendorOrders,
    List<ProductModel> vendorProducts,
  ) {
    final activeOrders = vendorOrders.where((o) => o.status.isActive).toList();
    final deliveredRevenue = vendorOrders
        .where((o) => o.status != OrderStatus.cancelled)
        .fold<double>(0, (sum, o) => sum + o.subtotal);
    final inStockCount = vendorProducts.where((p) => p.isAvailable).length;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Gradient Status Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                AppNetworkImage(
                  imageUrl: vendor.logoUrl,
                  width: 58,
                  height: 58,
                  memCacheWidth: 200,
                  borderRadius: BorderRadius.circular(14),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vendor.isOpen ? 'Shop is Online' : 'Shop is Offline',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${vendor.area} • Rating ${vendor.rating.toStringAsFixed(1)} (${vendor.reviewCount})',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 12.5,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Customer orders arrive directly in this dashboard & dispatch via assigned riders.',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // KPI Grid
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.55,
            children: [
              _VendorKpiCard(
                label: 'Active Orders',
                value: '${activeOrders.length}',
                icon: Icons.pending_actions_rounded,
                tint: AppColors.accentOrange,
              ),
              _VendorKpiCard(
                label: 'Shop Sales',
                value:
                    '${AppConstants.currencySymbol} ${deliveredRevenue.toStringAsFixed(0)}',
                icon: Icons.payments_rounded,
                tint: AppColors.primaryGreen,
              ),
              _VendorKpiCard(
                label: 'Total Orders',
                value: '${vendorOrders.length}',
                icon: Icons.receipt_long_rounded,
                tint: AppColors.info,
              ),
              _VendorKpiCard(
                label: 'Items In Stock',
                value: '$inStockCount / ${vendorProducts.length}',
                icon: Icons.inventory_2_rounded,
                tint: const Color(0xFF6A1B9A),
              ),
            ],
          ),

          const SizedBox(height: 20),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Orders Needing Action',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              TextButton(
                onPressed: () => setState(() => _tabIndex = 1),
                child: const Text('All Orders'),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (activeOrders.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: const Text(
                'No active orders waiting right now. New customer orders will appear here immediately.',
                style: TextStyle(color: AppColors.textSecondary),
              ),
            )
          else
            ...activeOrders.take(3).map(
                  (order) => _VendorOrderCard(
                    order: order,
                    onAdvance: (nextStatus) {
                      context.read<OrderProvider>().updateOrderStatus(
                            order.id,
                            nextStatus,
                            riderName: order.riderName ?? 'Bilal Ahmed',
                            riderPhone: order.riderPhone ??
                                AppConstants.defaultRiderPhone,
                          );
                    },
                    onCancel: () =>
                        context.read<OrderProvider>().cancelOrder(order.id),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab(
    List<OrderModel> vendorOrders,
    OrderProvider orderProvider,
  ) {
    final filtered = vendorOrders.where((o) {
      switch (_orderFilter) {
        case 'active':
          return o.status.isActive;
        case 'delivered':
          return o.status == OrderStatus.delivered;
        case 'cancelled':
          return o.status == OrderStatus.cancelled;
        default:
          return true;
      }
    }).toList();

    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              for (final entry in const [
                ('all', 'All'),
                ('active', 'Active'),
                ('delivered', 'Delivered'),
                ('cancelled', 'Cancelled'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(entry.$2),
                    selected: _orderFilter == entry.$1,
                    selectedColor: AppColors.primaryGreen,
                    labelStyle: TextStyle(
                      color: _orderFilter == entry.$1
                          ? Colors.white
                          : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) =>
                        setState(() => _orderFilter = entry.$1),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No orders in this filter',
                  subtitle: 'Orders from LocalDukan customers will appear here.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final order = filtered[index];
                    return _VendorOrderCard(
                      order: order,
                      onAdvance: (nextStatus) {
                        orderProvider.updateOrderStatus(
                          order.id,
                          nextStatus,
                          riderName: order.riderName ?? 'Bilal Ahmed',
                          riderPhone:
                              order.riderPhone ?? AppConstants.defaultRiderPhone,
                        );
                      },
                      onCancel: () => orderProvider.cancelOrder(order.id),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildCatalogTab(
    VendorModel vendor,
    List<ProductModel> products,
    ProductProvider productProvider,
  ) {
    final q = _catalogQuery.trim().toLowerCase();
    final visible = q.isEmpty
        ? products
        : products
            .where(
              (p) =>
                  p.name.toLowerCase().contains(q) ||
                  p.urduName.toLowerCase().contains(q),
            )
            .toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search your products...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _catalogQuery = v),
          ),
        ),
        Expanded(
          child: visible.isEmpty
              ? EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'No products listed yet',
                  subtitle: 'Tap Add Item below to add products to your shop.',
                  actionLabel: 'Add First Item',
                  onAction: () => _showAddProductSheet(vendor),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
                  itemCount: visible.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final p = visible[index];
                    return Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          AppNetworkImage(
                            imageUrl: p.imageUrl,
                            width: 62,
                            height: 62,
                            memCacheWidth: 200,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '${p.unit} • ${AppConstants.currencySymbol} ${p.effectivePrice.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    color: AppColors.primaryGreenDark,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  p.isAvailable ? 'In Stock' : 'Out of Stock',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: p.isAvailable
                                        ? AppColors.primaryGreen
                                        : AppColors.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'Edit Price',
                            onPressed: () => _showEditPriceDialog(p),
                            icon: const Icon(
                              Icons.edit_outlined,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          Switch.adaptive(
                            value: p.isAvailable,
                            activeTrackColor: AppColors.primaryGreen,
                            onChanged: (_) =>
                                productProvider.toggleProductAvailability(p.id),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildProfileTab(VendorModel vendor, AuthProvider auth) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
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
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: AppColors.accentOrangeSurface,
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: AppColors.accentOrange,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            auth.user?.name ?? 'Shop Owner',
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            auth.user?.phone ?? AppConstants.demoVendorPhone,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentOrangeSurface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Vendor Role',
                        style: TextStyle(
                          color: AppColors.accentOrange,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 24),
                _InfoRow(label: 'Assigned Shop', value: vendor.name),
                _InfoRow(label: 'Category', value: vendor.categoryName),
                _InfoRow(label: 'Address', value: vendor.address),
                _InfoRow(label: 'Open Hours', value: vendor.openHours),
                _InfoRow(
                  label: 'Delivery Fee',
                  value:
                      '${AppConstants.currencySymbol} ${vendor.deliveryFee.toStringAsFixed(0)}',
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _switchRoleLogout,
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('Switch Role / Log Out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VendorKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color tint;

  const _VendorKpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: tint, size: 22),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _VendorOrderCard extends StatelessWidget {
  final OrderModel order;
  final void Function(OrderStatus nextStatus) onAdvance;
  final VoidCallback onCancel;

  const _VendorOrderCard({
    required this.order,
    required this.onAdvance,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final timeStr = DateFormat('h:mm a').format(order.createdAt);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${order.orderNumber} • $timeStr',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              OrderStatusBadge(status: order.status, compact: true),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Customer: ${order.customerName}',
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          Text(
            order.deliveryAddress,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const Divider(height: 18),
          ...order.items.map(
            (i) => Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${i.quantity}x ${i.product.name} (${i.product.unit})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  Text(
                    '${AppConstants.currencySymbol} ${i.lineTotal.toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total: ${AppConstants.currencySymbol} ${order.totalAmount.toStringAsFixed(0)} (${order.paymentMethod.title})',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryGreenDark,
                  fontSize: 13,
                ),
              ),
              if (order.riderName != null)
                Text(
                  'Rider: ${order.riderName}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          if (order.status.isActive) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onCancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () {
                      switch (order.status) {
                        case OrderStatus.confirmed:
                          onAdvance(OrderStatus.preparing);
                          break;
                        case OrderStatus.preparing:
                          onAdvance(OrderStatus.outForDelivery);
                          break;
                        case OrderStatus.outForDelivery:
                          onAdvance(OrderStatus.delivered);
                          break;
                        case OrderStatus.delivered:
                        case OrderStatus.cancelled:
                          break;
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    child: Text(
                      order.status == OrderStatus.confirmed
                          ? 'Start Packing'
                          : order.status == OrderStatus.preparing
                              ? 'Dispatch Rider'
                              : 'Mark Delivered',
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
