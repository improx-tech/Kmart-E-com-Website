import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../core/theme/app_colors.dart';

/// Displays an image URL from database/Shopify as-is, or renders a completely blank
/// space when no URL is present or loading fails (no pre-loaded stock fallbacks).
class KMartNetworkImage extends StatelessWidget {
  final String imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final bool showLoadingIndicator;
  final double loadingSize;

  const KMartNetworkImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.contain,
    this.width,
    this.height,
    this.showLoadingIndicator = false,
    this.loadingSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    final cleanUrl = imageUrl.trim();
    if (cleanUrl.isEmpty || cleanUrl.toLowerCase() == 'null') {
      return const SizedBox.shrink();
    }

    return CachedNetworkImage(
      imageUrl: cleanUrl,
      fit: fit,
      width: width,
      height: height,
      placeholder: showLoadingIndicator
          ? (context, url) => Center(
              child: SizedBox(
                height: loadingSize,
                width: loadingSize,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primaryRed.withValues(alpha: 0.5),
                ),
              ),
            )
          : null,
      errorWidget: (_, __, ___) => const SizedBox.shrink(),
    );
  }
}
