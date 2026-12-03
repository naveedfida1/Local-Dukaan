import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/routes.dart';
import '../../models/order_model.dart';
import '../../models/review_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/order_provider.dart';
import '../../providers/vendor_provider.dart';
import '../../widgets/custom_button.dart';
import '../../widgets/order_status_badge.dart';
import '../../widgets/shimmer_loading.dart';

class ReviewScreen extends StatefulWidget {
  final OrderModel order;

  const ReviewScreen({
    super.key,
    required this.order,
  });

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  final _commentController = TextEditingController();
  double _rating = 5.0;
  final Set<String> _selectedTags = {'Fresh Quality', 'Fast Delivery'};
  bool _isSubmitting = false;
  bool _isSubmitted = false;

  static const List<String> _feedbackTags = [
    'Fresh Quality',
    'Fast Delivery',
    'Polite Rider',
    'Exact Weight',
    'Clean Packaging',
    'Great Value',
  ];

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String get _ratingLabel {
    if (_rating >= 4.5) return 'Zabardast! Loved It';
    if (_rating >= 3.5) return 'Fresh & Good';
    if (_rating >= 2.5) return 'Decent Experience';
    return 'Needs Improvement';
  }

  Color get _ratingColor {
    if (_rating >= 3.5) return AppColors.primaryGreen;
    if (_rating >= 2.5) return AppColors.accentOrange;
    return AppColors.error;
  }

  Future<void> _submitReview() async {
    setState(() => _isSubmitting = true);

    final auth = context.read<AuthProvider>();
    final vendors = context.read<VendorProvider>();
    final orders = context.read<OrderProvider>();

    final comment = _commentController.text.trim().isNotEmpty
        ? _commentController.text.trim()
        : _selectedTags.isNotEmpty
            ? 'Rated ${_rating.toStringAsFixed(1)} stars — ${_selectedTags.join(", ")}.'
            : 'Great neighborhood service!';

    final review = ReviewModel(
      id: 'rev_${DateTime.now().millisecondsSinceEpoch}',
      vendorId: widget.order.vendorId,
      orderId: widget.order.id,
      userId: auth.user?.id ?? widget.order.userId,
      userName: auth.user?.name ?? 'LocalDukan Customer',
      rating: _rating,
      comment: comment,
      tags: _selectedTags.toList(),
      createdAt: DateTime.now(),
    );

    final success = await vendors.submitReview(review);
    if (success) {
      await orders.markOrderReviewed(widget.order.id);
    }

    if (!mounted) return;

    setState(() {
      _isSubmitting = false;
      _isSubmitted = success;
    });
  }

  @override
  Widget build(BuildContext context) {
    final existingReviews =
        context.watch<VendorProvider>().reviewsForVendor(widget.order.vendorId);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Rate Your Order'),
      ),
      body: _isSubmitted
          ? _buildThankYouView(context)
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Order Header Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        AppNetworkImage(
                          imageUrl: widget.order.vendorImageUrl,
                          width: 64,
                          height: 64,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.order.vendorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${widget.order.orderNumber} • ${widget.order.totalItemCount} item(s) • ${AppConstants.currencySymbol} ${widget.order.totalAmount.toStringAsFixed(0)}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 6),
                              OrderStatusBadge(
                                status: widget.order.status,
                                compact: true,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.08, end: 0),

                  const SizedBox(height: 18),

                  // Star Rating Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'How was your experience?',
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Your feedback helps neighborhood dukans serve fresher.',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 18),
                        RatingBar.builder(
                          initialRating: _rating,
                          minRating: 1,
                          direction: Axis.horizontal,
                          allowHalfRating: true,
                          itemCount: 5,
                          itemSize: 42,
                          itemPadding:
                              const EdgeInsets.symmetric(horizontal: 4),
                          unratedColor: AppColors.border,
                          glowColor:
                              AppColors.ratingGold.withValues(alpha: 0.35),
                          itemBuilder: (context, _) => const Icon(
                            Icons.star_rounded,
                            color: AppColors.ratingGold,
                          ),
                          onRatingUpdate: (value) {
                            setState(() => _rating = value);
                          },
                        ),
                        const SizedBox(height: 14),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: Container(
                            key: ValueKey<String>(_ratingLabel),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _ratingColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${_rating.toStringAsFixed(1)} ★  $_ratingLabel',
                              style: TextStyle(
                                color: _ratingColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 90.ms, duration: 320.ms)
                      .slideY(begin: 0.08, end: 0),

                  const SizedBox(height: 18),

                  // Quick Praise Tags
                  Text(
                    'What stood out?',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _feedbackTags.map((tag) {
                      final selected = _selectedTags.contains(tag);
                      return FilterChip(
                        label: Text(tag),
                        selected: selected,
                        selectedColor: AppColors.primaryGreen,
                        checkmarkColor: Colors.white,
                        backgroundColor: Colors.white,
                        side: BorderSide(
                          color: selected
                              ? AppColors.primaryGreen
                              : AppColors.border,
                        ),
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : AppColors.textPrimary,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          fontSize: 12.5,
                        ),
                        onSelected: (isChecked) {
                          setState(() {
                            if (isChecked) {
                              _selectedTags.add(tag);
                            } else {
                              _selectedTags.remove(tag);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ).animate().fadeIn(delay: 140.ms),

                  const SizedBox(height: 18),

                  // Comment Input
                  Text(
                    'Write a Review (Optional)',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _commentController,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText:
                          'Share notes on freshness, packing, or delivery rider...',
                    ),
                  ).animate().fadeIn(delay: 190.ms),

                  const SizedBox(height: 22),

                  CustomButton(
                    label: 'Submit Review',
                    icon: Icons.send_rounded,
                    useGradient: true,
                    isLoading: _isSubmitting,
                    onPressed: _submitReview,
                  ).animate().fadeIn(delay: 230.ms),

                  if (existingReviews.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    Text(
                      'Recent Neighborhood Reviews',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 10),
                    ...existingReviews.take(3).map(
                          (rev) => _ReviewCard(review: rev),
                        ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildThankYouView(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primaryGreenSurface,
                border: Border.all(
                  color: AppColors.primaryGreen.withValues(alpha: 0.3),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.thumb_up_alt_rounded,
                size: 46,
                color: AppColors.primaryGreen,
              ),
            )
                .animate()
                .scale(
                  begin: const Offset(0.5, 0.5),
                  end: const Offset(1.0, 1.0),
                  duration: 500.ms,
                  curve: Curves.elasticOut,
                )
                .fadeIn(),
            const SizedBox(height: 20),
            Text(
              'Shukriya for Your Review!',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ).animate().fadeIn(delay: 140.ms).slideY(begin: 0.15, end: 0),
            const SizedBox(height: 8),
            Text(
              'Your ${_rating.toStringAsFixed(1)}★ rating for ${widget.order.vendorName} helps neighbors shop with confidence.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ).animate().fadeIn(delay: 210.ms),
            const SizedBox(height: 26),
            CustomButton(
              label: 'Back to Home',
              icon: Icons.home_rounded,
              useGradient: true,
              onPressed: () => Navigator.pushNamedAndRemoveUntil(
                context,
                AppRoutes.home,
                (_) => false,
              ),
            ),
            const SizedBox(height: 12),
            CustomButton(
              label: 'View My Orders',
              isOutlined: true,
              onPressed: () => Navigator.pushReplacementNamed(
                context,
                AppRoutes.orderHistory,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final ReviewModel review;

  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    final formattedDate = DateFormat('dd MMM yyyy').format(review.createdAt);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  review.userName,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const Icon(
                Icons.star_rounded,
                size: 16,
                color: AppColors.ratingGold,
              ),
              const SizedBox(width: 3),
              Text(
                review.rating.toStringAsFixed(1),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            formattedDate,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 6),
          Text(
            review.comment,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (review.tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: review.tags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryGreenSurface,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryGreenDark,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }
}
