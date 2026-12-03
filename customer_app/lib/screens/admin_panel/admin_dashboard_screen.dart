import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/order_model.dart';
import '../../models/user_model.dart';
import '../../models/vendor_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/vendor_provider.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/order_status_badge.dart';
import '../../widgets/shimmer_loading.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _tabIndex = 0;
  String _vendorCategoryFilter = 'all';
  String _vendorSearch = '';
  String _orderStatusFilter = 'all';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initData());
  }

  Future<void> _initData() async {
    final auth = context.read<AuthProvider>();
    await Future.wait([
      context.read<VendorProvider>().loadVendors(),
      context.read<ProductProvider>().loadAllProducts(),
      context.read<OrderProvider>().loadOrders(auth.user?.id ?? 'admin_demo'),
    ]);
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

  void _showAddVendorDialog(VendorProvider vendorProvider) {
    final nameCtrl = TextEditingController();
    final areaCtrl = TextEditingController(text: 'Gulberg III');
    final addressCtrl = TextEditingController(text: 'Main Market, Gulberg III');
    final phoneCtrl = TextEditingController(text: '+923001122334');
    final feeCtrl = TextEditingController(text: '40');
    String selectedCatId = 'sabzi';

    final catMap = {
      'sabzi': 'Sabzi Wala',
      'dairy': 'Doodh & Dairy',
      'qasai': 'Fresh Meat',
      'kiryana': 'Kiryana',
      'bakery': 'Bakery & Nan',
      'fruits': 'Fresh Fruits',
    };

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Onboard Neighborhood Shop'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Shop Name *'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: selectedCatId,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: catMap.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      setDialogState(() => selectedCatId = v);
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: areaCtrl,
                  decoration: const InputDecoration(labelText: 'Area'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: addressCtrl,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: phoneCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Account Phone',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: feeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Fee (Rs.)',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final newVendor = VendorModel(
                  id: 'v_admin_${DateTime.now().millisecondsSinceEpoch}',
                  name: name,
                  categoryId: selectedCatId,
                  categoryName: catMap[selectedCatId] ?? 'Kiryana',
                  description:
                      'Verified partner neighborhood shop onboarded via Admin Panel.',
                  address: addressCtrl.text.trim(),
                  area: areaCtrl.text.trim(),
                  phone: phoneCtrl.text.trim(),
                  bannerUrl:
                      'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=640&q=75',
                  logoUrl:
                      'https://images.unsplash.com/photo-1578916171728-46686eac8d58?auto=format&fit=crop&w=320&q=70',
                  latitude: 31.5204,
                  longitude: 74.3587,
                  distanceKm: 1.2,
                  deliveryTimeMinutes: 22,
                  deliveryFee: double.tryParse(feeCtrl.text.trim()) ?? 40,
                  isOpen: true,
                  isVerified: true,
                );
                vendorProvider.addVendor(newVendor);
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${newVendor.name} onboarded!')),
                );
              },
              child: const Text('Onboard'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final vendorProvider = context.watch<VendorProvider>();
    final productProvider = context.watch<ProductProvider>();
    final orderProvider = context.watch<OrderProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('LocalDukan Admin'),
            Text(
              'Platform Operations & Vendor Control',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.info,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: IndexedStack(
        index: _tabIndex,
        children: [
          _buildOverviewTab(
            vendorProvider,
            productProvider,
            orderProvider,
            auth,
          ),
          _buildVendorsTab(vendorProvider),
          _buildOrdersTab(orderProvider),
          _buildPortalsTab(auth, vendorProvider, orderProvider),
        ],
      ),
      floatingActionButton: _tabIndex == 1
          ? FloatingActionButton.extended(
              onPressed: () => _showAddVendorDialog(vendorProvider),
              backgroundColor: AppColors.primaryGreen,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_business_rounded),
              label: const Text('Add Shop'),
            )
          : null,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tabIndex,
        onTap: (i) => setState(() => _tabIndex = i),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.analytics_outlined),
            activeIcon: Icon(Icons.analytics_rounded),
            label: 'Overview',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.storefront_outlined),
            activeIcon: Icon(Icons.storefront_rounded),
            label: 'Vendors',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.receipt_long_outlined),
            activeIcon: Icon(Icons.receipt_long_rounded),
            label: 'Orders',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.admin_panel_settings_outlined),
            activeIcon: Icon(Icons.admin_panel_settings_rounded),
            label: 'Admin',
          ),
        ],
      ),
    );
  }

  Widget _buildOverviewTab(
    VendorProvider vendorProvider,
    ProductProvider productProvider,
    OrderProvider orderProvider,
    AuthProvider auth,
  ) {
    final vendors = vendorProvider.allVendors;
    final orders = orderProvider.orders;
    final openVendors = vendors.where((v) => v.isOpen).length;
    final totalGmv = orders
        .where((o) => o.status != OrderStatus.cancelled)
        .fold<double>(0, (sum, o) => sum + o.totalAmount);
    final categoryItems = vendorProvider.categories
        .where((c) => c.id != 'all')
        .toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0D47A1), Color(0xFF1976D2)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome, ${auth.user?.name ?? 'Platform Admin'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${vendors.length} Neighborhood Vendors • ${productProvider.allProducts.length} Active SKUs',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              final columns = width >= 720
                  ? 4
                  : width >= 560
                  ? 2
                  : 1;
              final cardHeight = width >= 720 ? 144.0 : 132.0;

              return GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: cardHeight,
                ),
                children: [
                  _AdminKpiCard(
                    label: 'Platform GMV',
                    value:
                        '${AppConstants.currencySymbol} ${totalGmv.toStringAsFixed(0)}',
                    icon: Icons.account_balance_wallet_rounded,
                    tint: AppColors.primaryGreen,
                    onTap: () => setState(() {
                      _orderStatusFilter = 'all';
                      _tabIndex = 2;
                    }),
                  ),
                  _AdminKpiCard(
                    label: 'Open Vendors',
                    value: '$openVendors / ${vendors.length}',
                    icon: Icons.storefront_rounded,
                    tint: AppColors.accentOrange,
                    onTap: () => setState(() {
                      _vendorCategoryFilter = 'all';
                      _vendorSearch = '';
                      _tabIndex = 1;
                    }),
                  ),
                  _AdminKpiCard(
                    label: 'Total Orders',
                    value: '${orders.length}',
                    icon: Icons.receipt_long_rounded,
                    tint: AppColors.info,
                    onTap: () => setState(() {
                      _orderStatusFilter = 'all';
                      _tabIndex = 2;
                    }),
                  ),
                  _AdminKpiCard(
                    label: 'Active Deliveries',
                    value: '${orderProvider.activeOrders.length}',
                    icon: Icons.delivery_dining_rounded,
                    tint: const Color(0xFF6A1B9A),
                    onTap: () => setState(() {
                      _orderStatusFilter = OrderStatus.outForDelivery.name;
                      _tabIndex = 2;
                    }),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 20),

          Text(
            'Vendors by Category',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ...categoryItems.map((cat) {
            final count = vendors.where((v) => v.categoryId == cat.id).length;
            final openCount = vendors
                .where((v) => v.categoryId == cat.id && v.isOpen)
                .length;
            return InkWell(
              onTap: () {
                setState(() {
                  _vendorCategoryFilter = cat.id;
                  _tabIndex = 1;
                });
              },
              borderRadius: BorderRadius.circular(14),
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: cat.accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.storefront_rounded,
                        color: cat.accentColor,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cat.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            '$openCount open • $count total shops',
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
                        color: AppColors.primaryGreenSurface,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$count Shops',
                        style: const TextStyle(
                          color: AppColors.primaryGreenDark,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildVendorsTab(VendorProvider vendorProvider) {
    final q = _vendorSearch.trim().toLowerCase();
    final filtered = vendorProvider.allVendors.where((v) {
      if (_vendorCategoryFilter != 'all' &&
          v.categoryId != _vendorCategoryFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        return v.name.toLowerCase().contains(q) ||
            v.area.toLowerCase().contains(q) ||
            v.categoryName.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            decoration: const InputDecoration(
              hintText: 'Search vendors by name or area...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _vendorSearch = v),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: vendorProvider.categories.map((cat) {
              final selected = _vendorCategoryFilter == cat.id;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text('${cat.name} (${cat.vendorCount})'),
                  selected: selected,
                  selectedColor: AppColors.primaryGreen,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.textPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) =>
                      setState(() => _vendorCategoryFilter = cat.id),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: filtered.isEmpty
              ? const EmptyState(
                  icon: Icons.store_mall_directory_outlined,
                  title: 'No matching vendors',
                  subtitle: 'Adjust your category filter or search term.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final v = filtered[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AppNetworkImage(
                                imageUrl: v.bannerUrl,
                                width: 64,
                                height: 64,
                                memCacheWidth: 240,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      v.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      '${v.categoryName} • ${v.area}',
                                      style: Theme.of(
                                        context,
                                      ).textTheme.bodySmall,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Rating ${v.rating} • ${v.deliveryTimeMinutes} min • Fee Rs. ${v.deliveryFee.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 18),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              FilterChip(
                                label: Text(v.isOpen ? 'Open' : 'Closed'),
                                selected: v.isOpen,
                                selectedColor: AppColors.primaryGreenSurface,
                                onSelected: (_) =>
                                    vendorProvider.toggleVendorOpenStatus(v.id),
                              ),
                              FilterChip(
                                label: Text(
                                  v.isVerified ? 'Verified' : 'Unverified',
                                ),
                                selected: v.isVerified,
                                selectedColor: AppColors.infoLight,
                                onSelected: (_) =>
                                    vendorProvider.toggleVendorVerified(v.id),
                              ),
                              FilterChip(
                                label: Text(
                                  v.isFeatured ? 'Featured' : 'Standard',
                                ),
                                selected: v.isFeatured,
                                selectedColor: AppColors.accentOrangeSurface,
                                onSelected: (_) =>
                                    vendorProvider.toggleVendorFeatured(v.id),
                              ),
                            ],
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

  Widget _buildOrdersTab(OrderProvider orderProvider) {
    final orders = orderProvider.orders.where((o) {
      if (_orderStatusFilter == 'all') return true;
      return o.status.name == _orderStatusFilter;
    }).toList();

    return Column(
      children: [
        SizedBox(
          height: 50,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            children: [
              for (final s in const [
                ('all', 'All'),
                ('confirmed', 'Confirmed'),
                ('preparing', 'Preparing'),
                ('outForDelivery', 'On Way'),
                ('delivered', 'Delivered'),
                ('cancelled', 'Cancelled'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(s.$2),
                    selected: _orderStatusFilter == s.$1,
                    selectedColor: AppColors.primaryGreen,
                    labelStyle: TextStyle(
                      color: _orderStatusFilter == s.$1
                          ? Colors.white
                          : AppColors.textPrimary,
                      fontSize: 12,
                    ),
                    onSelected: (_) =>
                        setState(() => _orderStatusFilter = s.$1),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: orders.isEmpty
              ? const EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No orders match filter',
                  subtitle: 'Platform-wide customer orders appear here.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: orders.length,
                  itemBuilder: (context, index) {
                    final o = orders[index];
                    final timeStr = DateFormat(
                      'dd MMM, h:mm a',
                    ).format(o.createdAt);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(14),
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
                                '${o.orderNumber} • $timeStr',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                ),
                              ),
                              OrderStatusBadge(status: o.status, compact: true),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Shop: ${o.vendorName}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            'Customer: ${o.customerName} • ${o.deliveryAddress}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '${AppConstants.currencySymbol} ${o.totalAmount.toStringAsFixed(0)} (${o.totalItemCount} items)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryGreenDark,
                                ),
                              ),
                              if (o.status.isActive)
                                Row(
                                  children: [
                                    TextButton(
                                      onPressed: () =>
                                          orderProvider.cancelOrder(o.id),
                                      style: TextButton.styleFrom(
                                        foregroundColor: AppColors.error,
                                      ),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      onPressed: () => orderProvider
                                          .advanceOrderStatus(o.id),
                                      style: ElevatedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                      ),
                                      child: const Text('Advance Step'),
                                    ),
                                  ],
                                ),
                            ],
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

  Widget _buildPortalsTab(
    AuthProvider auth,
    VendorProvider vendorProvider,
    OrderProvider orderProvider,
  ) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.infoLight,
                  child: const Icon(
                    Icons.admin_panel_settings_rounded,
                    color: AppColors.info,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        auth.user?.name ?? 'Admin',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        auth.user?.phone ?? AppConstants.demoAdminPhone,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${vendorProvider.allVendors.length} shops • '
                        '${orderProvider.orders.length} orders monitored',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.info,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Portal Accounts & Demo Numbers',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          ...UserRole.values.map(
            (role) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        role.statementTitle,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        role.subtitle,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  Text(
                    role.demoFormatted,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryGreenDark,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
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

class _AdminKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;

  const _AdminKpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(icon, color: tint, size: 22),
                  Icon(
                    Icons.arrow_outward_rounded,
                    color: AppColors.textMuted,
                    size: 16,
                  ),
                ],
              ),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(label, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
