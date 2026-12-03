import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/custom_button.dart';

class _OnboardingSlide {
  final String title;
  final String subtitle;
  final String badge;
  final IconData icon;
  final IconData accentIcon;
  final Color primaryColor;
  final Color secondaryColor;

  const _OnboardingSlide({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.icon,
    required this.accentIcon,
    required this.primaryColor,
    required this.secondaryColor,
  });
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingSlide> _slides = [
    _OnboardingSlide(
      badge: 'HYPERLOCAL MARKETPLACE',
      title: 'Your Mohalla Shops,\nNow On Your Phone',
      subtitle:
          'Order farm-fresh sabzi, khalis doodh, halal meat, and kiryana essentials directly from trusted shops in your street.',
      icon: Icons.storefront_rounded,
      accentIcon: Icons.eco_rounded,
      primaryColor: AppColors.primaryGreen,
      secondaryColor: AppColors.accentOrange,
    ),
    _OnboardingSlide(
      badge: 'EXPRESS DELIVERY',
      title: '20-Minute Doorstep\nDelivery Promise',
      subtitle:
          'Neighborhood vendors receive your orders directly inside the app with real-time kitchen updates and rider call tracking.',
      icon: Icons.delivery_dining_rounded,
      accentIcon: Icons.bolt_rounded,
      primaryColor: Color(0xFF2E7D32),
      secondaryColor: Color(0xFFFF6D00),
    ),
    _OnboardingSlide(
      badge: 'FLEXIBLE CHECKOUT',
      title: 'Pay With JazzCash,\nEasyPaisa Or Cash',
      subtitle:
          'Enjoy transparent neighborhood rates, instant digital wallets or cash on delivery, and verified shop reviews.',
      icon: Icons.account_balance_wallet_rounded,
      accentIcon: Icons.verified_user_rounded,
      primaryColor: AppColors.primaryGreenDark,
      secondaryColor: AppColors.accentOrange,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await context.read<AuthProvider>().completeOnboarding();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, AppRoutes.roleSelection);
  }

  void _onNextPressed() {
    if (_currentPage < _slides.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishOnboarding();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _currentPage == _slides.length - 1;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: AppColors.primaryGreenSurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.storefront_rounded,
                          size: 18,
                          color: AppColors.primaryGreen,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppConstants.appName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              color: AppColors.primaryGreen,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: _finishOnboarding,
                    child: const Text('Skip'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _slides.length,
                onPageChanged: (index) => setState(() => _currentPage = index),
                itemBuilder: (context, index) {
                  final slide = _slides[index];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 26),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _SlideIllustration(slide: slide)
                            .animate(key: ValueKey('illus_$index'))
                            .scale(
                              begin: const Offset(0.85, 0.85),
                              end: const Offset(1.0, 1.0),
                              duration: 420.ms,
                              curve: Curves.easeOutBack,
                            )
                            .fadeIn(),
                        const SizedBox(height: 36),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.accentOrangeSurface,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            slide.badge,
                            style: const TextStyle(
                              color: AppColors.accentOrange,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ).animate(key: ValueKey('badge_$index')).fadeIn(delay: 80.ms),
                        const SizedBox(height: 16),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                              ),
                        )
                            .animate(key: ValueKey('title_$index'))
                            .fadeIn(delay: 140.ms)
                            .slideY(begin: 0.15, end: 0),
                        const SizedBox(height: 14),
                        Text(
                          slide.subtitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context)
                              .textTheme
                              .bodyLarge
                              ?.copyWith(
                                color: AppColors.textSecondary,
                                fontSize: 14.5,
                              ),
                        )
                            .animate(key: ValueKey('sub_$index'))
                            .fadeIn(delay: 200.ms)
                            .slideY(begin: 0.15, end: 0),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
              child: Column(
                children: [
                  SmoothPageIndicator(
                    controller: _pageController,
                    count: _slides.length,
                    onDotClicked: (index) {
                      _pageController.animateToPage(
                        index,
                        duration: const Duration(milliseconds: 350),
                        curve: Curves.easeOutCubic,
                      );
                    },
                    effect: const ExpandingDotsEffect(
                      dotHeight: 9,
                      dotWidth: 9,
                      expansionFactor: 3.2,
                      spacing: 8,
                      activeDotColor: AppColors.primaryGreen,
                      dotColor: AppColors.border,
                    ),
                  ),
                  const SizedBox(height: 24),
                  CustomButton(
                    label: isLast ? 'Get Started' : 'Next',
                    icon: isLast
                        ? Icons.rocket_launch_rounded
                        : Icons.arrow_forward_rounded,
                    useGradient: true,
                    onPressed: _onNextPressed,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideIllustration extends StatelessWidget {
  final _OnboardingSlide slide;

  const _SlideIllustration({required this.slide});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 240,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 224,
            height: 224,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  slide.primaryColor.withValues(alpha: 0.16),
                  slide.secondaryColor.withValues(alpha: 0.12),
                ],
              ),
            ),
          ),
          Container(
            width: 158,
            height: 158,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(38),
              boxShadow: [
                BoxShadow(
                  color: slide.primaryColor.withValues(alpha: 0.16),
                  blurRadius: 28,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Icon(
              slide.icon,
              size: 74,
              color: slide.primaryColor,
            ),
          ),
          Positioned(
            top: 22,
            right: 22,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: slide.secondaryColor,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: slide.secondaryColor.withValues(alpha: 0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(
                slide.accentIcon,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
