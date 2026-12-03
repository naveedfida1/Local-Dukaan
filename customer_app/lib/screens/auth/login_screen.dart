import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  String? _validatePhone(String? value, AuthProvider auth) {
    final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return 'Please enter your mobile number';
    }
    if (digits.length < 10 || digits.length > 11) {
      return 'Enter a valid Pakistani number (e.g. ${auth.selectedRole.demoDigits})';
    }
    final normalized = digits.startsWith('0') ? digits.substring(1) : digits;
    if (!normalized.startsWith('3')) {
      return 'Mobile number should start with 3 (e.g. ${auth.selectedRole.demoDigits})';
    }
    final reserved = auth.roleForReservedDemoPhone('${AppConstants.countryCode}$normalized');
    if (reserved != null && reserved != auth.selectedRole) {
      return 'Number reserved for ${reserved.label}. Use ${auth.selectedRole.demoFormatted} or switch role.';
    }
    return null;
  }

  Future<void> _submitPhone() async {
    FocusScope.of(context).unfocus();
    final auth = context.read<AuthProvider>();
    auth.clearError();

    if (!_formKey.currentState!.validate()) return;

    final raw = _phoneController.text.replaceAll(RegExp(r'\D'), '');
    final digits = raw.startsWith('0') ? raw.substring(1) : raw;
    final fullPhone = '${AppConstants.countryCode}$digits';

    final ok = await auth.sendOtp(fullPhone);
    if (!mounted) return;

    if (ok) {
      if (auth.isAuthenticated && auth.user != null) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.homeRouteForRole(auth.user!.role),
          (_) => false,
        );
      } else {
        Navigator.pushNamed(
          context,
          AppRoutes.otpVerification,
          arguments: {
            'phoneNumber': fullPhone,
            'verificationId': auth.verificationId,
          },
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AuthProvider>().selectedRole;

    final String headline;
    final String helperSubtitle;
    switch (role) {
      case UserRole.customer:
        headline = 'Fresh Mohalla Shopping\nStarts Here';
        helperSubtitle =
            'Sign in as Customer to order sabzi, doodh, meat & kiryana.';
        break;
      case UserRole.vendor:
        headline = 'Manage Your Neighborhood\nShop & Orders';
        helperSubtitle =
            'Sign in as Vendor to update prices, stock, and dispatch riders.';
        break;
      case UserRole.admin:
        headline = 'LocalDukan Operations\n& Platform Control';
        helperSubtitle =
            'Sign in as Admin to verify shops, monitor orders, and oversee metrics.';
        break;
    }

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: AppColors.primaryGradient,
        ),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Top Brand Header
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                        ),
                        TextButton.icon(
                          onPressed: () => Navigator.pushReplacementNamed(
                            context,
                            AppRoutes.roleSelection,
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.14),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                          ),
                          icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                          label: const Text('Switch Role'),
                        ),
                      ],
                    )
                        .animate()
                        .fadeIn(duration: 400.ms)
                        .slideX(begin: -0.1, end: 0),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentOrange,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        role.statementTitle.toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      headline,
                      style: Theme.of(context)
                          .textTheme
                          .headlineMedium
                          ?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                    )
                        .animate()
                        .fadeIn(delay: 120.ms, duration: 420.ms)
                        .slideY(begin: 0.15, end: 0),
                    const SizedBox(height: 8),
                    Text(
                      helperSubtitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                    ).animate().fadeIn(delay: 200.ms),
                  ],
                ),
              ),
              // White Curved Form Container
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 30, 24, 24),
                    child: Consumer<AuthProvider>(
                      builder: (context, auth, _) {
                        return Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Mobile Number (${role.label})',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w600),
                              ),
                              const SizedBox(height: 10),
                              TextFormField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(11),
                                ],
                                validator: (val) => _validatePhone(val, auth),
                                decoration: InputDecoration(
                                  hintText: role.demoDigits,
                                  prefixIcon: Container(
                                    margin: const EdgeInsets.only(right: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                    ),
                                    decoration: const BoxDecoration(
                                      border: Border(
                                        right:
                                            BorderSide(color: AppColors.border),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 22,
                                          height: 15,
                                          decoration: BoxDecoration(
                                            color: AppColors.primaryGreen,
                                            borderRadius:
                                                BorderRadius.circular(3),
                                          ),
                                          child: const Icon(
                                            Icons.nights_stay_rounded,
                                            size: 10,
                                            color: Colors.white,
                                          ),
                                        ),
                                        const SizedBox(width: 7),
                                        const Text(
                                          '+92',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ).animate().fadeIn(delay: 240.ms).slideY(
                                    begin: 0.1,
                                    end: 0,
                                  ),
                              if (auth.errorMessage != null) ...[
                                const SizedBox(height: 12),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.errorLight,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.error_outline_rounded,
                                        color: AppColors.error,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          auth.errorMessage!,
                                          style: const TextStyle(
                                            color: AppColors.error,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ).animate().shakeX(hz: 3, amount: 4),
                              ],
                              const SizedBox(height: 24),
                              CustomButton(
                                label: 'Send Verification Code',
                                icon: Icons.sms_outlined,
                                useGradient: true,
                                isLoading: auth.isOtpSending,
                                onPressed: _submitPhone,
                              )
                                  .animate()
                                  .fadeIn(delay: 300.ms)
                                  .scale(
                                    begin: const Offset(0.95, 0.95),
                                    end: const Offset(1, 1),
                                  ),
                              const SizedBox(height: 16),
                              Center(
                                child: TextButton.icon(
                                  onPressed: auth.isOtpSending
                                      ? null
                                      : () {
                                          _phoneController.text =
                                              role.demoDigits;
                                          _submitPhone();
                                        },
                                  icon: const Icon(
                                    Icons.flash_on_rounded,
                                    size: 18,
                                    color: AppColors.accentOrange,
                                  ),
                                  label: Text(
                                    'Quick Demo Login (${role.demoFormatted})',
                                    style: const TextStyle(
                                      color: AppColors.accentOrange,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 20),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryGreenSurface,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(
                                          Icons.verified_user_outlined,
                                          color: AppColors.primaryGreen,
                                          size: 18,
                                        ),
                                        SizedBox(width: 8),
                                        Text(
                                          'Demo Accounts by Role',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5,
                                            color: AppColors.primaryGreenDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    for (final r in UserRole.values)
                                      Text(
                                        '• ${r.label}: ${r.demoFormatted}',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: r == role
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: AppColors.primaryGreenDark,
                                          height: 1.4,
                                        ),
                                      ),
                                  ],
                                ),
                              ).animate().fadeIn(delay: 380.ms),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ).animate().slideY(
                      begin: 0.08,
                      end: 0,
                      duration: 420.ms,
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
