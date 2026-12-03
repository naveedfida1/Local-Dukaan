import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../config/constants.dart';
import '../models/order_model.dart';

class OrderStatusBadge extends StatelessWidget {
  final OrderStatus status;
  final bool compact;

  const OrderStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = _styleForStatus(status);

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: style.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: style.foreground.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (status.isActive)
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: style.foreground,
                shape: BoxShape.circle,
              ),
            )
                .animate(onPlay: (controller) => controller.repeat(reverse: true))
                .scale(
                  begin: const Offset(0.8, 0.8),
                  end: const Offset(1.3, 1.3),
                  duration: 850.ms,
                )
          else
            Icon(style.icon, size: 13, color: style.foreground),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: style.foreground,
                  fontWeight: FontWeight.w700,
                  fontSize: compact ? 11 : 12,
                ),
          ),
        ],
      ),
    );
  }

  _BadgeVisual _styleForStatus(OrderStatus status) {
    switch (status) {
      case OrderStatus.confirmed:
        return const _BadgeVisual(
          background: AppColors.infoLight,
          foreground: AppColors.info,
          icon: Icons.check_circle_outline_rounded,
        );
      case OrderStatus.preparing:
        return const _BadgeVisual(
          background: AppColors.accentOrangeSurface,
          foreground: AppColors.accentOrange,
          icon: Icons.inventory_2_outlined,
        );
      case OrderStatus.outForDelivery:
        return const _BadgeVisual(
          background: AppColors.primaryGreenSurface,
          foreground: AppColors.primaryGreen,
          icon: Icons.delivery_dining_rounded,
        );
      case OrderStatus.delivered:
        return const _BadgeVisual(
          background: AppColors.successLight,
          foreground: AppColors.success,
          icon: Icons.verified_rounded,
        );
      case OrderStatus.cancelled:
        return const _BadgeVisual(
          background: AppColors.errorLight,
          foreground: AppColors.error,
          icon: Icons.cancel_outlined,
        );
    }
  }
}

class _BadgeVisual {
  final Color background;
  final Color foreground;
  final IconData icon;

  const _BadgeVisual({
    required this.background,
    required this.foreground,
    required this.icon,
  });
}
