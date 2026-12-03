import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/order_status_badge.dart';

class _TrackingStep {
  final OrderStatus status;
  final String title;
  final String subtitle;
  final IconData icon;

  const _TrackingStep({
    required this.status,
    required this.title,
    required this.subtitle,
    required this.icon,
  });
}

class OrderTrackingScreen extends StatelessWidget {
  final OrderModel order;

  const OrderTrackingScreen({
    super.key,
    required this.order,
  });

  static const List<_TrackingStep> _steps = [
    _TrackingStep(
      status: OrderStatus.confirmed,
      title: 'Order Confirmed',
      subtitle: 'Confirmed directly by the shopkeeper',
      icon: Icons.verified_rounded,
    ),
    _TrackingStep(
      status: OrderStatus.preparing,
      title: 'Packing Fresh Items',
      subtitle: 'Vendor is weighing & packing your order',
      icon: Icons.inventory_2_rounded,
    ),
    _TrackingStep(
      status: OrderStatus.outForDelivery,
      title: 'Out for Delivery',
      subtitle: 'Neighborhood rider is on the way',
      icon: Icons.delivery_dining_rounded,
    ),
    _TrackingStep(
      status: OrderStatus.delivered,
      title: 'Delivered',
      subtitle: 'Handed over fresh at your doorstep',
      icon: Icons.home_rounded,
    ),
  ];

  Future<void> _callNumber(BuildContext context, String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Phone: $phone')),
      );
    }
  }

  void _openLiveMapDialog(BuildContext context, OrderModel currentOrder) {
    final vendorPos =
        LatLng(currentOrder.vendorLatitude, currentOrder.vendorLongitude);
    final customerPos =
        LatLng(currentOrder.deliveryLatitude, currentOrder.deliveryLongitude);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SizedBox(
          height: MediaQuery.of(context).size.height * 0.62,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Delivery Route (${currentOrder.orderNumber})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(18),
                  ),
                  child: kIsWeb
                      ? Container(
                          color: AppColors.primaryGreenSurface,
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.route_rounded,
                                size: 48,
                                color: AppColors.primaryGreen,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                '${currentOrder.vendorName} → Delivery Drop-off',
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                currentOrder.deliveryAddress,
                                textAlign: TextAlign.center,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Shop (${vendorPos.latitude.toStringAsFixed(4)}, ${vendorPos.longitude.toStringAsFixed(4)}) • '
                                'Drop-off (${customerPos.latitude.toStringAsFixed(4)}, ${customerPos.longitude.toStringAsFixed(4)})',
                                textAlign: TextAlign.center,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        )
                      : GoogleMap(
                          initialCameraPosition: CameraPosition(
                            target: customerPos,
                            zoom: 14.5,
                          ),
                          markers: {
                            Marker(
                              markerId: const MarkerId('vendor'),
                              position: vendorPos,
                              infoWindow:
                                  InfoWindow(title: currentOrder.vendorName),
                            ),
                            Marker(
                              markerId: const MarkerId('customer'),
                              position: customerPos,
                              infoWindow:
                                  const InfoWindow(title: 'Delivery Address'),
                            ),
                          },
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderProvider = context.watch<OrderProvider>();
    final liveOrder = orderProvider.getOrderById(order.id) ?? order;
    final activeStepIndex = liveOrder.status.stepIndex;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Track ${liveOrder.orderNumber}'),
        actions: [
          IconButton(
            tooltip: 'View Live Map',
            onPressed: () => _openLiveMapDialog(context, liveOrder),
            icon: const Icon(Icons.map_outlined),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ETA Banner Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryGreen.withValues(alpha: 0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OrderStatusBadge(status: liveOrder.status),
                      Text(
                        liveOrder.status == OrderStatus.delivered
                            ? 'Completed'
                            : 'ETA ${liveOrder.estimatedMinutes} mins',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(
                    liveOrder.vendorName,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    liveOrder.deliveryAddress,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn().slideY(begin: -0.06, end: 0),

            const SizedBox(height: 18),

            // Animated Stepper
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Live Order Progress',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      if (liveOrder.status.isActive)
                        TextButton.icon(
                          onPressed: () =>
                              orderProvider.advanceOrderStatus(liveOrder.id),
                          icon: const Icon(Icons.fast_forward_rounded, size: 17),
                          label: const Text('Simulate Step'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ...List.generate(_steps.length, (index) {
                    final step = _steps[index];
                    final isDone = activeStepIndex >= index;
                    final isCurrent = activeStepIndex == index &&
                        liveOrder.status != OrderStatus.delivered;
                    final isLast = index == _steps.length - 1;

                    return IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 300),
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isDone
                                      ? AppColors.primaryGreen
                                      : AppColors.surfaceVariant,
                                  border: Border.all(
                                    color: isCurrent
                                        ? AppColors.accentOrange
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                                child: Icon(
                                  step.icon,
                                  size: 18,
                                  color: isDone
                                      ? Colors.white
                                      : AppColors.textMuted,
                                ),
                              )
                                  .animate(
                                    target: isCurrent ? 1 : 0,
                                  )
                                  .scale(
                                    begin: const Offset(1, 1),
                                    end: const Offset(1.08, 1.08),
                                    duration: 400.ms,
                                  ),
                              if (!isLast)
                                Expanded(
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 320),
                                    width: 3,
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: activeStepIndex > index
                                          ? AppColors.primaryGreen
                                          : AppColors.border,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 22),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    step.title,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: isDone
                                              ? AppColors.textPrimary
                                              : AppColors.textMuted,
                                        ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    step.subtitle,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: isDone
                                              ? AppColors.textSecondary
                                              : AppColors.textMuted,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ).animate().fadeIn(delay: 100.ms),

            const SizedBox(height: 16),

            // Assigned Rider Card (rider-only contact)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: AppColors.accentOrangeSurface,
                    child: const Icon(
                      Icons.delivery_dining_rounded,
                      color: AppColors.accentOrange,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          liveOrder.riderName ?? 'LocalDukan Rider',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        Text(
                          (liveOrder.riderPhone != null &&
                                  liveOrder.riderPhone!.trim().isNotEmpty)
                              ? 'Assigned Delivery Rider • Call Rider'
                              : 'Rider will be assigned shortly',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton.filled(
                    tooltip: 'Call Delivery Rider',
                    onPressed: () {
                      final phone = liveOrder.riderPhone?.trim() ?? '';
                      if (phone.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Delivery rider will be assigned shortly.',
                            ),
                          ),
                        );
                        return;
                      }
                      _callNumber(context, phone);
                    },
                    style: IconButton.styleFrom(
                      backgroundColor: (liveOrder.riderPhone != null &&
                              liveOrder.riderPhone!.trim().isNotEmpty)
                          ? AppColors.primaryGreenSurface
                          : AppColors.surfaceVariant,
                      foregroundColor: (liveOrder.riderPhone != null &&
                              liveOrder.riderPhone!.trim().isNotEmpty)
                          ? AppColors.primaryGreen
                          : AppColors.textMuted,
                    ),
                    icon: const Icon(Icons.call_rounded),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 160.ms),

            const SizedBox(height: 16),

            // Order Items Summary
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
                  Text(
                    'Items (${liveOrder.totalItemCount})',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  ...liveOrder.items.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${item.quantity}x ${item.product.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          Text(
                            '${AppConstants.currencySymbol} ${item.lineTotal.toStringAsFixed(0)}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Total (${liveOrder.paymentMethod.title})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        '${AppConstants.currencySymbol} ${liveOrder.totalAmount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: AppColors.primaryGreen,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (liveOrder.status == OrderStatus.delivered &&
                !liveOrder.isReviewed) ...[
              const SizedBox(height: 20),
              CustomButton(
                label: 'Rate & Review Shop',
                icon: Icons.star_rate_rounded,
                backgroundColor: AppColors.accentOrange,
                onPressed: () => Navigator.pushNamed(
                  context,
                  AppRoutes.review,
                  arguments: liveOrder,
                ),
              ).animate().fadeIn().scale(
                    begin: const Offset(0.95, 0.95),
                    end: const Offset(1, 1),
                  ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
