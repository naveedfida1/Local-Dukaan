import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/order_model.dart';
import '../../models/vendor_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/cart_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/vendor_provider.dart';
import '../../widgets/custom_button.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late final TextEditingController _addressController;
  final TextEditingController _noteController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final location = context.read<LocationProvider>();
    _addressController = TextEditingController(text: location.currentAddress);
  }

  @override
  void dispose() {
    _addressController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _placeOrder() async {
    final address = _addressController.text.trim();
    if (address.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter your delivery address.')),
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final cart = context.read<CartProvider>();
    final location = context.read<LocationProvider>();
    final vendorProvider = context.read<VendorProvider>();
    final orderProvider = context.read<OrderProvider>();

    if (cart.isEmpty) return;

    final vendor = vendorProvider.getVendorById(cart.activeVendorId ?? '') ??
        VendorModel(
          id: cart.activeVendorId ?? 'v_sabzi_1',
          name: cart.activeVendorName ?? 'LocalDukan Partner Shop',
          categoryId: 'kiryana',
          categoryName: 'Neighborhood Shop',
          description: '',
          address: 'Main Market, Lahore',
          area: location.currentArea,
          phone: '',
          latitude: location.latitude - 0.005,
          longitude: location.longitude - 0.004,
        );

    final order = await orderProvider.placeOrder(
      userId: auth.user?.id ?? 'guest_user',
      customerName: auth.user?.name ?? 'Customer',
      customerPhone: auth.user?.phone ?? '',
      vendor: vendor,
      items: cart.items,
      subtotal: cart.subtotal,
      deliveryFee: cart.deliveryFee,
      discount: cart.promoDiscount,
      totalAmount: cart.totalAmount,
      deliveryAddress: address,
      deliveryLat: location.latitude,
      deliveryLng: location.longitude,
      deliveryNote: _noteController.text.trim(),
    );

    if (!mounted || order == null) return;

    await cart.clearCart();
    if (!mounted) return;

    await _showOrderSuccessDialog(order);
  }

  Future<void> _showOrderSuccessDialog(OrderModel order) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return Dialog(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 84,
                  height: 84,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryGreenSurface,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.primaryGreen,
                    size: 56,
                  ),
                )
                    .animate()
                    .scale(
                      begin: const Offset(0.4, 0.4),
                      end: const Offset(1.0, 1.0),
                      duration: 500.ms,
                      curve: Curves.elasticOut,
                    )
                    .fadeIn(),
                const SizedBox(height: 18),
                Text(
                  'Order Confirmed!',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryGreenDark,
                      ),
                ).animate().fadeIn(delay: 140.ms),
                const SizedBox(height: 6),
                Text(
                  'Order ${order.orderNumber} has been sent directly to ${order.vendorName}.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ).animate().fadeIn(delay: 200.ms),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.accentOrangeSurface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'Estimated Delivery: ${order.estimatedMinutes} mins',
                    style: const TextStyle(
                      color: AppColors.accentOrange,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                CustomButton(
                  label: 'Track Live Order',
                  icon: Icons.delivery_dining_rounded,
                  useGradient: true,
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      AppRoutes.orderTracking,
                      (route) => route.settings.name == AppRoutes.home,
                      arguments: order,
                    );
                  },
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      AppRoutes.home,
                      (_) => false,
                    );
                  },
                  child: const Text('Back to Home'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = context.watch<CartProvider>();
    final orderProvider = context.watch<OrderProvider>();
    final location = context.watch<LocationProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Checkout')),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Delivery Address Card
                  _SectionCard(
                    title: 'Delivery Address',
                    icon: Icons.location_on_rounded,
                    trailing: TextButton(
                      onPressed: () async {
                        await location.refreshGpsLocation();
                        if (mounted) {
                          _addressController.text = location.currentAddress;
                        }
                      },
                      child: const Text('Use GPS'),
                    ),
                    child: Column(
                      children: [
                        TextField(
                          controller: _addressController,
                          maxLines: 2,
                          decoration: const InputDecoration(
                            labelText: 'House / Street / Block',
                            prefixIcon: Icon(Icons.home_outlined),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _noteController,
                          decoration: const InputDecoration(
                            labelText: 'Delivery Instructions (optional)',
                            hintText: 'e.g. Ring gate bell once, call on arrival',
                            prefixIcon: Icon(Icons.note_alt_outlined),
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn().slideY(begin: 0.06, end: 0),

                  const SizedBox(height: 14),

                  // Payment Method Card
                  _SectionCard(
                    title: 'Payment Method',
                    icon: Icons.payments_outlined,
                    trailing: TextButton(
                      onPressed: () async {
                        final result = await Navigator.pushNamed(
                          context,
                          AppRoutes.payment,
                          arguments: {
                            'selectedMethod':
                                orderProvider.selectedPaymentMethod,
                            'selectAndReturn': true,
                          },
                        );
                        if (result is PaymentMethodType && mounted) {
                          await orderProvider.setPaymentMethod(result);
                        }
                      },
                      child: const Text('Change'),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primaryGreenSurface,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            orderProvider.selectedPaymentMethod ==
                                    PaymentMethodType.cod
                                ? Icons.money_rounded
                                : Icons.account_balance_wallet_rounded,
                            color: AppColors.primaryGreen,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                orderProvider.selectedPaymentMethod.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                orderProvider.selectedPaymentMethod.subtitle,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.primaryGreen,
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 80.ms).slideY(begin: 0.06, end: 0),

                  const SizedBox(height: 14),

                  // Order Summary Card
                  _SectionCard(
                    title: 'Order Summary (${cart.totalItemCount} items)',
                    icon: Icons.receipt_long_rounded,
                    child: Column(
                      children: [
                        ...cart.items.map(
                          (item) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceVariant,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${item.quantity}x',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    '${item.product.name} (${item.product.unit})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '${AppConstants.currencySymbol} ${item.lineTotal.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 18),
                        _SummaryLine(
                          label: 'Subtotal',
                          value:
                              '${AppConstants.currencySymbol} ${cart.subtotal.toStringAsFixed(0)}',
                        ),
                        const SizedBox(height: 6),
                        _SummaryLine(
                          label: 'Delivery Fee',
                          value: cart.deliveryFee == 0
                              ? 'FREE'
                              : '${AppConstants.currencySymbol} ${cart.deliveryFee.toStringAsFixed(0)}',
                        ),
                        if (cart.promoDiscount > 0) ...[
                          const SizedBox(height: 6),
                          _SummaryLine(
                            label: 'Discount',
                            value:
                                '- ${AppConstants.currencySymbol} ${cart.promoDiscount.toStringAsFixed(0)}',
                          ),
                        ],
                        const Divider(height: 18),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Total Payable',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '${AppConstants.currencySymbol} ${cart.totalAmount.toStringAsFixed(0)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color: AppColors.primaryGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 140.ms).slideY(begin: 0.06, end: 0),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: CustomButton(
              label:
                  'Place Order • ${AppConstants.currencySymbol} ${cart.totalAmount.toStringAsFixed(0)}',
              icon: Icons.check_circle_outline_rounded,
              useGradient: true,
              isLoading: orderProvider.isPlacingOrder,
              onPressed: cart.isEmpty ? null : _placeOrder,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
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
              Icon(icon, size: 20, color: AppColors.primaryGreen),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryLine({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
