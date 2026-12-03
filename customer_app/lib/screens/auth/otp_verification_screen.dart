import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/location_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/product_provider.dart';
import '../../providers/vendor_provider.dart';
import '../../widgets/custom_button.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String phoneNumber;
  final String? verificationId;

  const OtpVerificationScreen({
    super.key,
    required this.phoneNumber,
    this.verificationId,
  });

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final PinInputController _pinController = PinInputController();
  Timer? _timer;
  int _secondsRemaining = 60;
  String _otpValue = '';

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsRemaining = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsRemaining <= 1) {
        timer.cancel();
        setState(() => _secondsRemaining = 0);
      } else {
        setState(() => _secondsRemaining -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _verify([String? completedPin]) async {
    final code = (completedPin ?? _otpValue).trim();
    if (code.length != 6) {
      _pinController.triggerError();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter all 6 digits.')),
      );
      return;
    }

    final auth = context.read<AuthProvider>();
    final ok = await auth.verifyOtp(
      phoneNumber: widget.phoneNumber,
      otpCode: code,
      overrideVerificationId: widget.verificationId,
    );

    if (!mounted) return;

    if (ok && auth.user != null) {
      final location = context.read<LocationProvider>();
      final vendor = context.read<VendorProvider>();
      final products = context.read<ProductProvider>();
      final order = context.read<OrderProvider>();

      await Future.wait([
        vendor.loadVendors(
          customerLat: location.latitude,
          customerLng: location.longitude,
        ),
        products.loadAllProducts(),
        order.loadOrders(auth.user!.id),
      ]);

      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.homeRouteForRole(auth.user!.role),
        (_) => false,
      );
    } else {
      _pinController.triggerError();
    }
  }

  Future<void> _resendCode() async {
    if (_secondsRemaining > 0) return;
    final auth = context.read<AuthProvider>();
    final sent = await auth.sendOtp(widget.phoneNumber, isResend: true);
    if (!mounted) return;
    if (sent) {
      _pinController.clear();
      _startTimer();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A new 6-digit OTP has been sent.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verify Phone'),
        backgroundColor: Colors.transparent,
      ),
      body: SafeArea(
        child: Consumer<AuthProvider>(
          builder: (context, auth, _) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primaryGreenSurface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.lock_clock_rounded,
                      size: 32,
                      color: AppColors.primaryGreen,
                    ),
                  ).animate().scale(curve: Curves.easeOutBack),
                  const SizedBox(height: 20),
                  Text(
                    'Enter 6-Digit OTP (${auth.selectedRole.label})',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ).animate().fadeIn(delay: 80.ms).slideY(begin: 0.15, end: 0),
                  const SizedBox(height: 8),
                  RichText(
                    text: TextSpan(
                      style: Theme.of(context).textTheme.bodyMedium,
                      children: [
                        const TextSpan(text: 'We sent a verification code to '),
                        TextSpan(
                          text: widget.phoneNumber,
                          style: const TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(delay: 140.ms),
                  if (auth.isDemoOtpMode) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentOrangeSurface,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            color: AppColors.accentOrange,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Demo mode active: enter 123456 or tap Auto-fill.',
                              style: TextStyle(
                                color: AppColors.accentOrange,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              _pinController.setText('123456');
                              setState(() => _otpValue = '123456');
                            },
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: const Text('Auto-fill'),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 180.ms),
                  ],
                  const SizedBox(height: 32),
                  Center(
                    child: MaterialPinField(
                      length: 6,
                      pinController: _pinController,
                      autoFocus: true,
                      enableAutofill: true,
                      onChanged: (value) {
                        _otpValue = value;
                        auth.clearError();
                      },
                      onCompleted: _verify,
                      theme: MaterialPinTheme(
                        shape: MaterialPinShape.outlined,
                        cellSize: const Size(48, 56),
                        spacing: 8,
                        borderRadius: BorderRadius.circular(14),
                        fillColor: Colors.white,
                        focusedFillColor: AppColors.primaryGreenSurface,
                        filledFillColor: Colors.white,
                        borderColor: AppColors.border,
                        focusedBorderColor: AppColors.primaryGreen,
                        filledBorderColor: AppColors.primaryGreenLight,
                        completeBorderColor: AppColors.primaryGreen,
                        errorBorderColor: AppColors.error,
                        cursorColor: AppColors.primaryGreen,
                        entryAnimation: MaterialPinAnimation.scale,
                        textStyle: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ).animate().fadeIn(delay: 220.ms).slideY(begin: 0.1, end: 0),
                  if (auth.errorMessage != null) ...[
                    const SizedBox(height: 16),
                    Center(
                      child: Text(
                        auth.errorMessage!,
                        style: const TextStyle(
                          color: AppColors.error,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                  Center(
                    child: _secondsRemaining > 0
                        ? Text(
                            'Resend code in 00:${_secondsRemaining.toString().padLeft(2, '0')}',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          )
                        : TextButton.icon(
                            onPressed: auth.isOtpSending ? null : _resendCode,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Resend OTP Code'),
                          ),
                  ),
                  const SizedBox(height: 28),
                  CustomButton(
                    label: 'Verify & Continue',
                    icon: Icons.verified_rounded,
                    useGradient: true,
                    isLoading: auth.isLoading,
                    onPressed: () => _verify(),
                  ).animate().fadeIn(delay: 280.ms),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
