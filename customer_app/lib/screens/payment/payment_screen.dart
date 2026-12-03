import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../models/order_model.dart';
import '../../providers/order_provider.dart';
import '../../widgets/custom_button.dart';

class PaymentScreen extends StatefulWidget {
  final PaymentMethodType? selectedMethod;
  final bool selectAndReturn;

  const PaymentScreen({
    super.key,
    this.selectedMethod,
    this.selectAndReturn = false,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late PaymentMethodType _selected;
  final TextEditingController _walletController = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    final orderProvider = context.read<OrderProvider>();
    _selected = widget.selectedMethod ?? orderProvider.selectedPaymentMethod;
    _walletController.text = orderProvider.walletPhone.isNotEmpty
        ? orderProvider.walletPhone
        : '03001234567';
  }

  @override
  void dispose() {
    _walletController.dispose();
    super.dispose();
  }

  Future<void> _confirmMethod() async {
    if (_selected != PaymentMethodType.cod &&
        !_formKey.currentState!.validate()) {
      return;
    }

    await context.read<OrderProvider>().setPaymentMethod(
          _selected,
          walletPhone: _walletController.text.trim(),
        );

    if (!mounted) return;
    if (widget.selectAndReturn) {
      Navigator.pop(context, _selected);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Default payment set to ${_selected.title}.'),
        ),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Payment Method')),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose how you want to pay',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Select Cash on Delivery or an instant Pakistani mobile wallet.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              _PaymentMethodTile(
                type: PaymentMethodType.jazzcash,
                title: 'JazzCash Mobile Account',
                subtitle: 'Instant MPIN checkout via JazzCash wallet',
                badgeText: 'Instant',
                accentColor: const Color(0xFFB71C1C),
                icon: Icons.phone_android_rounded,
                isSelected: _selected == PaymentMethodType.jazzcash,
                onTap: () =>
                    setState(() => _selected = PaymentMethodType.jazzcash),
              ).animate().fadeIn(delay: 60.ms).slideY(begin: 0.08, end: 0),
              const SizedBox(height: 12),
              _PaymentMethodTile(
                type: PaymentMethodType.easypaisa,
                title: 'EasyPaisa Wallet',
                subtitle: 'Pay quickly with your EasyPaisa mobile account',
                badgeText: 'Zero Fee',
                accentColor: const Color(0xFF00A859),
                icon: Icons.account_balance_wallet_rounded,
                isSelected: _selected == PaymentMethodType.easypaisa,
                onTap: () =>
                    setState(() => _selected = PaymentMethodType.easypaisa),
              ).animate().fadeIn(delay: 120.ms).slideY(begin: 0.08, end: 0),
              const SizedBox(height: 12),
              _PaymentMethodTile(
                type: PaymentMethodType.cod,
                title: 'Cash on Delivery (COD)',
                subtitle: 'Pay cash directly to the rider at your doorstep',
                badgeText: 'Most Popular',
                accentColor: AppColors.primaryGreen,
                icon: Icons.payments_rounded,
                isSelected: _selected == PaymentMethodType.cod,
                onTap: () => setState(() => _selected = PaymentMethodType.cod),
              ).animate().fadeIn(delay: 180.ms).slideY(begin: 0.08, end: 0),
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: _selected == PaymentMethodType.cod
                    ? const SizedBox.shrink()
                    : Container(
                        margin: const EdgeInsets.only(top: 16),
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
                              '${_selected.title} Account Number',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _walletController,
                              keyboardType: TextInputType.phone,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(11),
                              ],
                              validator: (val) {
                                final digits = (val ?? '').trim();
                                if (digits.length != 11 ||
                                    !digits.startsWith('03')) {
                                  return 'Enter valid 11-digit mobile number (03XXXXXXXXX)';
                                }
                                return null;
                              },
                              decoration: const InputDecoration(
                                hintText: '03001234567',
                                prefixIcon: Icon(Icons.phone_iphone_rounded),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'You will receive an MPIN prompt on your mobile wallet when confirming digital payment.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primaryGreenSurface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      color: AppColors.primaryGreen,
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'All digital transactions are encrypted and protected by LocalDukan buyer guarantee.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.primaryGreenDark,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              CustomButton(
                label: 'Confirm ${_selected.title}',
                icon: Icons.check_rounded,
                useGradient: true,
                onPressed: _confirmMethod,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentMethodTile extends StatelessWidget {
  final PaymentMethodType type;
  final String title;
  final String subtitle;
  final String badgeText;
  final Color accentColor;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _PaymentMethodTile({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    required this.accentColor,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected
              ? accentColor.withValues(alpha: 0.06)
              : Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isSelected ? accentColor : AppColors.border,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accentColor.withValues(alpha: 0.14),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Row(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: accentColor, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          title,
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badgeText,
                          style: TextStyle(
                            color: accentColor,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            AnimatedScale(
              scale: isSelected ? 1.05 : 0.9,
              duration: const Duration(milliseconds: 180),
              child: Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: isSelected ? accentColor : AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
