import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  Future<void> _chooseRole(BuildContext context, UserRole role) async {
    await context.read<AuthProvider>().setSelectedRole(role);
    if (!context.mounted) return;
    Navigator.pushReplacementNamed(context, AppRoutes.login);
  }

  @override
  Widget build(BuildContext context) {
    final selectedRole = context.watch<AuthProvider>().selectedRole;

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.primaryGradient,
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Branded Header
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Icon(
                            Icons.storefront_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          AppConstants.appName,
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                        ),
                      ],
                    ).animate().fadeIn(duration: 350.ms),
                    const SizedBox(height: 18),
                    Text(
                      'Login as Customer, Admin, or Vendor',
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                    )
                        .animate()
                        .fadeIn(delay: 80.ms, duration: 360.ms)
                        .slideY(begin: 0.14, end: 0),
                    const SizedBox(height: 6),
                    Text(
                      'One app for neighborhood shoppers, partner dukans, and platform administrators.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                    ).animate().fadeIn(delay: 140.ms),
                  ],
                ),
              ),

              // White curved panel with 3 role cards
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(30),
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Choose your account type',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Each role has its own demo number and workspace in this app.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 18),

                        _RoleOptionCard(
                          key: const ValueKey('role_card_customer'),
                          role: UserRole.customer,
                          icon: Icons.shopping_bag_rounded,
                          accentColor: AppColors.primaryGreen,
                          surfaceColor: AppColors.primaryGreenSurface,
                          features: const [
                            'Browse 30+ nearby neighborhood shops',
                            'Fast checkout & live rider tracking',
                          ],
                          isSelected: selectedRole == UserRole.customer,
                          delayMs: 80,
                          onTap: () => _chooseRole(context, UserRole.customer),
                        ),
                        const SizedBox(height: 14),

                        _RoleOptionCard(
                          key: const ValueKey('role_card_admin'),
                          role: UserRole.admin,
                          icon: Icons.admin_panel_settings_rounded,
                          accentColor: const Color(0xFF1565C0),
                          surfaceColor: AppColors.infoLight,
                          features: const [
                            'Verify vendors & monitor all categories',
                            'Track platform GMV & order operations',
                          ],
                          isSelected: selectedRole == UserRole.admin,
                          delayMs: 240,
                          onTap: () => _chooseRole(context, UserRole.admin),
                        ),
                        const SizedBox(height: 14),

                        _RoleOptionCard(
                          key: const ValueKey('role_card_vendor'),
                          role: UserRole.vendor,
                          icon: Icons.storefront_rounded,
                          accentColor: AppColors.accentOrange,
                          surfaceColor: AppColors.accentOrangeSurface,
                          features: const [
                            'Manage shop catalog, stock & open hours',
                            'Accept, pack & dispatch rider orders',
                          ],
                          isSelected: selectedRole == UserRole.vendor,
                          delayMs: 320,
                          onTap: () => _chooseRole(context, UserRole.vendor),
                        ),

                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.sms_outlined,
                                color: AppColors.primaryGreen,
                                size: 20,
                              ),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Tip: In demo mode you can sign in with OTP 123456 using each role’s reserved demo number shown above.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ).animate().fadeIn(delay: 320.ms),
                      ],
                    ),
                  ),
                ).animate().slideY(
                      begin: 0.06,
                      end: 0,
                      duration: 380.ms,
                      curve: Curves.easeOutCubic,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleOptionCard extends StatelessWidget {
  final UserRole role;
  final IconData icon;
  final Color accentColor;
  final Color surfaceColor;
  final List<String> features;
  final bool isSelected;
  final int delayMs;
  final VoidCallback onTap;

  const _RoleOptionCard({
    super.key,
    required this.role,
    required this.icon,
    required this.accentColor,
    required this.surfaceColor,
    required this.features,
    required this.isSelected,
    required this.delayMs,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isSelected ? accentColor : AppColors.border,
              width: isSelected ? 1.8 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: accentColor.withValues(alpha: isSelected ? 0.10 : 0.03),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Icon(icon, color: accentColor, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            role.statementTitle,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 15,
                          color: accentColor,
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      role.subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Demo: ${role.demoFormatted}',
                        style: TextStyle(
                          color: accentColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...features.map(
                      (item) => Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 13.5,
                              color: accentColor,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                item,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    )
        .animate()
        .fadeIn(delay: Duration(milliseconds: delayMs), duration: 320.ms)
        .slideY(begin: 0.08, end: 0);
  }
}
