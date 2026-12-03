import 'package:flutter/material.dart';

import '../config/constants.dart';

class QuantitySelector extends StatelessWidget {
  final int quantity;
  final VoidCallback onAdd;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final bool compact;
  final bool enabled;

  const QuantitySelector({
    super.key,
    required this.quantity,
    required this.onAdd,
    required this.onIncrement,
    required this.onDecrement,
    this.compact = false,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (child, animation) => ScaleTransition(
        scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: quantity <= 0
          ? _AddButton(
              key: const ValueKey('add_btn'),
              onTap: enabled ? onAdd : null,
              compact: compact,
            )
          : _StepperPill(
              key: const ValueKey('stepper_pill'),
              quantity: quantity,
              onIncrement: enabled ? onIncrement : null,
              onDecrement: enabled ? onDecrement : null,
              compact: compact,
            ),
    );
  }
}

class _AddButton extends StatelessWidget {
  final VoidCallback? onTap;
  final bool compact;

  const _AddButton({
    super.key,
    required this.onTap,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final disabled = onTap == null;
    return Material(
      color: disabled ? AppColors.surfaceVariant : AppColors.primaryGreen,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12,
            vertical: compact ? 6 : 7,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.add_rounded,
                size: compact ? 16 : 18,
                color: disabled ? AppColors.textMuted : Colors.white,
              ),
              const SizedBox(width: 3),
              Text(
                disabled ? 'Out' : 'Add',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: disabled ? AppColors.textMuted : Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepperPill extends StatelessWidget {
  final int quantity;
  final VoidCallback? onIncrement;
  final VoidCallback? onDecrement;
  final bool compact;

  const _StepperPill({
    super.key,
    required this.quantity,
    required this.onIncrement,
    required this.onDecrement,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final size = compact ? 26.0 : 30.0;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primaryGreenSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: AppColors.primaryGreen.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _IconStepButton(
            icon: quantity == 1 ? Icons.delete_outline_rounded : Icons.remove_rounded,
            onTap: onDecrement,
            size: size,
            color: AppColors.primaryGreen,
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            transitionBuilder: (child, anim) => ScaleTransition(
              scale: anim,
              child: child,
            ),
            child: Padding(
              key: ValueKey<int>(quantity),
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8),
              child: Text(
                '$quantity',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppColors.primaryGreenDark,
                      fontWeight: FontWeight.w700,
                      fontSize: compact ? 13 : 14,
                    ),
              ),
            ),
          ),
          _IconStepButton(
            icon: Icons.add_rounded,
            onTap: onIncrement,
            size: size,
            color: Colors.white,
            backgroundColor: AppColors.primaryGreen,
          ),
        ],
      ),
    );
  }
}

class _IconStepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final Color color;
  final Color? backgroundColor;

  const _IconStepButton({
    required this.icon,
    required this.onTap,
    required this.size,
    required this.color,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor ?? Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: size,
          height: size,
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }
}
