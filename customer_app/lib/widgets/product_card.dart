import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/constants.dart';
import '../models/product_model.dart';
import '../providers/cart_provider.dart';
import 'quantity_selector.dart';
import 'shimmer_loading.dart';

class ProductCard extends StatelessWidget {
  final ProductModel product;
  final String vendorName;
  final double vendorDeliveryFee;
  final VoidCallback? onTap;
  final VoidCallback? onVendorConflict;

  const ProductCard({
    super.key,
    required this.product,
    this.vendorName = '',
    this.vendorDeliveryFee = AppConstants.standardDeliveryFee,
    this.onTap,
    this.onVendorConflict,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<CartProvider>(
      builder: (context, cart, _) {
        final quantity = cart.quantityForProduct(product.id);

        return Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onTap ?? () => _showQuickDetailSheet(context),
            borderRadius: BorderRadius.circular(16),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: quantity > 0
                      ? AppColors.primaryGreen.withValues(alpha: 0.45)
                      : AppColors.border,
                  width: quantity > 0 ? 1.4 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      AppNetworkImage(
                        imageUrl: product.imageUrl,
                        height: 108,
                        width: double.infinity,
                        fit: BoxFit.contain,
                        backgroundColor: AppColors.surfaceVariant,
                        memCacheWidth: 320,
                        borderRadius: BorderRadius.circular(12),
                        fallbackIcon: Icons.shopping_basket_rounded,
                        fallbackColor: AppColors.primaryGreen,
                      ),
                      if (product.hasDiscount)
                        Positioned(
                          top: 7,
                          left: 7,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.accentOrange,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '-${product.discountPercentage}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      if (product.isFreshToday)
                        Positioned(
                          bottom: 7,
                          right: 7,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Fresh',
                              style: TextStyle(
                                color: AppColors.primaryGreen,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                        ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    product.urduName.isNotEmpty
                        ? '${product.unit} • ${product.urduName}'
                        : product.unit,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 11.5,
                        ),
                  ),
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (product.hasDiscount)
                              Text(
                                '${AppConstants.currencySymbol} ${product.price.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                            Text(
                              '${AppConstants.currencySymbol} ${product.effectivePrice.toStringAsFixed(0)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    color: AppColors.primaryGreenDark,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                            ),
                          ],
                        ),
                      ),
                      QuantitySelector(
                        compact: true,
                        enabled: product.isAvailable,
                        quantity: quantity,
                        onAdd: () => _handleAdd(context, cart),
                        onIncrement: () => cart.incrementQuantity(product.id),
                        onDecrement: () => cart.decrementQuantity(product.id),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleAdd(BuildContext context, CartProvider cart) async {
    if (cart.hasVendorConflict(product.vendorId)) {
      if (onVendorConflict != null) {
        onVendorConflict!();
        return;
      }
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Start a new basket?'),
          content: Text(
            'Your cart already contains items from ${cart.activeVendorName ?? 'another shop'}. Replace them with items from ${vendorName.isNotEmpty ? vendorName : product.vendorName}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Keep Current'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Replace Cart'),
            ),
          ],
        ),
      );
      if (replace != true) return;
      await cart.addItem(
        product,
        vendorName: vendorName,
        deliveryFee: vendorDeliveryFee,
        replaceExistingCart: true,
      );
      return;
    }

    await cart.addItem(
      product,
      vendorName: vendorName,
      deliveryFee: vendorDeliveryFee,
    );
  }

  void _showQuickDetailSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return Consumer<CartProvider>(
          builder: (context, cart, _) {
            final qty = cart.quantityForProduct(product.id);
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppNetworkImage(
                        imageUrl: product.imageUrl,
                        width: 96,
                        height: 96,
                        fit: BoxFit.contain,
                        backgroundColor: AppColors.surfaceVariant,
                        memCacheWidth: 320,
                        borderRadius: BorderRadius.circular(14),
                        fallbackIcon: Icons.shopping_basket_rounded,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.name,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            if (product.urduName.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                product.urduName,
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceVariant,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                product.unit,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (product.description.isNotEmpty)
                    Text(
                      product.description,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Price',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                          Text(
                            '${AppConstants.currencySymbol} ${product.effectivePrice.toStringAsFixed(0)}',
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
                      QuantitySelector(
                        quantity: qty,
                        enabled: product.isAvailable,
                        onAdd: () => _handleAdd(context, cart),
                        onIncrement: () => cart.incrementQuantity(product.id),
                        onDecrement: () => cart.decrementQuantity(product.id),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
