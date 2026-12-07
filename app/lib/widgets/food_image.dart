import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// Rounded food photo from assets, with a soft placeholder when the file
/// is missing. Give a [size] for thumbnails, or leave it null to fill the
/// parent (e.g. inside an AspectRatio).
class FoodImage extends StatelessWidget {
  const FoodImage({
    super.key,
    required this.path,
    this.size,
    this.borderRadius = 12,
  });

  final String path;
  final double? size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.asset(
          path,
          fit: BoxFit.cover,
          width: size,
          height: size,
          errorBuilder: (context, error, stackTrace) => _Placeholder(size: size),
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.size});

  final double? size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      color: AppColors.blush,
      alignment: Alignment.center,
      child: Icon(
        Icons.restaurant_rounded,
        size: size == null ? 48 : size! * 0.42,
        color: AppColors.accent.withValues(alpha: 0.55),
      ),
    );
  }
}
