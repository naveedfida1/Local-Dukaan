import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../config/constants.dart';

class AppNetworkImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit fit;
  final BorderRadius? borderRadius;
  final IconData fallbackIcon;
  final Color? fallbackColor;
  final Color? backgroundColor;
  final int? memCacheWidth;
  final int? memCacheHeight;

  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.borderRadius,
    this.fallbackIcon = Icons.storefront_rounded,
    this.fallbackColor,
    this.backgroundColor,
    this.memCacheWidth = 400,
    this.memCacheHeight,
  });

  @override
  Widget build(BuildContext context) {
    final Widget imageWidget = imageUrl.trim().isEmpty
        ? _buildFallback()
        : CachedNetworkImage(
            imageUrl: imageUrl,
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: memCacheWidth,
            memCacheHeight: memCacheHeight,
            maxWidthDiskCache: 700,
            fadeInDuration: const Duration(milliseconds: 120),
            fadeOutDuration: const Duration(milliseconds: 80),
            placeholder: (context, url) => Shimmer.fromColors(
              baseColor: AppColors.shimmerBase,
              highlightColor: AppColors.shimmerHighlight,
              child: Container(
                width: width,
                height: height,
                color: Colors.white,
              ),
            ),
            errorWidget: (context, url, error) => _buildFallback(),
          );

    final content = backgroundColor == null
        ? imageWidget
        : Container(
            width: width,
            height: height,
            color: backgroundColor,
            padding: const EdgeInsets.all(6),
            child: imageWidget,
          );

    if (borderRadius != null) {
      return ClipRRect(
        borderRadius: borderRadius!,
        child: content,
      );
    }
    return content;
  }

  Widget _buildFallback() {
    final bg = fallbackColor ?? AppColors.primaryGreen;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            bg.withValues(alpha: 0.14),
            bg.withValues(alpha: 0.06),
          ],
        ),
      ),
      child: Center(
        child: Icon(
          fallbackIcon,
          size: 32,
          color: bg.withValues(alpha: 0.65),
        ),
      ),
    );
  }
}

class ShimmerLoadingBox extends StatelessWidget {
  final double? width;
  final double height;
  final double borderRadius;

  const ShimmerLoadingBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.shimmerBase,
      highlightColor: AppColors.shimmerHighlight,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}

class CategoryChipsShimmer extends StatelessWidget {
  const CategoryChipsShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 46,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: 5,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, index) => const ShimmerLoadingBox(
          width: 108,
          height: 44,
          borderRadius: 24,
        ),
      ),
    );
  }
}

class VendorListShimmer extends StatelessWidget {
  final int count;

  const VendorListShimmer({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(count, (index) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.border),
            ),
            padding: const EdgeInsets.all(12),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ShimmerLoadingBox(
                  width: double.infinity,
                  height: 150,
                  borderRadius: 14,
                ),
                SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ShimmerLoadingBox(width: 190, height: 18, borderRadius: 6),
                    ShimmerLoadingBox(width: 56, height: 22, borderRadius: 8),
                  ],
                ),
                SizedBox(height: 8),
                ShimmerLoadingBox(width: 240, height: 14, borderRadius: 6),
                SizedBox(height: 10),
                Row(
                  children: [
                    ShimmerLoadingBox(width: 70, height: 24, borderRadius: 8),
                    SizedBox(width: 8),
                    ShimmerLoadingBox(width: 85, height: 24, borderRadius: 8),
                    SizedBox(width: 8),
                    ShimmerLoadingBox(width: 75, height: 24, borderRadius: 8),
                  ],
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class ProductGridShimmer extends StatelessWidget {
  final int count;

  const ProductGridShimmer({super.key, this.count = 4});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: count,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.72,
      ),
      itemBuilder: (context, index) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        padding: const EdgeInsets.all(10),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ShimmerLoadingBox(
              width: double.infinity,
              height: 110,
              borderRadius: 12,
            ),
            SizedBox(height: 10),
            ShimmerLoadingBox(width: 120, height: 15, borderRadius: 6),
            SizedBox(height: 6),
            ShimmerLoadingBox(width: 70, height: 12, borderRadius: 6),
            Spacer(),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ShimmerLoadingBox(width: 60, height: 18, borderRadius: 6),
                ShimmerLoadingBox(width: 58, height: 30, borderRadius: 10),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class OrderHistoryShimmer extends StatelessWidget {
  const OrderHistoryShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 4,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ShimmerLoadingBox(width: 160, height: 16, borderRadius: 6),
                ShimmerLoadingBox(width: 90, height: 24, borderRadius: 12),
              ],
            ),
            SizedBox(height: 10),
            ShimmerLoadingBox(width: 210, height: 14, borderRadius: 6),
            SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ShimmerLoadingBox(width: 100, height: 18, borderRadius: 6),
                ShimmerLoadingBox(width: 110, height: 34, borderRadius: 10),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
